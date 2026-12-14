<?php

namespace Tests\Feature\Admin;

use App\Models\Course;
use App\Models\Lesson;
use App\Models\LessonGroup;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class AdminContentTest extends TestCase
{
    use RefreshDatabase;

    public function test_admin_area_is_closed_to_students_and_guests(): void
    {
        foreach (['/api/admin/stats', '/api/admin/users', '/api/admin/courses', '/api/admin/quizzes', '/api/admin/questions', '/api/admin/results'] as $url) {
            $this->getJson($url)->assertStatus(401);
        }

        Sanctum::actingAs($this->student());

        foreach (['/api/admin/stats', '/api/admin/users', '/api/admin/courses', '/api/admin/quizzes', '/api/admin/questions', '/api/admin/results'] as $url) {
            $this->getJson($url)->assertStatus(403);
        }

        $this->postJson('/api/admin/courses', ['title' => 'x'])->assertStatus(403);
    }

    public function test_stats(): void
    {
        Sanctum::actingAs($this->admin());
        User::factory()->count(3)->create();

        $this->getJson('/api/admin/stats')
            ->assertOk()
            ->assertJsonPath('users_count', 3)
            ->assertJsonCount(14, 'signups')
            ->assertJsonStructure(['quizzes' => ['total_quizzes', 'pending_reviews', 'overall_pass_rate']]);
    }

    public function test_course_crud_with_file_uploads(): void
    {
        Storage::fake('public');
        Sanctum::actingAs($this->admin());

        $id = $this->post('/api/admin/courses', [
            'title' => 'كتاب التوحيد',
            'teacher' => 'الشيخ',
            'cover_image' => UploadedFile::fake()->image('cover.jpg'),
            'plan_file' => UploadedFile::fake()->create('plan.pdf', 100, 'application/pdf'),
        ], ['Accept' => 'application/json'])
            ->assertCreated()
            ->assertJsonPath('course.is_active', true)
            ->json('course.id');

        $course = Course::findOrFail($id);
        Storage::disk('public')->assertExists($course->cover_image);
        Storage::disk('public')->assertExists($course->plan_file);
        $oldCover = $course->cover_image;

        // Multipart update through POST: replace the cover, drop the plan, deactivate.
        $this->post("/api/admin/courses/{$id}", [
            'title' => 'كتاب التوحيد (محدّث)',
            'is_active' => '0',
            'cover_image' => UploadedFile::fake()->image('new.png'),
            'delete_plan_file' => '1',
        ], ['Accept' => 'application/json'])
            ->assertOk()
            ->assertJsonPath('course.title', 'كتاب التوحيد (محدّث)')
            ->assertJsonPath('course.is_active', false)
            ->assertJsonPath('course.plan_file_url', null);

        Storage::disk('public')->assertMissing($oldCover);
        $this->getJson('/api/courses')->assertJsonCount(0);

        $newCover = $course->fresh()->cover_image;
        $this->deleteJson("/api/admin/courses/{$id}")->assertOk();
        Storage::disk('public')->assertMissing($newCover);
        $this->assertDatabaseCount('courses', 0);
    }

    public function test_lessons_accept_youtube_urls_and_reject_garbage(): void
    {
        Sanctum::actingAs($this->admin());
        $course = Course::factory()->create();

        $this->postJson('/api/admin/lessons', [
            'course_id' => $course->id, 'title' => 'درس', 'duration_in_seconds' => 600,
            'youtube_video_id' => 'https://www.youtube.com/watch?v=aqz-KE-bpKQ&t=10s',
        ])->assertCreated()->assertJsonPath('lesson.youtube_video_id', 'aqz-KE-bpKQ')->assertJsonPath('lesson.order_number', 1);

        $this->postJson('/api/admin/lessons', [
            'course_id' => $course->id, 'title' => 'درس', 'duration_in_seconds' => 600,
            'youtube_video_id' => 'https://youtu.be/aqz-KE-bpKQ',
        ])->assertCreated()->assertJsonPath('lesson.order_number', 2);

        $this->postJson('/api/admin/lessons', [
            'course_id' => $course->id, 'title' => 'درس', 'duration_in_seconds' => 600,
            'youtube_video_id' => 'not a video',
        ])->assertStatus(422)->assertJsonValidationErrors(['youtube_video_id']);
    }

    public function test_lesson_cannot_join_a_group_of_another_course(): void
    {
        Sanctum::actingAs($this->admin());
        $course = Course::factory()->create();
        $other = LessonGroup::factory()->create();

        $this->postJson('/api/admin/lessons', [
            'course_id' => $course->id, 'title' => 'درس', 'duration_in_seconds' => 600,
            'youtube_video_id' => 'aqz-KE-bpKQ', 'lesson_group_id' => $other->id,
        ])->assertStatus(422)->assertJsonValidationErrors(['lesson_group_id']);
    }

    public function test_deleting_a_group_keeps_its_lessons(): void
    {
        Sanctum::actingAs($this->admin());
        $group = LessonGroup::factory()->create();
        $lesson = Lesson::factory()->create(['course_id' => $group->course_id, 'lesson_group_id' => $group->id]);

        $this->deleteJson("/api/admin/lesson-groups/{$group->id}")->assertOk();

        $this->assertNull($lesson->fresh()->lesson_group_id);
    }

    public function test_reorder_lessons(): void
    {
        Sanctum::actingAs($this->admin());
        $course = Course::factory()->create();
        $group = LessonGroup::factory()->create(['course_id' => $course->id]);
        [$a, $b] = Lesson::factory()->count(2)->create(['course_id' => $course->id]);

        $this->postJson("/api/admin/courses/{$course->id}/reorder", ['lessons' => [
            ['id' => $b->id, 'lesson_group_id' => $group->id],
            ['id' => $a->id, 'lesson_group_id' => null],
        ]])->assertOk();

        $this->assertSame([1, $group->id], [$b->fresh()->order_number, $b->fresh()->lesson_group_id]);
        $this->assertSame(2, $a->fresh()->order_number);
    }

    public function test_users_list_search_roles_and_safety_rails(): void
    {
        $admin = $this->admin();
        Sanctum::actingAs($admin);
        $target = User::factory()->create(['full_name' => 'عبدالله الطالب']);
        User::factory()->count(2)->create();

        $this->getJson('/api/admin/users?role=student')->assertOk()->assertJsonPath('meta.total', 3);
        $this->getJson('/api/admin/users?search='.urlencode('عبدالله'))->assertJsonPath('meta.total', 1)->assertJsonPath('data.0.id', $target->id);
        $this->getJson("/api/admin/users/{$target->id}")->assertOk()->assertJsonStructure(['user', 'courses', 'results']);

        $this->putJson("/api/admin/users/{$target->id}/role", ['is_admin' => true])->assertOk()->assertJsonPath('user.is_admin', true);
        $this->putJson("/api/admin/users/{$admin->id}/role", ['is_admin' => false])->assertStatus(422);
        $this->deleteJson("/api/admin/users/{$admin->id}")->assertStatus(422);
        $this->deleteJson("/api/admin/users/{$target->id}")->assertStatus(422); // still an admin

        $this->putJson("/api/admin/users/{$target->id}/role", ['is_admin' => false])->assertOk();
        $this->deleteJson("/api/admin/users/{$target->id}")->assertOk();
        $this->assertDatabaseMissing('users', ['id' => $target->id]);
    }
}
