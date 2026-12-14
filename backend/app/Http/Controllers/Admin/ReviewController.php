<?php

namespace App\Http\Controllers\Admin;

use App\Application\Quiz\Services\AttemptPresenter;
use App\Application\Quiz\Services\GradingService;
use App\Application\Quiz\Services\QuizAttemptService;
use App\Http\Controllers\Controller;
use App\Http\Resources\Present;
use App\Models\QuizAnswer;
use App\Models\QuizResult;
use App\Support\ApiPaginator;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/**
 * Results browser + manual grading of essay / free-text answers.
 */
class ReviewController extends Controller
{
    public function __construct(
        private readonly AttemptPresenter $presenter,
        private readonly GradingService $grading,
        private readonly QuizAttemptService $attempts,
    ) {}

    /** GET /admin/results[?quiz_id=&user_id=&needs_review=1&passed=0|1] */
    public function index(Request $request): JsonResponse
    {
        $results = QuizResult::with(['quiz', 'user:id,full_name,email'])
            ->when($request->filled('quiz_id'), fn ($q) => $q->where('quiz_id', $request->integer('quiz_id')))
            ->when($request->filled('user_id'), fn ($q) => $q->where('user_id', $request->integer('user_id')))
            ->when($request->boolean('needs_review'), fn ($q) => $q->where('needs_review', true))
            ->when($request->filled('passed'), fn ($q) => $q->where('passed', $request->boolean('passed')))
            ->latest('id')
            ->paginate(min(100, max(1, $request->integer('per_page', 20))));

        return response()->json(ApiPaginator::envelope($results, fn (QuizResult $r) => Present::result($r, forStaff: true)));
    }

    /** GET /admin/results/{id} — full answer sheet with the answer key. */
    public function show(int $id): JsonResponse
    {
        $result = $this->load($id);

        return response()->json([
            'result' => Present::result($result, forStaff: true),
            'review' => $this->presenter->review($result, revealAnswers: true),
        ]);
    }

    /**
     * POST /admin/results/{id}/grade
     * { grades: [{ answer_id, points_earned, feedback? }] }
     */
    public function grade(Request $request, int $id): JsonResponse
    {
        $validated = $request->validate([
            'grades' => ['required', 'array', 'min:1'],
            'grades.*.answer_id' => ['required', 'integer'],
            'grades.*.points_earned' => ['required', 'integer', 'min:0'],
            'grades.*.feedback' => ['nullable', 'string', 'max:2000'],
        ]);

        $result = $this->load($id);
        $wasPending = $result->needs_review;
        $questions = $result->attempt->quiz->questions()->get()->keyBy('id');

        DB::transaction(function () use ($validated, $result, $questions, $request) {
            foreach ($validated['grades'] as $grade) {
                /** @var QuizAnswer $answer */
                $answer = QuizAnswer::where('attempt_id', $result->attempt_id)->findOrFail($grade['answer_id']);
                $question = $questions->get($answer->question_id);
                $max = $question?->pointsAvailable() ?? 0;

                if ($grade['points_earned'] > $max) {
                    throw ValidationException::withMessages([
                        'grades' => ["الدرجة الممنوحة تتجاوز درجة السؤال ({$max})."],
                    ]);
                }

                $answer->update([
                    'points_earned' => $grade['points_earned'],
                    'is_correct' => $max > 0 && $grade['points_earned'] >= $max,
                    // A missing key keeps the old note; an explicit null clears it.
                    'feedback' => array_key_exists('feedback', $grade) ? $grade['feedback'] : $answer->feedback,
                    'graded_at' => now(),
                ]);
            }

            $totals = $this->grading->summarize($result->attempt);

            $result->update([
                'raw_score' => $totals['raw_score'],
                'max_score' => $totals['max_score'],
                'final_score' => $totals['raw_score'],
                'percentage' => $totals['percentage'],
                'passed' => $totals['passed'],
                'needs_review' => $totals['needs_review'],
                'certificate_eligible' => $totals['passed'] && ! $totals['needs_review'],
                'reviewed_by' => $request->user()->id,
                'reviewed_at' => now(),
            ]);
        });

        $result = $this->load($id);

        // The student is told the outcome once nothing is left to review.
        if ($wasPending && ! $result->needs_review) {
            $this->attempts->announce($result);
        }

        return response()->json([
            'message' => $result->needs_review ? 'تم حفظ الدرجات. ما زالت هناك إجابات بانتظار التصحيح.' : 'تم اعتماد النتيجة النهائية.',
            'result' => Present::result($result, forStaff: true),
            'review' => $this->presenter->review($result, revealAnswers: true),
        ]);
    }

    private function load(int $id): QuizResult
    {
        return QuizResult::with(['quiz', 'user', 'attempt.quiz', 'attempt.answers'])->findOrFail($id);
    }
}
