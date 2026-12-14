<?php

namespace App\Http\Resources;

use App\Application\Quiz\Services\AttemptPresenter;
use App\Models\Course;
use App\Models\Lesson;
use App\Models\LessonGroup;
use App\Models\Question;
use App\Models\Quiz;
use App\Models\QuizAttempt;
use App\Models\QuizResult;
use App\Models\User;

/**
 * Explicit, hand-written JSON shapes. Nothing is serialised implicitly, so a
 * new database column can never leak to clients by accident.
 */
final class Present
{
    public static function user(User $user): array
    {
        return [
            'id' => $user->id,
            'full_name' => $user->full_name,
            'email' => $user->email,
            'phone_number' => $user->phone_number,
            'city' => $user->city,
            'is_admin' => (bool) $user->is_admin,
            'created_at' => $user->created_at?->toIso8601String(),
        ];
    }

    public static function fileUrl(?string $path): ?string
    {
        return $path ? asset('storage/'.ltrim($path, '/')) : null;
    }

    public static function course(Course $course, bool $withContent = false): array
    {
        $data = [
            'id' => $course->id,
            'title' => $course->title,
            'description' => $course->description,
            'teacher' => $course->teacher,
            'level' => $course->level,
            'section' => $course->section,
            'is_active' => (bool) $course->is_active,
            'cover_image_url' => self::fileUrl($course->cover_image),
            'plan_file_url' => self::fileUrl($course->plan_file),
            'lessons_count' => (int) ($course->lessons_count ?? 0),
            'total_duration_seconds' => (int) ($course->lessons_sum_duration_in_seconds ?? 0),
            'created_at' => $course->created_at?->toIso8601String(),
        ];

        if ($withContent) {
            $data['lesson_groups'] = $course->lessonGroups
                ->map(fn (LessonGroup $group) => self::lessonGroup($group, true))
                ->values()->all();
            $data['lessons'] = $course->lessons
                ->whereNull('lesson_group_id')
                ->map(fn (Lesson $lesson) => self::lesson($lesson))
                ->values()->all();
        }

        return $data;
    }

    public static function lessonGroup(LessonGroup $group, bool $withLessons = false): array
    {
        $data = [
            'id' => $group->id,
            'course_id' => $group->course_id,
            'title' => $group->title,
            'order_number' => (int) $group->order_number,
            'pdf_file_url' => self::fileUrl($group->pdf_file),
        ];

        if ($withLessons) {
            $data['lessons'] = $group->lessons
                ->map(fn (Lesson $lesson) => self::lesson($lesson))
                ->values()->all();
        }

        return $data;
    }

    public static function lesson(Lesson $lesson): array
    {
        $data = [
            'id' => $lesson->id,
            'course_id' => $lesson->course_id,
            'lesson_group_id' => $lesson->lesson_group_id,
            'title' => $lesson->title,
            'youtube_video_id' => $lesson->youtube_video_id,
            'duration_in_seconds' => (int) $lesson->duration_in_seconds,
            'order_number' => (int) $lesson->order_number,
        ];

        if ($lesson->relationLoaded('quizzes')) {
            $data['quizzes'] = $lesson->quizzes->map(fn (Quiz $quiz) => [
                'id' => $quiz->id,
                'title' => $quiz->title,
                'passing_score' => $quiz->passing_score,
                'time_limit_minutes' => $quiz->time_limit_minutes,
            ])->values()->all();
        }

        return $data;
    }

    /** Quiz as seen by a student (no question content). */
    public static function quiz(Quiz $quiz): array
    {
        return [
            'id' => $quiz->id,
            'title' => $quiz->title,
            'description' => $quiz->description,
            'category' => $quiz->category,
            'difficulty' => $quiz->difficulty?->value,
            'difficulty_label' => $quiz->difficulty?->label(),
            'passing_score' => $quiz->passing_score,
            'time_limit_minutes' => $quiz->time_limit_minutes,
            'max_attempts' => $quiz->max_attempts,
            'shuffle_questions' => $quiz->shuffle_questions,
            'shuffle_answers' => $quiz->shuffle_answers,
            'show_correct_answers' => $quiz->show_correct_answers,
            'show_score_after_submit' => $quiz->show_score_after_submit,
            'active_from' => $quiz->active_from?->toIso8601String(),
            'active_until' => $quiz->active_until?->toIso8601String(),
            'status' => $quiz->status?->value,
            'status_label' => $quiz->status?->label(),
            'lesson_id' => $quiz->lesson_id,
            'course_id' => $quiz->course_id,
            'lesson' => $quiz->relationLoaded('lesson') && $quiz->lesson
                ? ['id' => $quiz->lesson->id, 'title' => $quiz->lesson->title, 'course_id' => $quiz->lesson->course_id]
                : null,
            'course' => $quiz->relationLoaded('course') && $quiz->course
                ? ['id' => $quiz->course->id, 'title' => $quiz->course->title]
                : null,
            'questions_count' => (int) ($quiz->questions_count ?? 0),
            'total_points' => (int) ($quiz->total_points ?? 0),
            'attempts_count' => (int) ($quiz->attempts_count ?? 0),
            'created_at' => $quiz->created_at?->toIso8601String(),
        ];
    }

    /** Full question including the answer key — ADMIN ONLY. */
    public static function adminQuestion(Question $question): array
    {
        return [
            'id' => $question->id,
            'type' => $question->type->value,
            'type_label' => $question->type->label(),
            'content' => $question->content,
            'explanation' => $question->explanation,
            'hint' => $question->hint,
            'difficulty' => $question->difficulty?->value,
            'difficulty_label' => $question->difficulty?->label(),
            'points' => (int) $question->points,
            'points_override' => $question->pivot?->points_override,
            'quizzes_count' => (int) ($question->quizzes_count ?? 0),
            'options' => $question->relationLoaded('options')
                ? $question->options->map(fn ($option) => [
                    'id' => $option->id,
                    'content' => $option->content,
                    'is_correct' => (bool) $option->is_correct,
                    'order_number' => (int) $option->order_number,
                    'match_target' => $option->match_target,
                ])->values()->all()
                : [],
            'media' => $question->relationLoaded('media')
                ? $question->media->map(fn ($media) => AttemptPresenter::media($media))->values()->all()
                : [],
            'created_at' => $question->created_at?->toIso8601String(),
        ];
    }

    public static function attempt(QuizAttempt $attempt): array
    {
        return [
            'id' => $attempt->id,
            'quiz_id' => $attempt->quiz_id,
            'status' => $attempt->status->value,
            'status_label' => $attempt->status->label(),
            'started_at' => $attempt->started_at?->toIso8601String(),
            'submitted_at' => $attempt->submitted_at?->toIso8601String(),
            'time_limit_expires_at' => $attempt->time_limit_expires_at?->toIso8601String(),
            'remaining_seconds' => $attempt->isInProgress() ? $attempt->remainingSeconds() : null,
            'result_id' => $attempt->relationLoaded('result') ? $attempt->result?->id : null,
        ];
    }

    /**
     * @param  bool  $forStaff  Admins always see the score; students only if the quiz allows it.
     */
    public static function result(QuizResult $result, bool $forStaff = false): array
    {
        $quiz = $result->relationLoaded('quiz') ? $result->quiz : null;
        $showScore = $forStaff || ($quiz?->show_score_after_submit ?? true);
        $showAnswers = $forStaff || ($quiz?->show_correct_answers ?? false);

        return [
            'id' => $result->id,
            'quiz_id' => $result->quiz_id,
            'quiz_title' => $quiz?->title,
            'passing_score' => $quiz?->passing_score,
            'attempt_id' => $result->attempt_id,
            'attempt_number' => $result->attempt_number,
            'score_visible' => $showScore,
            'answers_visible' => $showAnswers,
            'raw_score' => $showScore ? $result->raw_score : null,
            'max_score' => $showScore ? $result->max_score : null,
            'percentage' => $showScore ? (float) $result->percentage : null,
            'passed' => $showScore ? (bool) $result->passed : null,
            'needs_review' => (bool) $result->needs_review,
            'certificate_eligible' => $showScore ? (bool) $result->certificate_eligible : null,
            'duration_seconds' => $result->duration_seconds,
            'created_at' => $result->created_at?->toIso8601String(),
            'reviewed_at' => $result->reviewed_at?->toIso8601String(),
            'user' => $result->relationLoaded('user') && $result->user ? [
                'id' => $result->user->id,
                'full_name' => $result->user->full_name,
                'email' => $result->user->email,
            ] : null,
        ];
    }
}
