<?php

namespace App\Http\Controllers;

use App\Http\Resources\Present;
use App\Models\Course;
use App\Models\Lesson;
use App\Models\LessonProgress;
use App\Models\QuizResult;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class ProgressController extends Controller
{
    /** Progress + personal notes for one lesson. */
    public function show(Request $request, int $lessonId): JsonResponse
    {
        $progress = LessonProgress::where('user_id', $request->user()->id)
            ->where('lesson_id', $lessonId)
            ->first();

        return response()->json([
            'current_second' => (int) ($progress?->current_second ?? 0),
            'is_completed' => (bool) ($progress?->is_completed ?? false),
            'personal_notes' => $progress?->personal_notes,
        ]);
    }

    /**
     * Sync watch progress. `seconds` is the amount actually watched, so it only
     * ever moves forward; `completed` lets the student mark the lesson done.
     */
    public function sync(Request $request, int $lessonId): JsonResponse
    {
        $validated = $request->validate([
            'seconds' => ['required', 'integer', 'min:0'],
            'completed' => ['sometimes', 'boolean'],
        ]);

        $lesson = Lesson::findOrFail($lessonId);
        $progress = $this->progressFor($request, $lesson);

        $duration = max(1, (int) $lesson->duration_in_seconds);
        $seconds = min((int) $validated['seconds'], $duration);
        $threshold = (float) config('manarat.completion_threshold', 0.9);

        $progress->current_second = max((int) $progress->current_second, $seconds);
        $progress->is_completed = $progress->is_completed
            || $request->boolean('completed')
            || $progress->current_second >= $threshold * $duration;
        $progress->save();

        return response()->json([
            'current_second' => (int) $progress->current_second,
            'is_completed' => (bool) $progress->is_completed,
        ]);
    }

    public function saveNotes(Request $request, int $lessonId): JsonResponse
    {
        $validated = $request->validate([
            'notes' => ['nullable', 'string', 'max:10000'],
        ]);

        $progress = $this->progressFor($request, Lesson::findOrFail($lessonId));
        $progress->personal_notes = $validated['notes'] ?? null;
        $progress->save();

        return response()->json(['message' => 'تم حفظ الملاحظات.']);
    }

    /**
     * Everything the app needs to decide which lessons are unlocked:
     * completed lessons, attempted quizzes and passed quizzes.
     */
    public function learningState(Request $request): JsonResponse
    {
        $userId = $request->user()->id;

        $results = QuizResult::where('user_id', $userId)->get(['quiz_id', 'passed']);

        return response()->json([
            'completed_lesson_ids' => LessonProgress::where('user_id', $userId)
                ->where('is_completed', true)
                ->pluck('lesson_id')
                ->map(fn ($id) => (int) $id)
                ->values(),
            'attempted_quiz_ids' => $results->pluck('quiz_id')->unique()->map(fn ($id) => (int) $id)->values(),
            'passed_quiz_ids' => $results->where('passed', true)->pluck('quiz_id')->unique()->map(fn ($id) => (int) $id)->values(),
        ]);
    }

    /** Courses the student has started, with progress and where to resume. */
    public function myCourses(Request $request): JsonResponse
    {
        $userId = $request->user()->id;

        $progress = LessonProgress::where('user_id', $userId)
            ->with('lesson:id,course_id,title')
            ->get()
            ->filter(fn (LessonProgress $row) => $row->lesson !== null)
            ->groupBy(fn (LessonProgress $row) => $row->lesson->course_id);

        $courses = Course::active()
            ->whereIn('id', $progress->keys())
            ->withCount('lessons')
            ->withSum('lessons', 'duration_in_seconds')
            ->get();

        $payload = $courses->map(function (Course $course) use ($progress) {
            $rows = $progress->get($course->id);
            $last = $rows->sortByDesc('updated_at')->first();

            return Present::course($course) + [
                'completed_lessons_count' => $rows->where('is_completed', true)->count(),
                'last_lesson' => $last ? ['id' => $last->lesson->id, 'title' => $last->lesson->title] : null,
                'last_activity_at' => $last?->updated_at?->toIso8601String(),
            ];
        })->sortByDesc('last_activity_at')->values();

        return response()->json($payload);
    }

    private function progressFor(Request $request, Lesson $lesson): LessonProgress
    {
        return LessonProgress::firstOrCreate(
            ['user_id' => $request->user()->id, 'lesson_id' => $lesson->id],
            ['current_second' => 0, 'is_completed' => false],
        );
    }
}
