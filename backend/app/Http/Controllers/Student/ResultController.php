<?php

namespace App\Http\Controllers\Student;

use App\Application\Quiz\Services\AttemptPresenter;
use App\Application\Quiz\Services\QuizAttemptService;
use App\Http\Controllers\Controller;
use App\Http\Resources\Present;
use App\Models\QuizResult;
use App\Support\ApiPaginator;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class ResultController extends Controller
{
    public function __construct(
        private readonly AttemptPresenter $presenter,
        private readonly QuizAttemptService $attempts,
    ) {}

    /** GET /my/quiz-results */
    public function index(Request $request): JsonResponse
    {
        $this->attempts->finalizeExpiredFor($request->user());

        $results = QuizResult::where('user_id', $request->user()->id)
            ->with('quiz')
            ->orderByDesc('id')
            ->paginate(min(100, max(1, $request->integer('per_page', 20))));

        return response()->json(ApiPaginator::envelope($results, fn (QuizResult $r) => Present::result($r)));
    }

    /**
     * GET /quizzes/{quiz}/results/{result}
     * A result with its per-question review, honouring the quiz visibility settings.
     */
    public function show(Request $request, int $quizId, int $resultId): JsonResponse
    {
        $result = QuizResult::where('quiz_id', $quizId)
            ->where('user_id', $request->user()->id)
            ->with(['quiz', 'attempt.quiz', 'attempt.answers'])
            ->findOrFail($resultId);

        $reveal = (bool) $result->quiz->show_correct_answers;

        return response()->json([
            'result' => Present::result($result),
            'review' => $reveal ? $this->presenter->review($result, revealAnswers: true) : [],
        ]);
    }
}
