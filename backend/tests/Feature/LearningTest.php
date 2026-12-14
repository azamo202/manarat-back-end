<?php

namespace Tests\Feature;

use App\Models\Course;
use App\Models\Lesson;
use App\Models\LessonGroup;
use App\Models\LessonProgress;
use App\Models\Quiz;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class LearningTest extends TestCase
{
    use RefreshDatabase;

    public function test_catalogue_lists_only_active_courses_with_counts(): void
    {
        $course = Course::factory()->create();
        Lesson::factory()->count(2)->create(['course_id' => $course->id, 'duration_in_seconds' => 300]);
        Course::factory()->inactive()->create();

        $this->getJson('/api/courses')
            ->assertOk()
            ->assertJsonCount(1)
            ->assertJsonPath('0.lessons_count', 2)
            ->assertJsonPath('0.total_duration_seconds', 600);
    }

    public function test_course_page_groups_lessons_in_order_and_hides_draft_quizzes(): void
    {
        $course = Course::factory()->create();
        $group = LessonGroup::factory()->create(['course_id' => $course->id]);
        $second = Lesson::factory()->create(['course_id' => $course->id, 'lesson_group_id' => $group->id, 'order_number' => 2]);
        $first = Lesson::factory()->create(['course_id' => $course->id, 'lesson_group_id' => $group->id, 'order_number' => 1]);
        $loose = Lesson::factory()->create(['course_id' => $course->id]);

        Quiz::factory()->published()->create(['lesson_id' => $first->id, 'title' => 'منشور']);
        Quiz::factory()->create(['lesson_id' => $first->id, 'title' => 'مسودة']);

        $this->getJson("/api/courses/{$course->id}")
            ->assertOk()
            ->assertJsonPath('lesson_groups.0.lessons.0.id', $first->id)
            ->assertJsonPath('lesson_groups.0.lessons.1.id', $second->id)
            ->assertJsonCount(1, 'lesson_groups.0.lessons.0.quizzes')
            ->assertJsonPath('lesson_groups.0.lessons.0.quizzes.0.title', 'منشور')
            ->assertJsonCount(1, 'lessons')
            ->assertJsonPath('lessons.0.id', $loose->id);
    }

    public function test_inactive_or_missing_course_is_a_json_404(): void
    {
        $course = Course::factory()->inactive()->create();

        $this->getJson("/api/courses/{$course->id}")->assertNotFound()->assertJsonStructure(['message']);
        $this->getJson('/api/courses/999999')->assertNotFound();
    }

    public function test_progress_only_moves_forward_and_completes_at_the_threshold(): void
    {
        $user = $this->student();
        $lesson = Lesson::factory()->create(['duration_in_seconds' => 100]);
        Sanctum::actingAs($user);

        $this->postJson("/api/lessons/{$lesson->id}/progress", ['seconds' => 50])
            ->assertOk()->assertJsonPath('is_completed', false)->assertJsonPath('current_second', 50);

        // A lower value (e.g. a stale request arriving late) never rewinds progress.
        $this->postJson("/api/lessons/{$lesson->id}/progress", ['seconds' => 10])
            ->assertOk()->assertJsonPath('current_second', 50);

        $this->postJson("/api/lessons/{$lesson->id}/progress", ['seconds' => 95])
            ->assertOk()->assertJsonPath('is_completed', true);

        // Completion is sticky.
        $this->postJson("/api/lessons/{$lesson->id}/progress", ['seconds' => 1])
            ->assertOk()->assertJsonPath('is_completed', true);

        $this->assertSame(1, LessonProgress::count());
    }

    public function test_lesson_can_be_marked_completed_explicitly(): void
    {
        $lesson = Lesson::factory()->create(['duration_in_seconds' => 1000]);
        Sanctum::actingAs($this->student());

        $this->postJson("/api/lessons/{$lesson->id}/progress", ['seconds' => 0, 'completed' => true])
            ->assertOk()->assertJsonPath('is_completed', true);
    }

    public function test_notes_are_private_per_student(): void
    {
        $lesson = Lesson::factory()->create();

        Sanctum::actingAs($this->student());
        $this->postJson("/api/lessons/{$lesson->id}/notes", ['notes' => 'ملاحظتي الخاصة'])->assertOk();
        $this->getJson("/api/lessons/{$lesson->id}/progress")->assertJsonPath('personal_notes', 'ملاحظتي الخاصة');

        Sanctum::actingAs($this->student());
        $this->getJson("/api/lessons/{$lesson->id}/progress")->assertJsonPath('personal_notes', null);
    }

    public function test_learning_state_and_my_courses(): void
    {
        $user = $this->student();
        $course = Course::factory()->create();
        $a = Lesson::factory()->create(['course_id' => $course->id]);
        Lesson::factory()->create(['course_id' => $course->id]);
        $this->completeLesson($user, $a);
        Sanctum::actingAs($user);

        $this->getJson('/api/my/learning-state')
            ->assertOk()
            ->assertJsonPath('completed_lesson_ids', [$a->id])
            ->assertJsonPath('passed_quiz_ids', []);

        $this->getJson('/api/my-courses')
            ->assertOk()
            ->assertJsonCount(1)
            ->assertJsonPath('0.lessons_count', 2)
            ->assertJsonPath('0.completed_lessons_count', 1)
            ->assertJsonPath('0.last_lesson.id', $a->id);
    }

    public function test_lesson_endpoint_requires_authentication(): void
    {
        $lesson = Lesson::factory()->create();

        $this->getJson("/api/lessons/{$lesson->id}")->assertStatus(401);

        Sanctum::actingAs($this->student());
        $this->getJson("/api/lessons/{$lesson->id}")->assertOk()->assertJsonPath('course.id', $lesson->course_id);
    }
}
