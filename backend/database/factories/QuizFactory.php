<?php

namespace Database\Factories;

use App\Models\Quiz;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<Quiz> */
class QuizFactory extends Factory
{
    public function definition(): array
    {
        return [
            'title' => 'اختبار '.fake()->unique()->numberBetween(1, 100000),
            'description' => fake()->sentence(),
            'difficulty' => 'medium',
            'passing_score' => 60,
            'time_limit_minutes' => null,
            'max_attempts' => 0,
            'shuffle_questions' => false,
            'shuffle_answers' => false,
            'show_correct_answers' => true,
            'show_score_after_submit' => true,
            'status' => 'draft',
            'created_by' => User::factory()->admin(),
        ];
    }

    public function published(): static
    {
        return $this->state(fn () => ['status' => 'published']);
    }
}
