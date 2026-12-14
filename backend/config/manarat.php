<?php

return [
    /*
    | Send quiz result e-mails in addition to in-app notifications.
    | Leave off unless a real mail server is configured.
    */
    'mail_notifications' => (bool) env('MANARAT_MAIL_NOTIFICATIONS', false),

    /*
    | Share of a lesson's duration that must be watched before it counts as completed.
    */
    'completion_threshold' => (float) env('MANARAT_COMPLETION_THRESHOLD', 0.9),
];
