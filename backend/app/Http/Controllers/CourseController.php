<?php

namespace App\Http\Controllers;

use App\Http\Resources\Present;
use App\Models\Course;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class CourseController extends Controller
{
    /** Public catalogue: active courses only. */
    public function index(Request $request): JsonResponse
    {
        $courses = Course::active()
            ->withCount('lessons')
            ->withSum('lessons', 'duration_in_seconds')
            ->when($request->filled('section'), fn ($q) => $q->where('section', $request->query('section')))
            ->orderBy('id')
            ->get();

        return response()->json($courses->map(fn (Course $course) => Present::course($course))->values());
    }

    /** Public course page with its full curriculum. */
    public function show(int $id): JsonResponse
    {
        $withQuizzes = fn ($query) => $query->with(['quizzes' => fn ($q) => $q->available()]);

        $course = Course::active()
            ->withCount('lessons')
            ->withSum('lessons', 'duration_in_seconds')
            ->with([
                'lessonGroups.lessons' => $withQuizzes,
                'lessons' => $withQuizzes,
            ])
            ->findOrFail($id);

        return response()->json(Present::course($course, withContent: true));
    }
}
