<?php

namespace App\Http\Controllers\Student;

use App\Application\Quiz\Exceptions\AttemptClosedException;
use App\Application\Quiz\Services\AttemptPresenter;
use App\Application\Quiz\Services\QuizAttemptService;
use App\Http\Controllers\Controller;
use App\Http\Resources\Present;
use App\Models\Quiz;
use App\Models\QuizAttempt;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AttemptController extends Controller
{
    public function __construct(
        private readonly QuizAttemptService $attempts,
        private readonly AttemptPresenter $presenter,
    ) {}

    /**
     * POST /quizzes/{quiz}/attempts
     * Starts a new attempt — or resumes the one already running (never discards work).
     */
    public function start(Request $request, int $quizId): JsonResponse
    {
        $quiz = Quiz::findOrFail($quizId);
        $user = $request->user();

        abort_unless($user->is_admin || $quiz->isAvailable(), 404, 'هذا الاختبار غير متاح حالياً.');

        [$attempt, $resumed] = $this->attempts->startOrResume($quiz, $user, $request->ip(), $request->userAgent());

        return response()->json($this->payload($attempt) + [
            'message' => $resumed ? 'تم استكمال محاولتك الجارية.' : 'بدأ الاختبار. بالتوفيق!',
            'resumed' => $resumed,
        ], $resumed ? 200 : 201);
    }

    /**
     * GET /quizzes/{quiz}/attempts/{attempt}
     * Full state of an attempt (page refresh / app restart recovery).
     */
    public function show(Request $request, int $quizId, int $attemptId): JsonResponse
    {
        $attempt = $this->find($request, $quizId, $attemptId);
        $attempt = $this->attempts->finalizeIfExpired($attempt);

        return response()->json($this->payload($attempt));
    }

    /**
     * PUT /quizzes/{quiz}/attempts/{attempt}/answers
     * Autosave.
     */
    public function saveAnswers(Request $request, int $quizId, int $attemptId): JsonResponse
    {
        $validated = $request->validate([
            'answers' => ['required', 'array', 'min:1', 'max:500'],
            'answers.*.question_id' => ['required', 'integer'],
            'answers.*.answer_value' => ['nullable', 'array'],
            'answers.*.time_spent_seconds' => ['nullable', 'integer', 'min:0'],
        ]);

        $attempt = $this->find($request, $quizId, $attemptId);

        try {
            $this->attempts->saveAnswers($attempt, $validated['answers']);
        } catch (AttemptClosedException $e) {
            return $this->closed($e);
        }

        return response()->json([
            'message' => 'تم حفظ الإجابات.',
            'remaining_seconds' => $attempt->remainingSeconds(),
        ]);
    }

    /**
     * POST /quizzes/{quiz}/attempts/{attempt}/submit
     * Final submission; graded immediately. Safe to retry.
     */
    public function submit(Request $request, int $quizId, int $attemptId): JsonResponse
    {
        $validated = $request->validate([
            'answers' => ['nullable', 'array', 'max:500'],
            'answers.*.question_id' => ['required', 'integer'],
            'answers.*.answer_value' => ['nullable', 'array'],
            'answers.*.time_spent_seconds' => ['nullable', 'integer', 'min:0'],
        ]);

        $attempt = $this->find($request, $quizId, $attemptId);
        $attempt = $this->attempts->submit($attempt, $validated['answers'] ?? []);
        $attempt->load(['result.quiz']);

        return response()->json([
            'message' => 'تم تسليم الاختبار بنجاح.',
            'attempt' => Present::attempt($attempt),
            'result_id' => $attempt->result?->id,
            'result' => $attempt->result ? Present::result($attempt->result) : null,
        ]);
    }

    private function find(Request $request, int $quizId, int $attemptId): QuizAttempt
    {
        // Scoped to the owner: another student's attempt is simply "not found".
        return QuizAttempt::where('quiz_id', $quizId)
            ->where('user_id', $request->user()->id)
            ->with('quiz')
            ->findOrFail($attemptId);
    }

    private function payload(QuizAttempt $attempt): array
    {
        $attempt->loadMissing(['quiz', 'result', 'answers']);
        $open = $attempt->isInProgress();

        return [
            'attempt' => Present::attempt($attempt),
            'quiz' => Present::quiz($attempt->quiz),
            // Questions are only needed (and only sent) while the attempt is open.
            'questions' => $open ? $this->presenter->questions($attempt) : [],
            'saved_answers' => $open
                ? $attempt->answers->map(fn ($answer) => [
                    'question_id' => $answer->question_id,
                    'answer_value' => $answer->answer_value,
                    'time_spent_seconds' => $answer->time_spent_seconds,
                ])->values()->all()
                : [],
        ];
    }

    private function closed(AttemptClosedException $e): JsonResponse
    {
        $attempt = $e->attempt->load('result');

        return response()->json([
            'message' => $e->getMessage(),
            'code' => 'attempt_closed',
            'attempt' => Present::attempt($attempt),
            'result_id' => $attempt->result?->id,
        ], 409);
    }
}
