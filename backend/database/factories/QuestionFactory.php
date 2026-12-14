<?php

namespace Database\Factories;

use App\Models\Question;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<Question> */
class QuestionFactory extends Factory
{
    public function definition(): array
    {
        return [
            'type' => 'multiple_choice',
            'content' => 'سؤال '.fake()->unique()->numberBetween(1, 100000).'؟',
            'difficulty' => 'medium',
            'points' => 10,
            'created_by' => User::factory()->admin(),
        ];
    }

    public function type(string $type): static
    {
        return $this->state(fn () => ['type' => $type]);
    }

    /**
     * Attach option rows after creation.
     *
     * @param  list<array{0:string,1?:bool,2?:string|null}>  $options  [content, is_correct, match_target]
     */
    public function withOptions(array $options): static
    {
        return $this->afterCreating(function (Question $question) use ($options) {
            foreach ($options as $index => $option) {
                $question->options()->create([
                    'content' => $option[0],
                    'is_correct' => $option[1] ?? true,
                    'match_target' => $option[2] ?? null,
                    'order_number' => $index,
                ]);
            }
        });
    }
}
