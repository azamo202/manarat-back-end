<?php

namespace Tests;

use App\Models\Lesson;
use App\Models\LessonProgress;
use App\Models\Question;
use App\Models\Quiz;
use App\Models\User;
use Illuminate\Foundation\Testing\TestCase as BaseTestCase;

abstract class TestCase extends BaseTestCase
{
    protected function admin(): User
    {
        return User::factory()->admin()->create();
    }

    protected function student(): User
    {
        return User::factory()->create();
    }

    /** @param list<array{0:string,1?:bool,2?:string|null}> $options */
    protected function question(string $type, array $options = [], int $points = 10): Question
    {
        return Question::factory()->type($type)->withOptions($options)->create(['points' => $points]);
    }

    /** A published quiz holding the given questions (in order). */
    protected function quizWith(array $questions, array $attributes = []): Quiz
    {
        $quiz = Quiz::factory()->published()->create($attributes);

        foreach (array_values($questions) as $index => $question) {
            $quiz->questions()->attach($question->id, ['order_number' => $index + 1]);
        }

        return $quiz;
    }

    protected function completeLesson(User $user, Lesson $lesson): void
    {
        LessonProgress::factory()->completed()->create(['user_id' => $user->id, 'lesson_id' => $lesson->id]);
    }

    /** Ids of the options of a question keyed by their content. */
    protected function optionIds(Question $question): array
    {
        return $question->options()->pluck('id', 'content')->all();
    }
}
