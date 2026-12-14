<?php

namespace App\Http\Controllers\Admin;

use App\Application\Quiz\Services\QuizAnalyticsService;
use App\Http\Controllers\Controller;
use App\Http\Resources\Present;
use App\Models\Course;
use App\Models\Lesson;
use App\Models\LessonProgress;
use App\Models\User;
use Illuminate\Http\JsonResponse;

class DashboardController extends Controller
{
    public function stats(QuizAnalyticsService $analytics): JsonResponse
    {
        $since = now()->subDays(13)->startOfDay();
        $signups = User::where('is_admin', false)
            ->where('created_at', '>=', $since)
            ->get(['created_at'])
            ->countBy(fn (User $user) => $user->created_at->toDateString());

        $days = [];
        for ($i = 0; $i < 14; $i++) {
            $date = $since->copy()->addDays($i)->toDateString();
            $days[] = ['date' => $date, 'count' => (int) ($signups[$date] ?? 0)];
        }

        return response()->json([
            'users_count' => User::where('is_admin', false)->count(),
            'admins_count' => User::where('is_admin', true)->count(),
            'courses_count' => Course::count(),
            'active_courses' => Course::where('is_active', true)->count(),
            'lessons_count' => Lesson::count(),
            'total_watches' => LessonProgress::where('is_completed', true)->count(),
            'active_learners' => LessonProgress::where('updated_at', '>=', now()->subDays(7))->distinct()->count('user_id'),
            'quizzes' => $analytics->overview(),
            'signups' => $days,
            'recent_users' => User::where('is_admin', false)->latest('id')->limit(5)->get()
                ->map(fn (User $user) => Present::user($user))->values(),
        ]);
    }
}
