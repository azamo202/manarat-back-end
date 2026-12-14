<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Http\Resources\Present;
use App\Models\Course;
use App\Models\Lesson;
use App\Models\LessonGroup;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\Rule;

class CourseController extends Controller
{
    // ─── Courses ───────────────────────────────────────────────────────────────

    public function index(Request $request): JsonResponse
    {
        $courses = Course::withCount('lessons')
            ->withSum('lessons', 'duration_in_seconds')
            ->when($request->filled('section'), fn ($q) => $q->where('section', $request->query('section')))
            ->latest('id')
            ->get();

        return response()->json($courses->map(fn (Course $course) => Present::course($course))->values());
    }

    /** Full curriculum, including drafts — everything the admin editor needs. */
    public function show(int $id): JsonResponse
    {
        $course = Course::withCount('lessons')
            ->withSum('lessons', 'duration_in_seconds')
            ->with(['lessonGroups.lessons.quizzes', 'lessons.quizzes'])
            ->findOrFail($id);

        return response()->json(Present::course($course, withContent: true));
    }

    public function store(Request $request): JsonResponse
    {
        $data = $this->validateCourse($request);

        $data['is_active'] = $request->has('is_active') ? $request->boolean('is_active') : true;
        $data['section'] = $data['section'] ?? 'homepage';

        $data = $this->handleFile($request, $data, null, 'cover_image', 'courses');
        $data = $this->handleFile($request, $data, null, 'plan_file', 'courses/plans');

        $course = Course::create($data);

        return response()->json([
            'message' => 'تم إنشاء المقرر بنجاح.',
            'course' => Present::course($course),
        ], 201);
    }

    public function update(Request $request, int $id): JsonResponse
    {
        $course = Course::findOrFail($id);
        $data = $this->validateCourse($request);

        if ($request->has('is_active')) {
            $data['is_active'] = $request->boolean('is_active');
        }

        $data = $this->handleFile($request, $data, $course->cover_image, 'cover_image', 'courses');
        $data = $this->handleFile($request, $data, $course->plan_file, 'plan_file', 'courses/plans');

        $course->update($data);
        $course->loadCount('lessons');

        return response()->json([
            'message' => 'تم تحديث المقرر بنجاح.',
            'course' => Present::course($course),
        ]);
    }

    public function destroy(int $id): JsonResponse
    {
        Course::findOrFail($id)->delete();

        return response()->json(['message' => 'تم حذف المقرر.']);
    }

    // ─── Lesson groups ─────────────────────────────────────────────────────────

    public function storeGroup(Request $request): JsonResponse
    {
        $data = $request->validate([
            'course_id' => ['required', 'integer', 'exists:courses,id'],
            'title' => ['required', 'string', 'max:255'],
            'order_number' => ['nullable', 'integer', 'min:0'],
            'pdf_file' => ['nullable', 'file', 'mimes:pdf', 'max:20480'],
        ]);

        $data['order_number'] ??= (int) LessonGroup::where('course_id', $data['course_id'])->max('order_number') + 1;
        $data = $this->handleFile($request, $data, null, 'pdf_file', 'lesson_groups/pdfs');

        $group = LessonGroup::create($data);

        return response()->json([
            'message' => 'تمت إضافة المجموعة.',
            'lesson_group' => Present::lessonGroup($group),
        ], 201);
    }

    public function updateGroup(Request $request, int $id): JsonResponse
    {
        $group = LessonGroup::findOrFail($id);

        $data = $request->validate([
            'title' => ['required', 'string', 'max:255'],
            'order_number' => ['nullable', 'integer', 'min:0'],
            'pdf_file' => ['nullable', 'file', 'mimes:pdf', 'max:20480'],
            'delete_pdf_file' => ['nullable', 'boolean'],
        ]);

        $data['order_number'] ??= $group->order_number;
        $data = $this->handleFile($request, $data, $group->pdf_file, 'pdf_file', 'lesson_groups/pdfs');

        $group->update($data);

        return response()->json([
            'message' => 'تم تحديث المجموعة.',
            'lesson_group' => Present::lessonGroup($group),
        ]);
    }

    /** Lessons of a deleted group are kept and become ungrouped. */
    public function destroyGroup(int $id): JsonResponse
    {
        $group = LessonGroup::findOrFail($id);

        Lesson::where('lesson_group_id', $group->id)->update(['lesson_group_id' => null]);
        $group->delete();

        return response()->json(['message' => 'تم حذف المجموعة (ونُقلت دروسها إلى خارج المجموعات).']);
    }

    // ─── Lessons ───────────────────────────────────────────────────────────────

    public function storeLesson(Request $request): JsonResponse
    {
        $data = $this->validateLesson($request, creating: true);

        $data['order_number'] ??= (int) Lesson::where('course_id', $data['course_id'])
            ->where('lesson_group_id', $data['lesson_group_id'] ?? null)
            ->max('order_number') + 1;

        $lesson = Lesson::create($data);

        return response()->json([
            'message' => 'تمت إضافة الدرس.',
            'lesson' => Present::lesson($lesson),
        ], 201);
    }

    public function updateLesson(Request $request, int $id): JsonResponse
    {
        $lesson = Lesson::findOrFail($id);
        $request->merge(['course_id' => $lesson->course_id]);

        $data = $this->validateLesson($request, creating: false);
        $data['order_number'] ??= $lesson->order_number;

        $lesson->update($data);

        return response()->json([
            'message' => 'تم تحديث الدرس.',
            'lesson' => Present::lesson($lesson),
        ]);
    }

    public function destroyLesson(int $id): JsonResponse
    {
        Lesson::findOrFail($id)->delete();

        return response()->json(['message' => 'تم حذف الدرس.']);
    }

    /**
     * POST /admin/courses/{id}/reorder
     * Persist a drag-and-drop ordering of lessons (and their group) in one call.
     */
    public function reorder(Request $request, int $id): JsonResponse
    {
        $course = Course::findOrFail($id);

        $data = $request->validate([
            'lessons' => ['required', 'array'],
            'lessons.*.id' => ['required', 'integer'],
            'lessons.*.lesson_group_id' => ['nullable', 'integer', Rule::exists('lesson_groups', 'id')->where('course_id', $course->id)],
        ]);

        foreach ($data['lessons'] as $index => $item) {
            Lesson::where('course_id', $course->id)->whereKey($item['id'])->update([
                'order_number' => $index + 1,
                'lesson_group_id' => $item['lesson_group_id'] ?? null,
            ]);
        }

        return response()->json(['message' => 'تم حفظ الترتيب.']);
    }

    // ─── Helpers ───────────────────────────────────────────────────────────────

    private function validateCourse(Request $request): array
    {
        $data = $request->validate([
            'title' => ['required', 'string', 'max:255'],
            'description' => ['nullable', 'string', 'max:5000'],
            'teacher' => ['nullable', 'string', 'max:255'],
            'level' => ['nullable', 'string', 'max:100'],
            'is_active' => ['nullable', 'boolean'],
            'section' => ['nullable', 'string', 'in:homepage,general'],
            'cover_image' => ['nullable', 'image', 'mimes:jpeg,png,jpg,gif,webp', 'max:4096'],
            'delete_cover_image' => ['nullable', 'boolean'],
            'plan_file' => ['nullable', 'file', 'mimes:pdf', 'max:20480'],
            'delete_plan_file' => ['nullable', 'boolean'],
        ]);

        unset($data['is_active']);

        return $data;
    }

    private function validateLesson(Request $request, bool $creating): array
    {
        if ($request->filled('youtube_video_id')) {
            $request->merge(['youtube_video_id' => Lesson::extractYoutubeId((string) $request->input('youtube_video_id'))]);
        }

        $courseId = $request->input('course_id');

        return $request->validate([
            'course_id' => [$creating ? 'required' : 'sometimes', 'integer', 'exists:courses,id'],
            'title' => ['required', 'string', 'max:255'],
            'youtube_video_id' => ['required', 'string', 'regex:/^[A-Za-z0-9_-]{11}$/'],
            'duration_in_seconds' => ['required', 'integer', 'min:1', 'max:86400'],
            'order_number' => ['nullable', 'integer', 'min:0'],
            'lesson_group_id' => ['nullable', 'integer', Rule::exists('lesson_groups', 'id')->where('course_id', $courseId)],
        ], [
            'youtube_video_id.regex' => 'رابط أو معرّف فيديو يوتيوب غير صحيح.',
        ]);
    }

    /**
     * Store an uploaded file (replacing the old one) or honour a `delete_<field>` flag.
     */
    private function handleFile(Request $request, array $data, ?string $current, string $field, string $directory): array
    {
        $deleteFlag = "delete_{$field}";
        $delete = $request->boolean($deleteFlag);
        unset($data[$deleteFlag], $data[$field]);

        if ($request->hasFile($field)) {
            $data[$field] = $request->file($field)->store($directory, 'public');
        } elseif ($delete) {
            $data[$field] = null;
        } else {
            return $data;
        }

        if ($current) {
            Storage::disk('public')->delete($current);
        }

        return $data;
    }
}
