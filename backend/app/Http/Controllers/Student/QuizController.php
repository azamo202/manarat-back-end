<?php

namespace App\Http\Controllers\Student;

use App\Application\Quiz\Services\QuizAttemptService;
use App\Domain\Quiz\Enums\AttemptStatus;
use App\Http\Controllers\Controller;
use App\Http\Resources\Present;
use App\Models\LessonProgress;
use App\Models\Quiz;
use App\Models\QuizAttempt;
use App\Models\QuizResult;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Collection;

class QuizController extends Controller
{
    public function __construct(private readonly QuizAttemptService $attempts) {}

    /**
     * GET /quizzes[?lesson_id=|course_id=]
     * Every quiz currently available to the student, with their personal status.
     */
    public function index(Request $request): JsonResponse
    {
        $request->validate([
            'lesson_id' => ['nullable', 'integer'],
            'course_id' => ['nullable', 'integer'],
        ]);

        $user = $request->user();
        $this->attempts->finalizeExpiredFor($user);

        $quizzes = Quiz::available()
            ->with(['lesson:id,title,course_id', 'course:id,title'])
            ->withCount('questions')
            ->when($request->filled('lesson_id'), fn ($q) => $q->where('lesson_id', $request->integer('lesson_id')))
            ->when($request->filled('course_id'), function ($q) use ($request) {
                $courseId = $request->integer('course_id');
                $q->where(fn ($w) => $w->where('course_id', $courseId)
                    ->orWhereHas('lesson', fn ($l) => $l->where('course_id', $courseId)));
            })
            ->has('questions')
            ->orderByDesc('id')
            ->get();

        $states = $this->states($quizzes, $user);

        return response()->json(
            $quizzes->map(fn (Quiz $quiz) => Present::quiz($quiz) + ['my' => $states[$quiz->id]])->values()
        );
    }

    /**
     * GET /quizzes/{id}
     * Quiz card + the student's history. Questions are only delivered inside an attempt.
     */
    public function show(Request $request, int $id): JsonResponse
    {
        $user = $request->user();
        $this->attempts->finalizeExpiredFor($user);

        $quiz = Quiz::with(['lesson:id,title,course_id', 'course:id,title'])
            ->withCount('questions')
            ->findOrFail($id);

        abort_unless($user->is_admin || $quiz->isAvailable(), 404, 'هذا الاختبار غير متاح حالياً.');

        $quiz->total_points = $quiz->questions()->get()->sum(fn ($q) => $q->pointsAvailable());

        $history = QuizResult::where('quiz_id', $quiz->id)
            ->where('user_id', $user->id)
            ->orderByDesc('id')
            ->get()
            ->each(fn (QuizResult $result) => $result->setRelation('quiz', $quiz))
            ->map(fn (QuizResult $result) => Present::result($result))
            ->values();

        return response()->json(Present::quiz($quiz) + [
            'my' => $this->states(collect([$quiz]), $user)[$quiz->id],
            'history' => $history,
        ]);
    }

    /**
     * Personal status for a set of quizzes, computed with a fixed number of queries.
     *
     * @param  Collection<int, Quiz>  $quizzes
     * @return array<int, array<string, mixed>>
     */
    private function states(Collection $quizzes, User $user): array
    {
        $quizIds = $quizzes->pluck('id');

        $attempts = QuizAttempt::whereIn('quiz_id', $quizIds)
            ->where('user_id', $user->id)
            ->get(['id', 'quiz_id', 'status', 'time_limit_expires_at'])
            ->groupBy('quiz_id');

        $results = QuizResult::whereIn('quiz_id', $quizIds)
            ->where('user_id', $user->id)
            ->orderBy('id')
            ->get()
            ->groupBy('quiz_id');

        $completedLessons = LessonProgress::where('user_id', $user->id)
            ->where('is_completed', true)
            ->whereIn('lesson_id', $quizzes->pluck('lesson_id')->filter())
            ->pluck('lesson_id')
            ->flip();

        $counted = array_map(fn ($s) => $s->value, AttemptStatus::counted());
        $states = [];

        foreach ($quizzes as $quiz) {
            $mine = $attempts->get($quiz->id, collect());
            $scores = $results->get($quiz->id, collect());
            $active = $mine->first(fn (QuizAttempt $a) => $a->isInProgress());
            $used = $mine->filter(fn (QuizAttempt $a) => in_array($a->status->value, $counted, true))->count();
            $left = $quiz->max_attempts > 0 ? max(0, $quiz->max_attempts - $used) : null;
            $visible = (bool) $quiz->show_score_after_submit;

            $reason = null;
            if (! $quiz->isAvailable()) {
                $reason = 'هذا الاختبار غير متاح حالياً.';
            } elseif ((int) $quiz->questions_count === 0) {
                $reason = 'لا يحتوي هذا الاختبار على أسئلة بعد.';
            } elseif ($quiz->lesson_id && ! $user->is_admin && ! $completedLessons->has($quiz->lesson_id)) {
                $reason = 'يجب إتمام الدرس المرتبط أولاً قبل إجراء هذا الاختبار.';
            } elseif ($left === 0) {
                $reason = 'لقد استنفدت جميع المحاولات المسموحة لهذا الاختبار.';
            }

            $states[$quiz->id] = [
                'attempts_used' => $used,
                'attempts_left' => $left,
                'active_attempt_id' => $active?->id,
                'passed' => $scores->contains('passed', true),
                'attempted' => $scores->isNotEmpty(),
                'best_percentage' => $visible && $scores->isNotEmpty() ? (float) $scores->max('percentage') : null,
                'last_result_id' => $scores->last()?->id,
                // An attempt already in progress can always be resumed.
                'can_start' => $active !== null || $reason === null,
                'block_reason' => $active !== null ? null : $reason,
            ];
        }

        return $states;
    }
}
