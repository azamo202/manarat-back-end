<?php

namespace Tests\Feature\Admin;

use App\Models\Question;
use App\Models\Quiz;
use App\Models\QuizResult;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class AdminQuizTest extends TestCase
{
    use RefreshDatabase;

    private array $quizPayload = ['title' => 'اختبار الباب الأول', 'passing_score' => 70, 'max_attempts' => 2];

    public function test_quiz_lifecycle_create_fill_publish_archive(): void
    {
        Sanctum::actingAs($this->admin());

        $id = $this->postJson('/api/admin/quizzes', $this->quizPayload)
            ->assertCreated()
            ->assertJsonPath('quiz.status', 'draft')
            ->json('quiz.id');

        // An empty quiz cannot go live.
        $this->postJson("/api/admin/quizzes/{$id}/status", ['status' => 'published'])->assertStatus(422);

        $a = $this->question('true_false', [['صح', true], ['خطأ', false]], 5);
        $b = $this->question('true_false', [['صح', true], ['خطأ', false]], 5);

        $this->putJson("/api/admin/quizzes/{$id}/questions", ['questions' => [
            ['question_id' => $b->id, 'points_override' => 20],
            ['question_id' => $a->id],
        ]])
            ->assertOk()
            ->assertJsonPath('quiz.questions_count', 2)
            ->assertJsonPath('quiz.total_points', 25)
            ->assertJsonPath('quiz.questions.0.id', $b->id)
            ->assertJsonPath('quiz.questions.0.options.0.is_correct', true);

        $this->postJson("/api/admin/quizzes/{$id}/status", ['status' => 'published'])->assertOk()->assertJsonPath('quiz.status', 'published');
        $this->putJson("/api/admin/quizzes/{$id}/questions", ['questions' => []])->assertStatus(422);
        $this->postJson("/api/admin/quizzes/{$id}/status", ['status' => 'archived'])->assertOk();
        $this->postJson("/api/admin/quizzes/{$id}/status", ['status' => 'draft'])->assertOk();

        $this->putJson("/api/admin/quizzes/{$id}", ['title' => 'عنوان جديد', 'time_limit_minutes' => 15] + $this->quizPayload)
            ->assertOk()->assertJsonPath('quiz.time_limit_minutes', 15);

        $copy = $this->postJson("/api/admin/quizzes/{$id}/duplicate")
            ->assertCreated()
            ->assertJsonPath('quiz.status', 'draft')
            ->assertJsonPath('quiz.questions_count', 2)
            ->json('quiz.id');
        $this->assertNotSame($id, $copy);

        $this->getJson('/api/admin/quizzes')->assertOk()->assertJsonPath('meta.total', 2);
        $this->deleteJson("/api/admin/quizzes/{$id}")->assertOk();
        $this->assertSoftDeleted('quizzes', ['id' => $id]);
    }

    public function test_quiz_validation(): void
    {
        Sanctum::actingAs($this->admin());

        $this->postJson('/api/admin/quizzes', ['passing_score' => 150])
            ->assertStatus(422)
            ->assertJsonValidationErrors(['title', 'passing_score', 'max_attempts']);

        $this->postJson('/api/admin/quizzes', $this->quizPayload + [
            'active_from' => '2030-01-02 00:00:00', 'active_until' => '2030-01-01 00:00:00',
        ])->assertStatus(422)->assertJsonValidationErrors(['active_until']);
    }

    public function test_question_bank_validates_structure_per_type(): void
    {
        Sanctum::actingAs($this->admin());
        $base = ['content' => 'نص السؤال', 'points' => 5];

        $invalid = [
            ['type' => 'multiple_choice', 'options' => [['content' => 'أ', 'is_correct' => true]]],
            ['type' => 'multiple_choice', 'options' => [['content' => 'أ', 'is_correct' => true], ['content' => 'ب', 'is_correct' => true]]],
            ['type' => 'multiple_choice', 'options' => [['content' => 'أ', 'is_correct' => false], ['content' => 'ب', 'is_correct' => false]]],
            ['type' => 'true_false', 'options' => [['content' => 'صح', 'is_correct' => true]]],
            ['type' => 'matching', 'options' => [['content' => 'أ', 'match_target' => '1'], ['content' => 'ب']]],
            ['type' => 'ordering', 'options' => [['content' => 'أ']]],
            ['type' => 'fill_in_blank', 'options' => []],
            ['type' => 'unknown'],
        ];

        foreach ($invalid as $payload) {
            $this->postJson('/api/admin/questions', $base + $payload)->assertStatus(422);
        }

        $this->postJson('/api/admin/questions', $base + ['type' => 'long_text'])->assertCreated();
        $this->postJson('/api/admin/questions', $base + ['type' => 'short_text', 'options' => [['content' => 'خمسة|5']]])
            ->assertCreated()->assertJsonPath('question.options.0.is_correct', true);

        $this->postJson('/api/admin/questions', $base + ['type' => 'matching', 'options' => [
            ['content' => 'أ', 'match_target' => '1'], ['content' => 'ب', 'match_target' => '2'],
        ]])->assertCreated()->assertJsonPath('question.options.1.match_target', '2');

        $this->getJson('/api/admin/questions?type=matching')->assertOk()->assertJsonPath('meta.total', 1);
        $this->assertSame(3, Question::count());
    }

    public function test_updating_a_question_keeps_option_ids_and_supports_media(): void
    {
        Storage::fake('public');
        Sanctum::actingAs($this->admin());
        $question = $this->question('multiple_choice', [['أ', true], ['ب', false], ['ج', false]]);
        $ids = $question->options()->pluck('id')->all();

        $response = $this->post("/api/admin/questions/{$question->id}", [
            'type' => 'multiple_choice',
            'content' => 'نص معدّل',
            'points' => 7,
            'options' => json_encode([['content' => 'أ', 'is_correct' => false], ['content' => 'ب معدّل', 'is_correct' => true]]),
            'media' => [UploadedFile::fake()->image('figure.png')],
        ], ['Accept' => 'application/json'])
            ->assertOk()
            ->assertJsonPath('question.points', 7)
            ->assertJsonCount(2, 'question.options')
            ->assertJsonPath('question.options.0.id', $ids[0])
            ->assertJsonPath('question.options.1.id', $ids[1])
            ->assertJsonPath('question.options.1.is_correct', true)
            ->assertJsonCount(1, 'question.media')
            ->assertJsonPath('question.media.0.type', 'image');

        $this->assertDatabaseMissing('question_options', ['id' => $ids[2]]);

        $mediaId = $response->json('question.media.0.id');
        $this->deleteJson("/api/admin/questions/{$question->id}/media/{$mediaId}")->assertOk();
        $this->assertDatabaseCount('question_media', 0);
    }

    public function test_deleting_a_question_detaches_it_from_quizzes(): void
    {
        Sanctum::actingAs($this->admin());
        $question = $this->question('true_false', [['صح', true], ['خطأ', false]]);
        $quiz = $this->quizWith([$question]);

        $this->deleteJson("/api/admin/questions/{$question->id}")->assertOk();

        $this->assertSoftDeleted('questions', ['id' => $question->id]);
        $this->assertSame(0, $quiz->questions()->count());
    }

    public function test_manual_review_of_essay_answers_updates_the_final_result(): void
    {
        $mc = $this->question('multiple_choice', [['أ', true], ['ب', false]], 10);
        $essay = $this->question('long_text', [], 10);
        $quiz = $this->quizWith([$mc, $essay], ['passing_score' => 80]);

        $student = $this->student();
        Sanctum::actingAs($student);
        $attemptId = $this->postJson("/api/quizzes/{$quiz->id}/attempts")->json('attempt.id');

        $this->postJson("/api/quizzes/{$quiz->id}/attempts/{$attemptId}/submit", ['answers' => [
            ['question_id' => $mc->id, 'answer_value' => ['selected_option_id' => $this->optionIds($mc)['أ']]],
            ['question_id' => $essay->id, 'answer_value' => ['text' => 'إجابة مقالية مفصلة']],
        ]])
            ->assertOk()
            ->assertJsonPath('result.needs_review', true)
            ->assertJsonPath('result.percentage', 50)
            ->assertJsonPath('result.passed', false);

        // No pass/fail notification until the review is finished.
        $this->assertSame(0, $student->notifications()->count());

        Sanctum::actingAs($this->admin());
        $resultId = QuizResult::firstOrFail()->id;

        $this->getJson('/api/admin/results?needs_review=1')->assertOk()->assertJsonPath('meta.total', 1);

        $sheet = $this->getJson("/api/admin/results/{$resultId}")->assertOk()->assertJsonPath('review.1.pending', true);
        $answerId = $sheet->json('review.1.answer_id');

        $this->postJson("/api/admin/results/{$resultId}/grade", ['grades' => [
            ['answer_id' => $answerId, 'points_earned' => 11],
        ]])->assertStatus(422);

        $this->postJson("/api/admin/results/{$resultId}/grade", ['grades' => [
            ['answer_id' => $answerId, 'points_earned' => 8, 'feedback' => 'إجابة جيدة'],
        ]])
            ->assertOk()
            ->assertJsonPath('result.needs_review', false)
            ->assertJsonPath('result.percentage', 90)
            ->assertJsonPath('result.passed', true)
            ->assertJsonPath('review.1.feedback', 'إجابة جيدة');

        $this->assertSame(1, $student->notifications()->count());
        $this->getJson('/api/admin/results?needs_review=1')->assertJsonPath('meta.total', 0);
    }

    public function test_analytics_are_computed_from_real_attempts(): void
    {
        $question = $this->question('true_false', [['صح', true], ['خطأ', false]]);
        $quiz = $this->quizWith([$question], ['passing_score' => 50]);
        $ids = $this->optionIds($question);

        foreach (['صح', 'خطأ', 'صح'] as $choice) {
            Sanctum::actingAs($this->student());
            $attempt = $this->postJson("/api/quizzes/{$quiz->id}/attempts")->json('attempt.id');
            $this->postJson("/api/quizzes/{$quiz->id}/attempts/{$attempt}/submit", ['answers' => [
                ['question_id' => $question->id, 'answer_value' => ['selected_option_id' => $ids[$choice]]],
            ]])->assertOk();
        }

        Sanctum::actingAs($this->admin());

        $this->getJson("/api/admin/quizzes/{$quiz->id}/analytics")
            ->assertOk()
            ->assertJsonPath('overview.completed_attempts', 3)
            ->assertJsonPath('overview.pass_count', 2)
            ->assertJsonPath('overview.unique_students', 3)
            ->assertJsonPath('questions.0.correct_count', 2)
            ->assertJsonPath('questions.0.wrong_count', 1)
            ->assertJsonCount(5, 'score_distribution')
            ->assertJsonCount(2, 'top_students');

        $this->getJson('/api/admin/stats')->assertJsonPath('quizzes.total_submissions', 3);
    }

    public function test_admin_can_preview_a_draft_quiz(): void
    {
        $quiz = $this->quizWith([$this->question('true_false', [['صح', true], ['خطأ', false]])], ['status' => 'draft']);
        Sanctum::actingAs($this->admin());

        $this->getJson("/api/quizzes/{$quiz->id}")->assertOk();
    }

    public function test_media_questions_require_an_attachment(): void
    {
        Storage::fake('public');
        Sanctum::actingAs($this->admin());
        $payload = [
            'type' => 'image_based',
            'content' => 'ما اسم هذا المسجد؟',
            'points' => 2,
            'options' => json_encode([['content' => 'المسجد النبوي', 'is_correct' => true], ['content' => 'مسجد قباء', 'is_correct' => false]]),
        ];

        $this->post('/api/admin/questions', $payload, ['Accept' => 'application/json'])
            ->assertStatus(422)
            ->assertJsonValidationErrors('media');

        $id = $this->post('/api/admin/questions', $payload + ['media' => [UploadedFile::fake()->image('mosque.png')]], ['Accept' => 'application/json'])
            ->assertCreated()
            ->json('question.id');

        // Editing later without re-uploading is fine: the stored image still counts.
        $this->post("/api/admin/questions/{$id}", ['content' => 'نص جديد'] + $payload, ['Accept' => 'application/json'])
            ->assertOk()
            ->assertJsonCount(1, 'question.media');
    }

    public function test_teacher_feedback_can_be_edited_and_cleared(): void
    {
        $essay = $this->question('long_text', [], 10);
        $quiz = $this->quizWith([$essay]);

        Sanctum::actingAs($this->student());
        $attemptId = $this->postJson("/api/quizzes/{$quiz->id}/attempts")->json('attempt.id');
        $this->postJson("/api/quizzes/{$quiz->id}/attempts/{$attemptId}/submit", ['answers' => [
            ['question_id' => $essay->id, 'answer_value' => ['text' => 'إجابة']],
        ]])->assertOk();

        Sanctum::actingAs($this->admin());
        $resultId = QuizResult::firstOrFail()->id;
        $answerId = $this->getJson("/api/admin/results/{$resultId}")->json('review.0.answer_id');
        $grade = fn (array $extra) => $this->postJson("/api/admin/results/{$resultId}/grade", [
            'grades' => [['answer_id' => $answerId, 'points_earned' => 8] + $extra],
        ])->assertOk();

        $grade(['feedback' => 'أحسنت'])->assertJsonPath('review.0.feedback', 'أحسنت');
        // Re-grading without mentioning feedback leaves the note alone…
        $grade([])->assertJsonPath('review.0.feedback', 'أحسنت');
        // …and an explicit null removes it.
        $grade(['feedback' => null])->assertJsonPath('review.0.feedback', null);
    }
}
