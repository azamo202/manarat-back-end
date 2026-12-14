<?php

namespace Tests\Feature;

use App\Models\Lesson;
use App\Models\Quiz;
use App\Models\QuizAttempt;
use App\Models\QuizResult;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class QuizAttemptTest extends TestCase
{
    use RefreshDatabase;

    private function start(Quiz $quiz)
    {
        return $this->postJson("/api/quizzes/{$quiz->id}/attempts");
    }

    public function test_full_flow_start_autosave_submit_and_result(): void
    {
        $mc = $this->question('multiple_choice', [['صحيح', true], ['خطأ', false]]);
        $tf = $this->question('true_false', [['صح', true], ['خطأ', false]]);
        $quiz = $this->quizWith([$mc, $tf], ['passing_score' => 50]);
        $user = $this->student();
        Sanctum::actingAs($user);

        $attemptId = $this->start($quiz)
            ->assertCreated()
            ->assertJsonPath('attempt.status', 'in_progress')
            ->assertJsonPath('resumed', false)
            ->assertJsonCount(2, 'questions')
            ->json('attempt.id');

        $this->putJson("/api/quizzes/{$quiz->id}/attempts/{$attemptId}/answers", ['answers' => [
            ['question_id' => $mc->id, 'answer_value' => ['selected_option_id' => $this->optionIds($mc)['صحيح']], 'time_spent_seconds' => 12],
        ]])->assertOk();

        $response = $this->postJson("/api/quizzes/{$quiz->id}/attempts/{$attemptId}/submit", ['answers' => [
            ['question_id' => $tf->id, 'answer_value' => ['selected_option_id' => $this->optionIds($tf)['خطأ']]],
        ]])
            ->assertOk()
            ->assertJsonPath('attempt.status', 'submitted')
            ->assertJsonPath('result.raw_score', 10)
            ->assertJsonPath('result.max_score', 20)
            ->assertJsonPath('result.percentage', 50)
            ->assertJsonPath('result.passed', true);

        $resultId = $response->json('result_id');
        $this->assertNotNull($resultId);

        $this->getJson("/api/quizzes/{$quiz->id}/results/{$resultId}")
            ->assertOk()
            ->assertJsonCount(2, 'review')
            ->assertJsonPath('review.0.is_correct', true)
            ->assertJsonPath('review.1.is_correct', false)
            ->assertJsonPath('review.1.correct.selected_option_id', $this->optionIds($tf)['صح']);

        $this->getJson('/api/my/learning-state')->assertJsonPath('passed_quiz_ids', [$quiz->id]);
        $this->assertSame(1, $user->notifications()->count());
    }

    public function test_questions_never_leak_the_answer_key_during_an_attempt(): void
    {
        $quiz = $this->quizWith([
            $this->question('multiple_choice', [['أ', true], ['ب', false]]),
            $this->question('matching', [['يمين', true, 'هدف-سري-1'], ['يسار', true, 'هدف-سري-2']]),
            $this->question('fill_in_blank', [['كلمة-سرية']]),
            $this->question('short_text', [['جواب-سري']]),
            $ordering = $this->question('ordering', [['1'], ['2'], ['3'], ['4']]),
        ]);
        Sanctum::actingAs($this->student());

        $response = $this->start($quiz)->assertCreated();
        $body = $response->getContent();

        $this->assertStringNotContainsString('is_correct', $body);
        $this->assertStringNotContainsString('match_target"', $body);
        $this->assertStringNotContainsString('كلمة-سرية', json_encode($response->json(), JSON_UNESCAPED_UNICODE));
        $this->assertStringNotContainsString('جواب-سري', json_encode($response->json(), JSON_UNESCAPED_UNICODE));
        $this->assertStringNotContainsString('explanation', $body);

        $questions = collect($response->json('questions'))->keyBy('type');

        // Matching: both targets are offered, but not as ordered pairs.
        $this->assertEqualsCanonicalizing(['هدف-سري-1', 'هدف-سري-2'], $questions['matching']['match_targets']);
        $this->assertSame(1, $questions['fill_in_blank']['blanks_count']);
        $this->assertSame([], $questions['short_text']['options']);

        // Ordering items are scrambled, never delivered already solved.
        $correct = $ordering->options()->pluck('id')->all();
        $this->assertNotSame($correct, array_column($questions['ordering']['options'], 'id'));
        $this->assertEqualsCanonicalizing($correct, array_column($questions['ordering']['options'], 'id'));
    }

    public function test_starting_again_resumes_the_same_attempt_with_saved_answers(): void
    {
        $mc = $this->question('multiple_choice', [['أ', true], ['ب', false]]);
        $quiz = $this->quizWith([$mc]);
        Sanctum::actingAs($this->student());

        $first = $this->start($quiz)->assertCreated()->json('attempt.id');
        $this->putJson("/api/quizzes/{$quiz->id}/attempts/{$first}/answers", ['answers' => [
            ['question_id' => $mc->id, 'answer_value' => ['selected_option_id' => $this->optionIds($mc)['ب']]],
        ]])->assertOk();

        $this->start($quiz)
            ->assertOk()
            ->assertJsonPath('resumed', true)
            ->assertJsonPath('attempt.id', $first)
            ->assertJsonPath('saved_answers.0.question_id', $mc->id);

        $this->assertSame(1, QuizAttempt::count());
    }

    public function test_attempt_limit_is_enforced(): void
    {
        $quiz = $this->quizWith([$this->question('true_false', [['صح', true], ['خطأ', false]])], ['max_attempts' => 1]);
        Sanctum::actingAs($this->student());

        $id = $this->start($quiz)->json('attempt.id');
        $this->postJson("/api/quizzes/{$quiz->id}/attempts/{$id}/submit")->assertOk();

        $this->start($quiz)->assertStatus(422)->assertJsonValidationErrors(['quiz']);
        $this->getJson("/api/quizzes/{$quiz->id}")
            ->assertOk()
            ->assertJsonPath('my.attempts_left', 0)
            ->assertJsonPath('my.can_start', false);
    }

    public function test_lesson_quiz_requires_the_lesson_to_be_completed(): void
    {
        $lesson = Lesson::factory()->create();
        $quiz = $this->quizWith([$this->question('true_false', [['صح', true], ['خطأ', false]])], ['lesson_id' => $lesson->id]);
        $user = $this->student();
        Sanctum::actingAs($user);

        $this->start($quiz)->assertStatus(422);

        $this->completeLesson($user, $lesson);
        $this->start($quiz)->assertCreated();
    }

    public function test_draft_or_expired_quizzes_cannot_be_started_by_students(): void
    {
        $question = $this->question('true_false', [['صح', true], ['خطأ', false]]);
        $draft = $this->quizWith([$question], ['status' => 'draft']);
        $ended = $this->quizWith([$question], ['active_until' => now()->subDay()]);
        Sanctum::actingAs($this->student());

        $this->start($draft)->assertNotFound();
        $this->start($ended)->assertNotFound();
        $this->getJson("/api/quizzes/{$draft->id}")->assertNotFound();
        $this->getJson('/api/quizzes')->assertOk()->assertJsonCount(0);
    }

    public function test_submit_just_after_the_deadline_is_accepted_within_the_grace_window(): void
    {
        $mc = $this->question('multiple_choice', [['أ', true], ['ب', false]]);
        $quiz = $this->quizWith([$mc], ['time_limit_minutes' => 10]);
        Sanctum::actingAs($this->student());

        $id = $this->start($quiz)->assertJsonPath('attempt.remaining_seconds', 600)->json('attempt.id');

        // The client's timer hit zero and it auto-submits a few seconds "late".
        $this->travel(10 * 60 + 5)->seconds();

        $this->postJson("/api/quizzes/{$quiz->id}/attempts/{$id}/submit", ['answers' => [
            ['question_id' => $mc->id, 'answer_value' => ['selected_option_id' => $this->optionIds($mc)['أ']]],
        ]])
            ->assertOk()
            ->assertJsonPath('attempt.status', 'submitted')
            ->assertJsonPath('result.percentage', 100)
            // Time is never credited beyond the limit.
            ->assertJsonPath('result.duration_seconds', 600);
    }

    public function test_an_abandoned_timed_attempt_is_closed_and_graded_from_saved_answers(): void
    {
        $mc = $this->question('multiple_choice', [['أ', true], ['ب', false]]);
        $quiz = $this->quizWith([$mc], ['time_limit_minutes' => 5, 'max_attempts' => 1]);
        Sanctum::actingAs($this->student());

        $id = $this->start($quiz)->json('attempt.id');
        $this->putJson("/api/quizzes/{$quiz->id}/attempts/{$id}/answers", ['answers' => [
            ['question_id' => $mc->id, 'answer_value' => ['selected_option_id' => $this->optionIds($mc)['أ']]],
        ]])->assertOk();

        $this->travel(1)->hours();

        // Late autosave: refused, and the client is told where the result is.
        $this->putJson("/api/quizzes/{$quiz->id}/attempts/{$id}/answers", ['answers' => [
            ['question_id' => $mc->id, 'answer_value' => ['selected_option_id' => $this->optionIds($mc)['ب']]],
        ]])
            ->assertStatus(409)
            ->assertJsonPath('code', 'attempt_closed')
            ->assertJsonPath('attempt.status', 'timed_out');

        $result = QuizResult::firstOrFail();
        $this->assertEquals(100, $result->percentage);   // the answer saved in time counts
        $this->assertSame(300, $result->duration_seconds);

        // It consumed the single allowed attempt.
        $this->start($quiz)->assertStatus(422);
    }

    public function test_expired_attempts_are_closed_lazily_when_listing_quizzes(): void
    {
        $quiz = $this->quizWith([$this->question('true_false', [['صح', true], ['خطأ', false]])], ['time_limit_minutes' => 5]);
        Sanctum::actingAs($this->student());
        $this->start($quiz);

        $this->travel(1)->hours();

        $this->getJson('/api/quizzes')
            ->assertOk()
            ->assertJsonPath('0.my.active_attempt_id', null)
            ->assertJsonPath('0.my.attempts_used', 1);

        $this->assertSame(1, QuizResult::count());
    }

    public function test_submit_is_idempotent(): void
    {
        $quiz = $this->quizWith([$this->question('true_false', [['صح', true], ['خطأ', false]])]);
        Sanctum::actingAs($this->student());
        $id = $this->start($quiz)->json('attempt.id');

        $first = $this->postJson("/api/quizzes/{$quiz->id}/attempts/{$id}/submit")->assertOk()->json('result_id');
        $second = $this->postJson("/api/quizzes/{$quiz->id}/attempts/{$id}/submit")->assertOk()->json('result_id');

        $this->assertSame($first, $second);
        $this->assertSame(1, QuizResult::count());
    }

    public function test_answers_for_questions_outside_the_quiz_are_ignored(): void
    {
        $inside = $this->question('true_false', [['صح', true], ['خطأ', false]]);
        $outside = $this->question('true_false', [['صح', true], ['خطأ', false]]);
        $quiz = $this->quizWith([$inside]);
        Sanctum::actingAs($this->student());
        $id = $this->start($quiz)->json('attempt.id');

        $this->putJson("/api/quizzes/{$quiz->id}/attempts/{$id}/answers", ['answers' => [
            ['question_id' => $outside->id, 'answer_value' => ['selected_option_id' => 1]],
        ]])->assertOk();

        $this->assertDatabaseMissing('quiz_answers', ['question_id' => $outside->id]);
    }

    public function test_students_cannot_touch_each_others_attempts_or_results(): void
    {
        $quiz = $this->quizWith([$this->question('true_false', [['صح', true], ['خطأ', false]])]);

        Sanctum::actingAs($this->student());
        $id = $this->start($quiz)->json('attempt.id');
        $resultId = $this->postJson("/api/quizzes/{$quiz->id}/attempts/{$id}/submit")->json('result_id');

        Sanctum::actingAs($this->student());
        $this->getJson("/api/quizzes/{$quiz->id}/attempts/{$id}")->assertNotFound();
        $this->postJson("/api/quizzes/{$quiz->id}/attempts/{$id}/submit")->assertNotFound();
        $this->getJson("/api/quizzes/{$quiz->id}/results/{$resultId}")->assertNotFound();
    }

    public function test_unanswered_questions_score_zero_and_appear_in_the_review(): void
    {
        $quiz = $this->quizWith([
            $this->question('true_false', [['صح', true], ['خطأ', false]]),
            $this->question('fill_in_blank', [['كلمة']]),
        ]);
        Sanctum::actingAs($this->student());
        $id = $this->start($quiz)->json('attempt.id');

        $resultId = $this->postJson("/api/quizzes/{$quiz->id}/attempts/{$id}/submit")
            ->assertOk()
            ->assertJsonPath('result.percentage', 0)
            ->assertJsonPath('result.passed', false)
            ->json('result_id');

        $this->getJson("/api/quizzes/{$quiz->id}/results/{$resultId}")
            ->assertJsonCount(2, 'review')
            ->assertJsonPath('review.0.answered', false)
            ->assertJsonPath('review.1.correct.answers', ['كلمة']);
    }

    public function test_visibility_settings_hide_score_and_answers(): void
    {
        $quiz = $this->quizWith(
            [$this->question('true_false', [['صح', true], ['خطأ', false]])],
            ['show_score_after_submit' => false, 'show_correct_answers' => false],
        );
        Sanctum::actingAs($this->student());
        $id = $this->start($quiz)->json('attempt.id');

        $resultId = $this->postJson("/api/quizzes/{$quiz->id}/attempts/{$id}/submit")
            ->assertOk()
            ->assertJsonPath('result.score_visible', false)
            ->assertJsonPath('result.percentage', null)
            ->assertJsonPath('result.passed', null)
            ->json('result_id');

        $this->getJson("/api/quizzes/{$quiz->id}/results/{$resultId}")
            ->assertOk()
            ->assertJsonPath('review', []);
    }

    public function test_shuffled_question_order_is_stable_for_the_attempt(): void
    {
        $questions = collect(range(1, 8))->map(fn () => $this->question('true_false', [['صح', true], ['خطأ', false]]))->all();
        $quiz = $this->quizWith($questions, ['shuffle_questions' => true, 'shuffle_answers' => true]);
        Sanctum::actingAs($this->student());

        $first = $this->start($quiz)->assertCreated();
        $id = $first->json('attempt.id');
        $again = $this->getJson("/api/quizzes/{$quiz->id}/attempts/{$id}")->assertOk();

        $this->assertSame(array_column($first->json('questions'), 'id'), array_column($again->json('questions'), 'id'));
        $this->assertEqualsCanonicalizing(array_column($questions, 'id'), array_column($first->json('questions'), 'id'));
    }

    public function test_command_closes_expired_attempts(): void
    {
        $quiz = $this->quizWith([$this->question('true_false', [['صح', true], ['خطأ', false]])], ['time_limit_minutes' => 1]);
        Sanctum::actingAs($this->student());
        $this->start($quiz);

        $this->travel(10)->minutes();
        $this->artisan('quiz:expire-attempts')->assertSuccessful();

        $this->assertDatabaseHas('quiz_attempts', ['status' => 'timed_out']);
        $this->assertSame(1, QuizResult::count());
    }
}
