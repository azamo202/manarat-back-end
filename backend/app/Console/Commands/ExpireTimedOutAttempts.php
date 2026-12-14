<?php

namespace App\Console\Commands;

use App\Application\Quiz\Services\QuizAttemptService;
use Illuminate\Console\Command;

class ExpireTimedOutAttempts extends Command
{
    protected $signature = 'quiz:expire-attempts';

    protected $description = 'Close and grade quiz attempts whose timer has run out.';

    public function handle(QuizAttemptService $attempts): int
    {
        $count = $attempts->finalizeAllExpired();

        $this->info("Closed {$count} expired attempt(s).");

        return self::SUCCESS;
    }
}
