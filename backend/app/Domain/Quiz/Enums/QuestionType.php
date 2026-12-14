<?php

namespace App\Domain\Quiz\Enums;

enum QuestionType: string
{
    case MultipleChoice = 'multiple_choice';
    case MultipleSelect = 'multiple_select';
    case TrueFalse = 'true_false';
    case ShortText = 'short_text';
    case LongText = 'long_text';
    case Matching = 'matching';
    case Ordering = 'ordering';
    case FillInBlank = 'fill_in_blank';
    case ImageBased = 'image_based';
    case AudioBased = 'audio_based';
    case VideoBased = 'video_based';

    public function label(): string
    {
        return match ($this) {
            self::MultipleChoice => 'اختيار من متعدد',
            self::MultipleSelect => 'اختيار متعدد الإجابات',
            self::TrueFalse => 'صح أو خطأ',
            self::ShortText => 'إجابة قصيرة',
            self::LongText => 'إجابة مقالية',
            self::Matching => 'مطابقة',
            self::Ordering => 'ترتيب',
            self::FillInBlank => 'ملء الفراغات',
            self::ImageBased => 'سؤال على صورة',
            self::AudioBased => 'سؤال على مقطع صوتي',
            self::VideoBased => 'سؤال على مقطع مرئي',
        };
    }

    /** Exactly one option is selected by the student. */
    public function isSingleChoice(): bool
    {
        return in_array($this, [
            self::MultipleChoice,
            self::TrueFalse,
            self::ImageBased,
            self::AudioBased,
            self::VideoBased,
        ], true);
    }

    /** The student picks among visible options (one or several). */
    public function isChoice(): bool
    {
        return $this->isSingleChoice() || $this === self::MultipleSelect;
    }

    /** Types whose options must never be sent to the student as-is, because they are the answer. */
    public function optionsAreAnswerKey(): bool
    {
        return in_array($this, [self::FillInBlank, self::ShortText, self::LongText], true);
    }

    /** Types that need at least one option row to be usable. */
    public function hasOptions(): bool
    {
        return ! in_array($this, [self::ShortText, self::LongText], true);
    }

    /** Types the system can always grade without a reviewer. */
    public function isAutoGraded(): bool
    {
        return ! in_array($this, [self::ShortText, self::LongText], true);
    }

    public function requiresMedia(): bool
    {
        return in_array($this, [self::ImageBased, self::AudioBased, self::VideoBased], true);
    }
}
