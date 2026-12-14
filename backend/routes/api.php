<?php

use App\Http\Controllers\Admin\CourseController as AdminCourseController;
use App\Http\Controllers\Admin\DashboardController;
use App\Http\Controllers\Admin\QuestionController;
use App\Http\Controllers\Admin\QuizController as AdminQuizController;
use App\Http\Controllers\Admin\ReviewController;
use App\Http\Controllers\Admin\UserController;
use App\Http\Controllers\AuthController;
use App\Http\Controllers\CourseController;
use App\Http\Controllers\LessonController;
use App\Http\Controllers\NotificationController;
use App\Http\Controllers\ProgressController;
use App\Http\Controllers\Student\AttemptController;
use App\Http\Controllers\Student\QuizController;
use App\Http\Controllers\Student\ResultController;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| Public
|--------------------------------------------------------------------------
*/
Route::get('/health', fn () => response()->json(['status' => 'ok', 'time' => now()->toIso8601String()]));

Route::middleware('throttle:10,1')->group(function () {
    Route::post('/register', [AuthController::class, 'register']);
    Route::post('/login', [AuthController::class, 'login']);
});

Route::get('/courses', [CourseController::class, 'index']);
Route::get('/courses/{id}', [CourseController::class, 'show'])->whereNumber('id');

/*
|--------------------------------------------------------------------------
| Authenticated (students and admins)
|--------------------------------------------------------------------------
*/
Route::middleware('auth:sanctum')->group(function () {
    // Account
    Route::post('/logout', [AuthController::class, 'logout']);
    Route::get('/user', [AuthController::class, 'me']);
    Route::put('/user', [AuthController::class, 'updateProfile']);
    Route::put('/user/password', [AuthController::class, 'updatePassword'])->middleware('throttle:6,1');

    Route::get('/notifications', [NotificationController::class, 'index']);
    Route::post('/notifications/read', [NotificationController::class, 'markAllRead']);

    // Learning
    Route::get('/lessons/{id}', [LessonController::class, 'show'])->whereNumber('id');
    Route::get('/my-courses', [ProgressController::class, 'myCourses']);
    Route::get('/my/learning-state', [ProgressController::class, 'learningState']);
    Route::get('/lessons/{lesson}/progress', [ProgressController::class, 'show'])->whereNumber('lesson');

    Route::middleware('throttle:120,1')->group(function () {
        Route::post('/lessons/{lesson}/progress', [ProgressController::class, 'sync'])->whereNumber('lesson');
        Route::post('/lessons/{lesson}/notes', [ProgressController::class, 'saveNotes'])->whereNumber('lesson');
    });

    // Quizzes
    Route::get('/quizzes', [QuizController::class, 'index']);
    Route::get('/quizzes/{quiz}', [QuizController::class, 'show'])->whereNumber('quiz');
    Route::get('/my/quiz-results', [ResultController::class, 'index']);
    Route::get('/quizzes/{quiz}/results/{result}', [ResultController::class, 'show'])->whereNumber(['quiz', 'result']);

    Route::post('/quizzes/{quiz}/attempts', [AttemptController::class, 'start'])
        ->whereNumber('quiz')->middleware('throttle:20,1');
    Route::get('/quizzes/{quiz}/attempts/{attempt}', [AttemptController::class, 'show'])->whereNumber(['quiz', 'attempt']);
    Route::put('/quizzes/{quiz}/attempts/{attempt}/answers', [AttemptController::class, 'saveAnswers'])
        ->whereNumber(['quiz', 'attempt'])->middleware('throttle:120,1');
    Route::post('/quizzes/{quiz}/attempts/{attempt}/submit', [AttemptController::class, 'submit'])
        ->whereNumber(['quiz', 'attempt']);

    /*
    |----------------------------------------------------------------------
    | Admin
    |----------------------------------------------------------------------
    */
    Route::middleware('admin')->prefix('admin')->group(function () {
        Route::get('/stats', [DashboardController::class, 'stats']);

        Route::get('/users', [UserController::class, 'index']);
        Route::get('/users/{id}', [UserController::class, 'show'])->whereNumber('id');
        Route::put('/users/{id}/role', [UserController::class, 'updateRole'])->whereNumber('id');
        Route::delete('/users/{id}', [UserController::class, 'destroy'])->whereNumber('id');

        // Courses, groups and lessons. Updates with files use POST (multipart cannot be sent with PUT).
        Route::get('/courses', [AdminCourseController::class, 'index']);
        Route::post('/courses', [AdminCourseController::class, 'store']);
        Route::get('/courses/{id}', [AdminCourseController::class, 'show'])->whereNumber('id');
        Route::match(['post', 'put'], '/courses/{id}', [AdminCourseController::class, 'update'])->whereNumber('id');
        Route::delete('/courses/{id}', [AdminCourseController::class, 'destroy'])->whereNumber('id');
        Route::post('/courses/{id}/reorder', [AdminCourseController::class, 'reorder'])->whereNumber('id');

        Route::post('/lesson-groups', [AdminCourseController::class, 'storeGroup']);
        Route::match(['post', 'put'], '/lesson-groups/{id}', [AdminCourseController::class, 'updateGroup'])->whereNumber('id');
        Route::delete('/lesson-groups/{id}', [AdminCourseController::class, 'destroyGroup'])->whereNumber('id');

        Route::post('/lessons', [AdminCourseController::class, 'storeLesson']);
        Route::put('/lessons/{id}', [AdminCourseController::class, 'updateLesson'])->whereNumber('id');
        Route::delete('/lessons/{id}', [AdminCourseController::class, 'destroyLesson'])->whereNumber('id');

        // Question bank
        Route::get('/questions', [QuestionController::class, 'index']);
        Route::post('/questions', [QuestionController::class, 'store']);
        Route::match(['post', 'put'], '/questions/{id}', [QuestionController::class, 'update'])->whereNumber('id');
        Route::delete('/questions/{id}', [QuestionController::class, 'destroy'])->whereNumber('id');
        Route::delete('/questions/{id}/media/{media}', [QuestionController::class, 'destroyMedia'])->whereNumber(['id', 'media']);

        // Quizzes
        Route::get('/quizzes', [AdminQuizController::class, 'index']);
        Route::post('/quizzes', [AdminQuizController::class, 'store']);
        Route::get('/quizzes/{id}', [AdminQuizController::class, 'show'])->whereNumber('id');
        Route::put('/quizzes/{id}', [AdminQuizController::class, 'update'])->whereNumber('id');
        Route::delete('/quizzes/{id}', [AdminQuizController::class, 'destroy'])->whereNumber('id');
        Route::post('/quizzes/{id}/status', [AdminQuizController::class, 'setStatus'])->whereNumber('id');
        Route::post('/quizzes/{id}/duplicate', [AdminQuizController::class, 'duplicate'])->whereNumber('id');
        Route::put('/quizzes/{id}/questions', [AdminQuizController::class, 'syncQuestions'])->whereNumber('id');
        Route::get('/quizzes/{id}/analytics', [AdminQuizController::class, 'analytics'])->whereNumber('id');

        // Results and manual grading
        Route::get('/results', [ReviewController::class, 'index']);
        Route::get('/results/{id}', [ReviewController::class, 'show'])->whereNumber('id');
        Route::post('/results/{id}/grade', [ReviewController::class, 'grade'])->whereNumber('id');
    });
});
