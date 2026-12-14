<?php

namespace App\Domain\Quiz\Listeners;

use App\Domain\Quiz\Events\QuizFailed;
use App\Notifications\QuizResultNotification;

class NotifyStudentQuizFailed
{
    public function handle(QuizFailed $event): void
    {
        $event->result->user?->notify(new QuizResultNotification($event->result));
    }
}
