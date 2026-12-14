<?php

namespace Database\Factories;

use App\Models\Course;
use App\Models\Lesson;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<Lesson> */
class LessonFactory extends Factory
{
    public function definition(): array
    {
        return [
            'course_id' => Course::factory(),
            'title' => 'درس '.fake()->unique()->numberBetween(1, 100000),
            'youtube_video_id' => 'aqz-KE-bpKQ',
            'duration_in_seconds' => 600,
            'order_number' => 1,
        ];
    }
}
