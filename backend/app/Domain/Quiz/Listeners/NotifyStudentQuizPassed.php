<?php

namespace App\Domain\Quiz\Listeners;

use App\Domain\Quiz\Events\QuizPassed;
use App\Notifications\QuizResultNotification;

class NotifyStudentQuizPassed
{
    public function handle(QuizPassed $event): void
    {
        $event->result->user?->notify(new QuizResultNotification($event->result));
    }
}
