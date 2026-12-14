<?php

namespace App\Providers;

use App\Domain\Quiz\Events\QuizFailed;
use App\Domain\Quiz\Events\QuizPassed;
use App\Domain\Quiz\Listeners\NotifyStudentQuizFailed;
use App\Domain\Quiz\Listeners\NotifyStudentQuizPassed;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\URL;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        //
    }

    public function boot(): void
    {
        // Catch N+1 queries and silently-discarded attributes during development and tests.
        Model::preventLazyLoading(! $this->app->isProduction());
        Model::preventSilentlyDiscardingAttributes(! $this->app->isProduction());

        // Behind a TLS-terminating proxy (Render, Cloudflare…) always generate https links.
        if ($this->app->isProduction() && str_starts_with((string) config('app.url'), 'https://')) {
            URL::forceScheme('https');
        }

        Event::listen(QuizPassed::class, NotifyStudentQuizPassed::class);
        Event::listen(QuizFailed::class, NotifyStudentQuizFailed::class);
    }
}
