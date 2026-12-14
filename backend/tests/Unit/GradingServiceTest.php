<?php

namespace Tests\Unit;

use App\Application\Quiz\Services\GradingService;
use App\Models\Question;
use App\Models\QuizAnswer;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class GradingServiceTest extends TestCase
{
    use RefreshDatabase;

    private function grade(Question $question, ?array $value, int $points = 10): array
    {
        $question->load('options');

        return app(GradingService::class)->gradeAnswer($question, new QuizAnswer(['answer_value' => $value]), $points);
    }

    public function test_multiple_choice(): void
    {
        $q = $this->question('multiple_choice', [['صحيح', true], ['خطأ', false]]);
        $ids = $this->optionIds($q);

        $this->assertSame([true, 10], $this->grade($q, ['selected_option_id' => $ids['صحيح']]));
        $this->assertSame([false, 0], $this->grade($q, ['selected_option_id' => $ids['خطأ']]));
        // Ids arriving as strings (JSON from some clients) are still understood.
        $this->assertSame([true, 10], $this->grade($q, ['selected_option_id' => (string) $ids['صحيح']]));
        $this->assertSame([false, 0], $this->grade($q, null));
        $this->assertSame([false, 0], $this->grade($q, ['selected_option_id' => 999999]));
    }

    public function test_multiple_select_requires_the_exact_set(): void
    {
        $q = $this->question('multiple_select', [['أ', true], ['ب', true], ['ج', false]]);
        $ids = $this->optionIds($q);

        $this->assertSame([true, 10], $this->grade($q, ['selected_option_ids' => [$ids['ب'], $ids['أ']]]));
        $this->assertSame([false, 0], $this->grade($q, ['selected_option_ids' => [$ids['أ']]]));
        $this->assertSame([false, 0], $this->grade($q, ['selected_option_ids' => [$ids['أ'], $ids['ب'], $ids['ج']]]));
        $this->assertSame([false, 0], $this->grade($q, ['selected_option_ids' => []]));
    }

    public function test_ordering(): void
    {
        $q = $this->question('ordering', [['أول'], ['ثان'], ['ثالث']]);
        $ids = array_values($this->optionIds($q));
        sort($ids);

        $this->assertSame([true, 10], $this->grade($q, ['order' => $ids]));
        $this->assertSame([false, 0], $this->grade($q, ['order' => array_reverse($ids)]));
    }

    public function test_matching_gives_partial_credit_over_all_pairs(): void
    {
        $q = $this->question('matching', [['أ', true, '1'], ['ب', true, '2'], ['ج', true, '3'], ['د', true, '4']], 8);
        $ids = $this->optionIds($q);

        $all = fn (array $map) => ['pairs' => collect($map)->map(fn ($v, $k) => ['left_id' => $ids[$k], 'right_value' => $v])->values()->all()];

        $this->assertSame([true, 8], $this->grade($q, $all(['أ' => '1', 'ب' => '2', 'ج' => '3', 'د' => '4']), 8));
        $this->assertSame([false, 4], $this->grade($q, $all(['أ' => '1', 'ب' => '2', 'ج' => '4', 'د' => '3']), 8));

        // Sending a single correct pair must NOT yield full marks.
        $this->assertSame([false, 2], $this->grade($q, $all(['أ' => '1']), 8));
        $this->assertSame([false, 0], $this->grade($q, ['pairs' => []], 8));
    }

    public function test_fill_in_blank_is_tolerant_and_proportional(): void
    {
        $q = $this->question('fill_in_blank', [['القرآن'], ['السنة|السنّة النبوية']]);

        $this->assertSame([true, 10], $this->grade($q, ['answers' => ['القرآنُ', ' السنه ']]));
        $this->assertSame([false, 5], $this->grade($q, ['answers' => ['القرآن', 'غير ذلك']]));
        $this->assertSame([false, 0], $this->grade($q, ['answers' => []]));
    }

    public function test_short_text_with_accepted_answers_is_auto_graded(): void
    {
        $q = $this->question('short_text', [['خمسة|5']]);

        $this->assertSame([true, 10], $this->grade($q, ['text' => '٥']));
        $this->assertSame([false, 0], $this->grade($q, ['text' => 'ستة']));
    }

    public function test_open_text_waits_for_a_reviewer_only_when_answered(): void
    {
        $essay = $this->question('long_text');
        $short = $this->question('short_text');

        $this->assertSame([null, 0], $this->grade($essay, ['text' => 'إجابة مفصلة']));
        $this->assertSame([null, 0], $this->grade($short, ['text' => 'إجابة']));
        $this->assertSame([false, 0], $this->grade($essay, ['text' => '   ']));
        $this->assertSame([false, 0], $this->grade($essay, null));
    }
}
