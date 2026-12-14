<?php

namespace App\Application\Quiz\Services;

use App\Domain\Quiz\Enums\AttemptStatus;
use App\Domain\Quiz\Enums\QuizStatus;
use App\Models\Quiz;
use App\Models\QuizAnswer;
use App\Models\QuizAttempt;
use App\Models\QuizResult;

/**
 * Analytics are computed on demand straight from attempts/answers, so they can
 * never drift out of sync with the real data (no counters to maintain).
 */
class QuizAnalyticsService
{
    public function overview(): array
    {
        $results = QuizResult::count();

        return [
            'total_quizzes' => Quiz::count(),
            'published_quizzes' => Quiz::where('status', QuizStatus::Published->value)->count(),
            'total_attempts' => QuizAttempt::count(),
            'total_submissions' => $results,
            'pending_reviews' => QuizResult::where('needs_review', true)->count(),
            'overall_pass_rate' => $results > 0
                ? round(QuizResult::where('passed', true)->count() / $results * 100, 2)
                : 0.0,
            'avg_score' => round((float) QuizResult::avg('percentage'), 2),
        ];
    }

    public function forQuiz(Quiz $quiz): array
    {
        $totalAttempts = QuizAttempt::where('quiz_id', $quiz->id)->count();
        $inProgress = QuizAttempt::where('quiz_id', $quiz->id)
            ->where('status', AttemptStatus::InProgress->value)
            ->count();

        $results = QuizResult::where('quiz_id', $quiz->id);
        $completed = (clone $results)->count();
        $passCount = (clone $results)->where('passed', true)->count();

        $overview = [
            'total_attempts' => $totalAttempts,
            'in_progress_attempts' => $inProgress,
            'completed_attempts' => $completed,
            'unique_students' => (clone $results)->distinct()->count('user_id'),
            'pass_count' => $passCount,
            'fail_count' => $completed - $passCount,
            'pending_reviews' => (clone $results)->where('needs_review', true)->count(),
            'pass_rate' => $completed > 0 ? round($passCount / $completed * 100, 2) : 0.0,
            'completion_rate' => $totalAttempts > 0 ? round($completed / $totalAttempts * 100, 2) : 0.0,
            'avg_score' => round((float) (clone $results)->avg('percentage'), 2),
            'highest_score' => round((float) (clone $results)->max('percentage'), 2),
            'lowest_score' => round((float) (clone $results)->min('percentage'), 2),
            'avg_duration_seconds' => (int) round((float) (clone $results)->avg('duration_seconds')),
        ];

        // Score distribution in five 20-point buckets.
        $distribution = array_fill(0, 5, 0);
        foreach ((clone $results)->pluck('percentage') as $percentage) {
            $distribution[min(4, (int) floor(((float) $percentage) / 20))]++;
        }

        return [
            'quiz' => ['id' => $quiz->id, 'title' => $quiz->title, 'passing_score' => $quiz->passing_score],
            'overview' => $overview,
            'score_distribution' => collect($distribution)->map(fn ($count, $i) => [
                'label' => ($i * 20).'–'.(($i + 1) * 20).'%',
                'count' => $count,
            ])->values()->all(),
            'questions' => $this->questionPerformance($quiz),
            'top_students' => $this->students($quiz, true),
            'struggling_students' => $this->students($quiz, false),
        ];
    }

    private function questionPerformance(Quiz $quiz): array
    {
        $stats = QuizAnswer::query()
            ->join('quiz_attempts', 'quiz_attempts.id', '=', 'quiz_answers.attempt_id')
            ->join('quiz_results', 'quiz_results.attempt_id', '=', 'quiz_attempts.id')
            ->where('quiz_attempts.quiz_id', $quiz->id)
            ->groupBy('quiz_answers.question_id')
            ->selectRaw('quiz_answers.question_id as question_id')
            ->selectRaw('COUNT(*) as total')
            ->selectRaw('SUM(CASE WHEN quiz_answers.is_correct = 1 THEN 1 ELSE 0 END) as correct_count')
            ->selectRaw('SUM(CASE WHEN quiz_answers.is_correct = 0 AND quiz_answers.answer_value IS NOT NULL THEN 1 ELSE 0 END) as wrong_count')
            ->selectRaw('SUM(CASE WHEN quiz_answers.answer_value IS NULL THEN 1 ELSE 0 END) as skip_count')
            ->selectRaw('AVG(quiz_answers.time_spent_seconds) as avg_time')
            ->get()
            ->keyBy('question_id');

        return $quiz->questions()->get()->map(function ($question) use ($stats) {
            $row = $stats->get($question->id);
            $total = (int) ($row->total ?? 0);

            return [
                'question_id' => $question->id,
                'content' => $question->content,
                'type' => $question->type->value,
                'type_label' => $question->type->label(),
                'total_answers' => $total,
                'correct_count' => (int) ($row->correct_count ?? 0),
                'wrong_count' => (int) ($row->wrong_count ?? 0),
                'skip_count' => (int) ($row->skip_count ?? 0),
                'correct_rate' => $total > 0 ? round(((int) $row->correct_count) / $total * 100, 2) : 0.0,
                'avg_time_seconds' => (int) round((float) ($row->avg_time ?? 0)),
            ];
        })->values()->all();
    }

    private function students(Quiz $quiz, bool $passed): array
    {
        return QuizResult::where('quiz_id', $quiz->id)
            ->where('passed', $passed)
            ->with('user:id,full_name,email')
            ->orderBy('percentage', $passed ? 'desc' : 'asc')
            ->limit(10)
            ->get()
            ->map(fn (QuizResult $result) => [
                'result_id' => $result->id,
                'user_id' => $result->user_id,
                'full_name' => $result->user?->full_name,
                'email' => $result->user?->email,
                'percentage' => $result->percentage,
                'attempt_number' => $result->attempt_number,
            ])
            ->all();
    }
}
