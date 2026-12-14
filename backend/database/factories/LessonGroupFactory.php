<?php

namespace Database\Factories;

use App\Models\Course;
use App\Models\LessonGroup;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<LessonGroup> */
class LessonGroupFactory extends Factory
{
    public function definition(): array
    {
        return [
            'course_id' => Course::factory(),
            'title' => 'مجموعة '.fake()->unique()->numberBetween(1, 100000),
            'order_number' => 1,
        ];
    }
}
