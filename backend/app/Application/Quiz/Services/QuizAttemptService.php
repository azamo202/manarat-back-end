<?php

namespace App\Application\Quiz\Services;

use App\Application\Quiz\Exceptions\AttemptClosedException;
use App\Domain\Quiz\Enums\AttemptStatus;
use App\Domain\Quiz\Enums\QuestionType;
use App\Domain\Quiz\Events\QuizFailed;
use App\Domain\Quiz\Events\QuizPassed;
use App\Models\LessonProgress;
use App\Models\Quiz;
use App\Models\QuizAnswer;
use App\Models\QuizAttempt;
use App\Models\QuizResult;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Validation\ValidationException;

/**
 * Owns the lifecycle of a quiz attempt: start/resume → autosave → submit → result.
 *
 * Everything is synchronous on purpose: the platform runs on hosting without
 * queue workers or a reliable scheduler, so an expired attempt is finalised
 * lazily the next time anyone touches it.
 */
class QuizAttemptService
{
    public function __construct(
        private readonly GradingService $gradingService,
    ) {}

    /**
     * Start a new attempt, or hand back the one already in progress.
     *
     * @return array{0: QuizAttempt, 1: bool} [attempt, wasResumed]
     */
    public function startOrResume(Quiz $quiz, User $user, ?string $ip = null, ?string $userAgent = null): array
    {
        return DB::transaction(function () use ($quiz, $user, $ip, $userAgent) {
            // Serialise concurrent "start" taps from the same student.
            User::whereKey($user->id)->lockForUpdate()->first();

            $active = QuizAttempt::where('quiz_id', $quiz->id)
                ->where('user_id', $user->id)
                ->where('status', AttemptStatus::InProgress->value)
                ->latest('id')
                ->first();

            if ($active) {
                if (! $active->isPastGrace()) {
                    return [$active, true];
                }

                $this->finalize($active);
            }

            $this->assertCanStart($quiz, $user);

            $questions = $quiz->questions()->with('options')->get();

            $questionOrder = null;
            if ($quiz->shuffle_questions) {
                $questionOrder = $questions->pluck('id')->shuffle()->values()->all();
            }

            $answerOrders = [];
            foreach ($questions as $question) {
                $ids = $question->options->pluck('id')->all();

                if ($question->type === QuestionType::Ordering) {
                    $answerOrders[$question->id] = $this->scramble($ids);
                } elseif ($quiz->shuffle_answers && $question->type->isChoice() && $question->type !== QuestionType::TrueFalse) {
                    $shuffled = $ids;
                    shuffle($shuffled);
                    $answerOrders[$question->id] = $shuffled;
                }
            }

            $attempt = QuizAttempt::create([
                'quiz_id' => $quiz->id,
                'user_id' => $user->id,
                'status' => AttemptStatus::InProgress->value,
                'started_at' => now(),
                'time_limit_expires_at' => $quiz->time_limit_minutes ? now()->addMinutes($quiz->time_limit_minutes) : null,
                'shuffled_question_order' => $questionOrder,
                'shuffled_answer_orders' => $answerOrders ?: null,
                'ip_address' => $ip,
                'user_agent' => $userAgent ? mb_substr($userAgent, 0, 255) : null,
            ]);

            return [$attempt, false];
        });
    }

    /**
     * Autosave (idempotent upsert). Only answers for questions of this quiz are accepted.
     *
     * @param  array<int, array{question_id:int, answer_value?:mixed, time_spent_seconds?:int}>  $answers
     */
    public function saveAnswers(QuizAttempt $attempt, array $answers): void
    {
        $this->ensureOpen($attempt);
        $this->storeAnswers($attempt, $answers);
    }

    /**
     * Final submission. Idempotent: submitting an already-graded attempt simply
     * returns it, so a retry after a network failure is always safe.
     */
    public function submit(QuizAttempt $attempt, array $answers = []): QuizAttempt
    {
        if ($attempt->isTerminal()) {
            if ($attempt->status === AttemptStatus::Abandoned) {
                throw ValidationException::withMessages([
                    'attempt' => ['هذه المحاولة ملغاة ولا يمكن تسليمها.'],
                ]);
            }

            // Already closed: make sure it has a result, then return it.
            $this->finalize($attempt);

            return $attempt->refresh();
        }

        // Answers sent with a (slightly) late submit are still honoured inside the grace window.
        if ($answers !== [] && ! $attempt->isPastGrace()) {
            $this->storeAnswers($attempt, $answers);
        }

        $this->finalize($attempt);

        return $attempt->refresh();
    }

    /**
     * Close attempts whose timer ran out while the student was away.
     * Call before reading attempt/quiz state so that it is always up to date.
     */
    public function finalizeIfExpired(QuizAttempt $attempt): QuizAttempt
    {
        if ($attempt->isInProgress() && $attempt->isPastGrace()) {
            $this->finalize($attempt);
            $attempt->refresh();
        }

        return $attempt;
    }

    /** Lazily close every expired attempt of a user (cheap: usually zero rows). */
    public function finalizeExpiredFor(User $user): void
    {
        QuizAttempt::where('user_id', $user->id)
            ->where('status', AttemptStatus::InProgress->value)
            ->whereNotNull('time_limit_expires_at')
            ->where('time_limit_expires_at', '<', now()->subSeconds(QuizAttempt::SUBMIT_GRACE_SECONDS))
            ->get()
            ->each(fn (QuizAttempt $attempt) => $this->finalize($attempt));
    }

    /** Close every expired attempt on the platform (scheduler / artisan command). */
    public function finalizeAllExpired(): int
    {
        $count = 0;

        QuizAttempt::where('status', AttemptStatus::InProgress->value)
            ->whereNotNull('time_limit_expires_at')
            ->where('time_limit_expires_at', '<', now()->subSeconds(QuizAttempt::SUBMIT_GRACE_SECONDS))
            ->orderBy('id')
            ->chunkById(100, function ($attempts) use (&$count) {
                foreach ($attempts as $attempt) {
                    $this->finalize($attempt);
                    $count++;
                }
            });

        return $count;
    }

    /**
     * Close the attempt and produce its result exactly once.
     *
     * Grading errors are NOT swallowed: the transaction rolls back and the
     * attempt stays open, so the student can simply retry the submit.
     */
    public function finalize(QuizAttempt $attempt): QuizResult
    {
        $created = false;

        $result = DB::transaction(function () use ($attempt, &$created) {
            /** @var QuizAttempt $locked */
            $locked = QuizAttempt::whereKey($attempt->id)->lockForUpdate()->firstOrFail();

            if ($existing = $locked->result()->first()) {
                return $existing;
            }

            if ($locked->isInProgress()) {
                $deadline = $locked->time_limit_expires_at;
                $timedOut = $locked->isPastGrace();

                $locked->update([
                    'status' => ($timedOut ? AttemptStatus::TimedOut : AttemptStatus::Submitted)->value,
                    // Never credit time beyond the deadline.
                    'submitted_at' => $deadline && now()->greaterThan($deadline) ? $deadline : now(),
                ]);
            }

            $locked->load('quiz');
            $totals = $this->gradingService->grade($locked);

            $endedAt = $locked->submitted_at ?? $locked->time_limit_expires_at ?? now();
            $duration = max(0, (int) $locked->started_at->diffInSeconds($endedAt, false));

            $attemptNumber = QuizAttempt::where('quiz_id', $locked->quiz_id)
                ->where('user_id', $locked->user_id)
                ->where('id', '<', $locked->id)
                ->whereIn('status', array_map(fn ($s) => $s->value, AttemptStatus::counted()))
                ->count() + 1;

            $created = true;

            return QuizResult::create([
                'quiz_id' => $locked->quiz_id,
                'attempt_id' => $locked->id,
                'user_id' => $locked->user_id,
                'raw_score' => $totals['raw_score'],
                'max_score' => $totals['max_score'],
                'final_score' => $totals['raw_score'],
                'percentage' => $totals['percentage'],
                'duration_seconds' => $duration,
                'passed' => $totals['passed'],
                'certificate_eligible' => $totals['passed'] && ! $totals['needs_review'],
                'needs_review' => $totals['needs_review'],
                'attempt_number' => min(255, $attemptNumber),
                'created_at' => now(),
            ]);
        });

        // A result awaiting manual review is announced once the review is done.
        if ($created && ! $result->needs_review) {
            $this->announce($result);
        }

        return $result;
    }

    /** Notify the student. Never allowed to break a submission. */
    public function announce(QuizResult $result): void
    {
        try {
            event($result->passed ? new QuizPassed($result) : new QuizFailed($result));
        } catch (\Throwable $e) {
            Log::warning("Quiz result notification failed for result {$result->id}: {$e->getMessage()}");
        }
    }

    /**
     * Rules for starting a brand-new attempt.
     */
    public function assertCanStart(Quiz $quiz, User $user): void
    {
        if ($reason = $this->blockReason($quiz, $user)) {
            throw ValidationException::withMessages(['quiz' => [$reason]]);
        }
    }

    /**
     * Why this student cannot start a new attempt right now, or null if they can.
     */
    public function blockReason(Quiz $quiz, User $user): ?string
    {
        if (! $quiz->isAvailable()) {
            return 'هذا الاختبار غير متاح حالياً.';
        }

        if ($quiz->questions()->count() === 0) {
            return 'لا يحتوي هذا الاختبار على أسئلة بعد.';
        }

        if ($quiz->lesson_id && ! $user->is_admin) {
            $completed = LessonProgress::where('user_id', $user->id)
                ->where('lesson_id', $quiz->lesson_id)
                ->where('is_completed', true)
                ->exists();

            if (! $completed) {
                return 'يجب إتمام الدرس المرتبط أولاً قبل إجراء هذا الاختبار.';
            }
        }

        if ($quiz->max_attempts > 0 && $this->usedAttempts($quiz, $user) >= $quiz->max_attempts) {
            return 'لقد استنفدت جميع المحاولات المسموحة لهذا الاختبار.';
        }

        return null;
    }

    public function usedAttempts(Quiz $quiz, User $user): int
    {
        return QuizAttempt::where('quiz_id', $quiz->id)
            ->where('user_id', $user->id)
            ->whereIn('status', array_map(fn ($s) => $s->value, AttemptStatus::counted()))
            ->count();
    }

    private function ensureOpen(QuizAttempt $attempt): void
    {
        if ($attempt->isInProgress() && $attempt->isPastGrace()) {
            $this->finalize($attempt);
            $attempt->refresh();

            throw new AttemptClosedException($attempt, 'انتهى وقت الاختبار وتم تسليم إجاباتك المحفوظة تلقائياً.');
        }

        if ($attempt->isTerminal()) {
            throw new AttemptClosedException($attempt, 'هذه المحاولة مُغلقة ولا يمكن تعديلها.');
        }
    }

    private function storeAnswers(QuizAttempt $attempt, array $answers): void
    {
        $validIds = DB::table('quiz_questions')
            ->where('quiz_id', $attempt->quiz_id)
            ->pluck('question_id')
            ->map(fn ($id) => (int) $id)
            ->flip();

        foreach ($answers as $data) {
            $questionId = (int) ($data['question_id'] ?? 0);

            if (! $validIds->has($questionId)) {
                continue;
            }

            $value = $data['answer_value'] ?? null;

            QuizAnswer::updateOrCreate(
                ['attempt_id' => $attempt->id, 'question_id' => $questionId],
                [
                    'answer_value' => is_array($value) && $value !== [] ? $value : null,
                    'time_spent_seconds' => min(65535, max(0, (int) ($data['time_spent_seconds'] ?? 0))),
                    'answered_at' => now(),
                ],
            );
        }
    }

    /**
     * Shuffle so that an ordering question is never shown already solved.
     *
     * @param  list<int>  $ids
     * @return list<int>
     */
    private function scramble(array $ids): array
    {
        if (count($ids) < 2) {
            return $ids;
        }

        $shuffled = $ids;
        for ($i = 0; $i < 10 && $shuffled === $ids; $i++) {
            shuffle($shuffled);
        }

        return $shuffled === $ids ? array_reverse($ids) : $shuffled;
    }
}
