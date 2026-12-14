<?php

namespace App\Application\Quiz\Services;

use App\Domain\Quiz\Enums\QuestionType;
use App\Models\Question;
use App\Models\QuestionMedia;
use App\Models\QuizAnswer;
use App\Models\QuizAttempt;
use App\Models\QuizResult;
use Illuminate\Support\Collection;

/**
 * Builds the JSON a student is allowed to see.
 *
 * While an attempt is open nothing that reveals an answer may leave the
 * server: no `is_correct`, no match targets in order, no blank contents,
 * no accepted answers, and ordering items always arrive scrambled.
 */
class AttemptPresenter
{
    /** Questions of an attempt, in the order this student must see them. */
    public function questions(QuizAttempt $attempt): array
    {
        return $this->orderedQuestions($attempt)
            ->map(fn (Question $question) => $this->studentQuestion($question, $attempt))
            ->values()
            ->all();
    }

    /**
     * Per-question breakdown of a finished attempt.
     *
     * @param  bool  $revealAnswers  Whether correct answers / explanations may be shown.
     */
    public function review(QuizResult $result, bool $revealAnswers): array
    {
        $attempt = $result->attempt;
        $answers = $attempt->answers->keyBy('question_id');

        return $this->orderedQuestions($attempt)
            ->map(function (Question $question) use ($attempt, $answers, $revealAnswers) {
                /** @var QuizAnswer|null $answer */
                $answer = $answers->get($question->id);

                $row = $this->studentQuestion($question, $attempt) + [
                    'answer_id' => $answer?->id,
                    'answer_value' => $answer?->answer_value,
                    'answered' => $answer?->answer_value !== null,
                    'is_correct' => $answer?->is_correct,
                    'pending' => $answer !== null && $answer->is_correct === null,
                    'points_earned' => (int) ($answer?->points_earned ?? 0),
                    'feedback' => $answer?->feedback,
                ];

                if ($revealAnswers) {
                    $row['explanation'] = $question->explanation;
                    $row['correct'] = $this->answerKey($question);
                }

                return $row;
            })
            ->values()
            ->all();
    }

    private function orderedQuestions(QuizAttempt $attempt): Collection
    {
        $questions = $attempt->quiz->questions()->with(['options', 'media'])->get();

        $order = $attempt->shuffled_question_order;
        if (is_array($order) && $order !== []) {
            $position = array_flip(array_map('intval', $order));
            $questions = $questions->sortBy(fn (Question $q) => $position[$q->id] ?? PHP_INT_MAX)->values();
        }

        return $questions;
    }

    private function studentQuestion(Question $question, QuizAttempt $attempt): array
    {
        $payload = [
            'id' => $question->id,
            'type' => $question->type->value,
            'type_label' => $question->type->label(),
            'content' => $question->content,
            'hint' => $question->hint,
            'points' => $question->pointsAvailable(),
            'media' => $question->media->map(fn (QuestionMedia $media) => self::media($media))->values()->all(),
            'options' => [],
        ];

        $type = $question->type;

        if ($type->isChoice() || $type === QuestionType::Ordering) {
            $payload['options'] = $this->orderedOptions($question, $attempt)
                ->map(fn ($option) => ['id' => $option->id, 'content' => $option->content])
                ->values()
                ->all();
        } elseif ($type === QuestionType::Matching) {
            $payload['options'] = $question->options
                ->map(fn ($option) => ['id' => $option->id, 'content' => $option->content])
                ->values()
                ->all();

            // Targets are de-duplicated and deterministically scrambled per attempt.
            $payload['match_targets'] = $question->options
                ->pluck('match_target')
                ->filter(fn ($target) => $target !== null && $target !== '')
                ->unique()
                ->sortBy(fn ($target) => crc32($attempt->id.':'.$question->id.':'.$target))
                ->values()
                ->all();
        } elseif ($type === QuestionType::FillInBlank) {
            $payload['blanks_count'] = max(1, $question->options->count());
        }

        return $payload;
    }

    private function orderedOptions(Question $question, QuizAttempt $attempt): Collection
    {
        $orders = $attempt->shuffled_answer_orders ?? [];
        $order = $orders[$question->id] ?? $orders[(string) $question->id] ?? null;

        if (! is_array($order) || $order === []) {
            return $question->options;
        }

        $position = array_flip(array_map('intval', $order));

        return $question->options->sortBy(fn ($option) => $position[$option->id] ?? PHP_INT_MAX)->values();
    }

    /** The correct answer in a shape that mirrors the student's `answer_value`. */
    private function answerKey(Question $question): array
    {
        $type = $question->type;
        $options = $question->options;

        return match (true) {
            $type->isSingleChoice() => [
                'selected_option_id' => $question->correctOptionIds()[0] ?? null,
            ],
            $type === QuestionType::MultipleSelect => [
                'selected_option_ids' => $question->correctOptionIds(),
            ],
            $type === QuestionType::Ordering => [
                'order' => $options->pluck('id')->map(fn ($id) => (int) $id)->values()->all(),
            ],
            $type === QuestionType::Matching => [
                'pairs' => $options->map(fn ($o) => ['left_id' => $o->id, 'right_value' => $o->match_target])->values()->all(),
            ],
            $type === QuestionType::FillInBlank => [
                'answers' => $options->pluck('content')->values()->all(),
            ],
            default => [
                'accepted' => $options->pluck('content')->values()->all(),
            ],
        };
    }

    public static function media(QuestionMedia $media): array
    {
        return [
            'id' => $media->id,
            'type' => $media->type,
            'url' => asset('storage/'.ltrim($media->file_path, '/')),
            'alt_text' => $media->alt_text,
        ];
    }
}
