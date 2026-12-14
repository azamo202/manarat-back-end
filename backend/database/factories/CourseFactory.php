<?php

namespace Database\Factories;

use App\Models\Course;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<Course> */
class CourseFactory extends Factory
{
    public function definition(): array
    {
        return [
            'title' => 'مقرر '.fake()->unique()->numberBetween(1, 100000),
            'description' => fake()->sentence(12),
            'teacher' => 'الشيخ '.fake()->name(),
            'level' => fake()->randomElement(['مبتدئ', 'متوسط', 'متقدم']),
            'section' => 'homepage',
            'is_active' => true,
        ];
    }

    public function inactive(): static
    {
        return $this->state(fn () => ['is_active' => false]);
    }
}
