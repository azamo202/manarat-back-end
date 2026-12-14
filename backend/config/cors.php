<?php

/*
| The API is authenticated with Bearer tokens (never cookies), so it is safe
| to accept any origin by default. Set ALLOWED_ORIGINS to a comma-separated
| list to lock it down, e.g. "https://manarat.example,https://admin.example".
*/

$origins = array_values(array_filter(array_map('trim', explode(',', (string) env('ALLOWED_ORIGINS', '*')))));

return [
    'paths' => ['api/*'],
    'allowed_methods' => ['*'],
    'allowed_origins' => $origins ?: ['*'],
    'allowed_origins_patterns' => [],
    'allowed_headers' => ['*'],
    'exposed_headers' => [],
    'max_age' => 86400,
    'supports_credentials' => false,
];
