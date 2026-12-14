<?php

namespace App\Application\Quiz\Services;

use App\Domain\Quiz\Enums\QuestionType;
use App\Models\Question;
use App\Models\QuizAnswer;
use App\Models\QuizAttempt;
use App\Support\TextNormalizer;
use Illuminate\Support\Collection;

/**
 * Pure grading rules. Persists the per-answer outcome and returns the totals;
 * creating the QuizResult row is the caller's responsibility.
 */
class GradingService
{
    /**
     * Grade every question of the quiz for this attempt.
     *
     * Unanswered questions get an explicit zero-point answer row so that the
     * review screen and the analytics always cover the whole quiz.
     *
     * @return array{raw_score:int, max_score:int, percentage:float, passed:bool, needs_review:bool}
     */
    public function grade(QuizAttempt $attempt): array
    {
        $quiz = $attempt->quiz;
        $questions = $quiz->questions()->with('options')->get();
        $answers = $attempt->answers()->get()->keyBy('question_id');

        $maxScore = 0;
        $rawScore = 0;
        $needsReview = false;

        foreach ($questions as $question) {
            $available = $question->pointsAvailable();
            $maxScore += $available;

            /** @var QuizAnswer $answer */
            $answer = $answers->get($question->id) ?? new QuizAnswer([
                'attempt_id' => $attempt->id,
                'question_id' => $question->id,
            ]);

            // A reviewer's mark is final: never overwrite it when re-grading.
            $reviewed = $question->needsManualGrading() && $answer->graded_at !== null;

            if (! $reviewed) {
                [$isCorrect, $earned] = $this->gradeAnswer($question, $answer, $available);

                $answer->is_correct = $isCorrect;
                $answer->points_earned = $earned;
                $answer->graded_at = $isCorrect === null ? null : now();
                $answer->save();
            }

            $rawScore += (int) $answer->points_earned;
            $needsReview = $needsReview || $answer->is_correct === null;
        }

        return $this->totals($rawScore, $maxScore, (int) $quiz->passing_score, $needsReview);
    }

    /**
     * Recompute the totals from already-graded answers (used after a manual review).
     *
     * @return array{raw_score:int, max_score:int, percentage:float, passed:bool, needs_review:bool}
     */
    public function summarize(QuizAttempt $attempt): array
    {
        $quiz = $attempt->quiz;
        $questions = $quiz->questions()->get();
        $answers = $attempt->answers()->get()->keyBy('question_id');

        $maxScore = 0;
        $rawScore = 0;
        $needsReview = false;

        foreach ($questions as $question) {
            $maxScore += $question->pointsAvailable();
            $answer = $answers->get($question->id);
            $rawScore += (int) ($answer?->points_earned ?? 0);

            if ($answer && $answer->is_correct === null) {
                $needsReview = true;
            }
        }

        return $this->totals($rawScore, $maxScore, (int) $quiz->passing_score, $needsReview);
    }

    /**
     * Grade one answer.
     *
     * @return array{0: bool|null, 1: int} [isCorrect (null = awaiting manual review), pointsEarned]
     */
    public function gradeAnswer(Question $question, QuizAnswer $answer, int $pointsAvailable): array
    {
        $value = is_array($answer->answer_value) ? $answer->answer_value : [];

        return match (true) {
            $question->type->isSingleChoice() => $this->gradeSingleChoice($question, $value, $pointsAvailable),
            $question->type === QuestionType::MultipleSelect => $this->gradeMultipleSelect($question, $value, $pointsAvailable),
            $question->type === QuestionType::Matching => $this->gradeMatching($question, $value, $pointsAvailable),
            $question->type === QuestionType::Ordering => $this->gradeOrdering($question, $value, $pointsAvailable),
            $question->type === QuestionType::FillInBlank => $this->gradeFillInBlank($question, $value, $pointsAvailable),
            default => $this->gradeText($question, $value, $pointsAvailable),
        };
    }

    private function gradeSingleChoice(Question $question, array $value, int $points): array
    {
        $selected = $value['selected_option_id'] ?? null;

        if (! is_numeric($selected)) {
            return [false, 0];
        }

        $isCorrect = in_array((int) $selected, $question->correctOptionIds(), true);

        return [$isCorrect, $isCorrect ? $points : 0];
    }

    private function gradeMultipleSelect(Question $question, array $value, int $points): array
    {
        $selected = $this->intList($value['selected_option_ids'] ?? []);

        if ($selected === []) {
            return [false, 0];
        }

        $correct = $question->correctOptionIds();
        sort($correct);
        sort($selected);

        $isCorrect = $correct === $selected;

        return [$isCorrect, $isCorrect ? $points : 0];
    }

    /**
     * Every left-hand item counts, not only the pairs the student chose to send:
     * partial credit is proportional to the number of correct pairs.
     */
    private function gradeMatching(Question $question, array $value, int $points): array
    {
        $options = $question->options;

        if ($options->isEmpty()) {
            return [false, 0];
        }

        $given = [];
        foreach ((array) ($value['pairs'] ?? []) as $pair) {
            if (is_array($pair) && isset($pair['left_id'])) {
                $given[(int) $pair['left_id']] = $pair['right_value'] ?? null;
            }
        }

        $correct = $options
            ->filter(fn ($option) => array_key_exists($option->id, $given)
                && TextNormalizer::normalize($given[$option->id]) === TextNormalizer::normalize($option->match_target)
                && TextNormalizer::normalize($option->match_target) !== '')
            ->count();

        return $this->proportional($correct, $options->count(), $points);
    }

    private function gradeOrdering(Question $question, array $value, int $points): array
    {
        $correctOrder = $question->options->pluck('id')->map(fn ($id) => (int) $id)->values()->all();
        $given = $this->intList($value['order'] ?? []);

        if ($given === [] || $correctOrder === []) {
            return [false, 0];
        }

        $isCorrect = $given === $correctOrder;

        return [$isCorrect, $isCorrect ? $points : 0];
    }

    private function gradeFillInBlank(Question $question, array $value, int $points): array
    {
        $blanks = $question->options->values();
        $given = array_values((array) ($value['answers'] ?? []));

        if ($blanks->isEmpty()) {
            return [false, 0];
        }

        $correct = 0;
        foreach ($blanks as $index => $blank) {
            if (TextNormalizer::matches($given[$index] ?? null, $blank->content)) {
                $correct++;
            }
        }

        return $this->proportional($correct, $blanks->count(), $points);
    }

    /**
     * Short answers are auto-graded when the question lists accepted answers;
     * otherwise (and for essays) a non-empty answer waits for a reviewer.
     */
    private function gradeText(Question $question, array $value, int $points): array
    {
        $text = TextNormalizer::normalize($value['text'] ?? null);

        if ($text === '') {
            return [false, 0];
        }

        if ($question->needsManualGrading()) {
            return [null, 0];
        }

        $isCorrect = $question->options->contains(
            fn ($option) => TextNormalizer::matches($text, $option->content)
        );

        return [$isCorrect, $isCorrect ? $points : 0];
    }

    private function proportional(int $correct, int $total, int $points): array
    {
        if ($total === 0) {
            return [false, 0];
        }

        return [$correct === $total, (int) round(($correct / $total) * $points)];
    }

    /** @return list<int> */
    private function intList(mixed $value): array
    {
        return Collection::wrap($value)
            ->filter(fn ($item) => is_numeric($item))
            ->map(fn ($item) => (int) $item)
            ->unique()
            ->values()
            ->all();
    }

    private function totals(int $rawScore, int $maxScore, int $passingScore, bool $needsReview): array
    {
        $percentage = $maxScore > 0 ? round(($rawScore / $maxScore) * 100, 2) : 0.0;

        return [
            'raw_score' => $rawScore,
            'max_score' => $maxScore,
            'percentage' => $percentage,
            'passed' => $maxScore > 0 && $percentage >= $passingScore,
            'needs_review' => $needsReview,
        ];
    }
}
