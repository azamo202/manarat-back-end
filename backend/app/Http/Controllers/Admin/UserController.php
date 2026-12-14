<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Http\Resources\Present;
use App\Models\LessonProgress;
use App\Models\QuizResult;
use App\Models\User;
use App\Support\ApiPaginator;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class UserController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $search = trim((string) $request->query('search', ''));

        $users = User::query()
            ->when($request->query('role') === 'admin', fn ($q) => $q->where('is_admin', true))
            ->when($request->query('role') === 'student', fn ($q) => $q->where('is_admin', false))
            ->when($search !== '', fn ($q) => $q->where(fn ($w) => $w
                ->where('full_name', 'like', "%{$search}%")
                ->orWhere('email', 'like', "%{$search}%")
                ->orWhere('phone_number', 'like', "%{$search}%")
                ->orWhere('city', 'like', "%{$search}%")))
            ->withCount([
                'lessonProgress as completed_lessons_count' => fn ($q) => $q->where('is_completed', true),
                'quizResults as passed_quizzes_count' => fn ($q) => $q->where('passed', true),
            ])
            ->latest('id')
            ->paginate(min(100, max(1, $request->integer('per_page', 20))));

        return response()->json(ApiPaginator::envelope($users, fn (User $user) => Present::user($user) + [
            'completed_lessons_count' => (int) $user->completed_lessons_count,
            'passed_quizzes_count' => (int) $user->passed_quizzes_count,
        ]));
    }

    public function show(int $id): JsonResponse
    {
        $user = User::findOrFail($id);

        $progress = LessonProgress::where('user_id', $user->id)
            ->with('lesson.course:id,title')
            ->get()
            ->filter(fn (LessonProgress $row) => $row->lesson?->course !== null)
            ->groupBy(fn (LessonProgress $row) => $row->lesson->course_id)
            ->map(fn ($rows) => [
                'course_id' => $rows->first()->lesson->course->id,
                'course_title' => $rows->first()->lesson->course->title,
                'started_lessons' => $rows->count(),
                'completed_lessons' => $rows->where('is_completed', true)->count(),
                'last_activity_at' => $rows->max('updated_at')?->toIso8601String(),
            ])
            ->values();

        $results = QuizResult::where('user_id', $user->id)
            ->with('quiz')
            ->latest('id')
            ->limit(50)
            ->get()
            ->map(fn (QuizResult $result) => Present::result($result, forStaff: true))
            ->values();

        return response()->json([
            'user' => Present::user($user),
            'courses' => $progress,
            'results' => $results,
        ]);
    }

    /** Promote / demote. An admin can never change their own role (no accidental lock-out). */
    public function updateRole(Request $request, int $id): JsonResponse
    {
        $validated = $request->validate(['is_admin' => ['required', 'boolean']]);
        $user = User::findOrFail($id);

        if ($user->is($request->user())) {
            return response()->json(['message' => 'لا يمكنك تغيير صلاحيات حسابك الحالي.'], 422);
        }

        $user->forceFill(['is_admin' => $validated['is_admin']])->save();

        return response()->json([
            'message' => $user->is_admin ? 'تمت ترقية المستخدم إلى مدير.' : 'تم سحب صلاحيات المدير.',
            'user' => Present::user($user),
        ]);
    }

    public function destroy(Request $request, int $id): JsonResponse
    {
        $user = User::findOrFail($id);

        if ($user->is($request->user())) {
            return response()->json(['message' => 'لا يمكنك حذف حسابك الحالي.'], 422);
        }

        if ($user->is_admin) {
            return response()->json(['message' => 'اسحب صلاحيات المدير أولاً قبل حذف الحساب.'], 422);
        }

        $user->tokens()->delete();
        $user->delete();

        return response()->json(['message' => 'تم حذف المستخدم.']);
    }
}
