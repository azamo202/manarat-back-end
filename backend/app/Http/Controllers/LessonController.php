<?php

namespace App\Http\Controllers;

use App\Http\Resources\Present;
use App\Models\Lesson;
use Illuminate\Http\JsonResponse;

class LessonController extends Controller
{
    public function show(int $id): JsonResponse
    {
        $lesson = Lesson::with(['course', 'lessonGroup', 'quizzes' => fn ($q) => $q->available()])
            ->whereHas('course', fn ($q) => $q->where('is_active', true))
            ->findOrFail($id);

        return response()->json(Present::lesson($lesson) + [
            'course' => ['id' => $lesson->course->id, 'title' => $lesson->course->title],
            'lesson_group' => $lesson->lessonGroup ? Present::lessonGroup($lesson->lessonGroup) : null,
        ]);
    }
}
