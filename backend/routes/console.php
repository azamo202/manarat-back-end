<?php

use App\Console\Commands\ExpireTimedOutAttempts;
use Illuminate\Support\Facades\Schedule;

// Optional: attempts are also closed lazily on access, so the platform works
// correctly even where no cron/scheduler is available.
Schedule::command(ExpireTimedOutAttempts::class)->everyFiveMinutes();
