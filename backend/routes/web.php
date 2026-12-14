<?php

use Illuminate\Support\Facades\Route;

/*
| The Flutter web build is copied into `public/` (see scripts/build_web.sh),
| so the same server hosts both the API and the app. Every non-API path is
| answered with the app shell and routed client-side.
*/
Route::fallback(function () {
    abort_if(request()->is('api/*'), 404);

    $index = public_path('index.html');

    return file_exists($index)
        ? response()->file($index, ['Cache-Control' => 'no-cache'])
        : response()->json([
            'name' => config('app.name'),
            'status' => 'ok',
            'message' => 'Manarat API is running. Build the web app to serve it from here.',
        ]);
});
