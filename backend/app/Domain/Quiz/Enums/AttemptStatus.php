<?php

namespace App\Domain\Quiz\Enums;

enum AttemptStatus: string
{
    case InProgress = 'in_progress';
    case Submitted = 'submitted';
    case TimedOut = 'timed_out';
    case Abandoned = 'abandoned';

    public function isTerminal(): bool
    {
        return $this !== self::InProgress;
    }

    /** Statuses that consume one of the student's allowed attempts. */
    public static function counted(): array
    {
        return [self::Submitted, self::TimedOut];
    }

    public function label(): string
    {
        return match ($this) {
            self::InProgress => 'جارية',
            self::Submitted => 'مُسلَّمة',
            self::TimedOut => 'انتهى الوقت',
            self::Abandoned => 'ملغاة',
        };
    }
}
