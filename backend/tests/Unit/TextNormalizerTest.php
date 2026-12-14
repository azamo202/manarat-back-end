<?php

namespace Tests\Unit;

use App\Support\TextNormalizer;
use PHPUnit\Framework\TestCase;

class TextNormalizerTest extends TestCase
{
    public function test_ignores_diacritics_hamza_forms_and_ta_marbuta(): void
    {
        $this->assertSame(TextNormalizer::normalize('الإيمانُ'), TextNormalizer::normalize('الايمان'));
        $this->assertSame(TextNormalizer::normalize('الصلاة'), TextNormalizer::normalize('الصلاه'));
        $this->assertSame(TextNormalizer::normalize('هُدًى'), TextNormalizer::normalize('هدي'));
    }

    public function test_ignores_case_punctuation_and_extra_spaces(): void
    {
        $this->assertSame('hello world', TextNormalizer::normalize('  Hello,   WORLD! '));
    }

    public function test_arabic_digits_equal_latin_digits(): void
    {
        $this->assertTrue(TextNormalizer::matches('٥', '5'));
    }

    public function test_alternatives_are_separated_by_pipe(): void
    {
        $this->assertTrue(TextNormalizer::matches('خمس', 'خمسة|5|خمس'));
        $this->assertFalse(TextNormalizer::matches('ستة', 'خمسة|5|خمس'));
    }

    public function test_empty_answers_never_match(): void
    {
        $this->assertFalse(TextNormalizer::matches('', ''));
        $this->assertFalse(TextNormalizer::matches(null, 'x'));
        $this->assertFalse(TextNormalizer::matches(['array'], 'x'));
    }
}
