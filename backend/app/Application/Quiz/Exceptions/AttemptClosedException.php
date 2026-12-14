<?php

namespace App\Application\Quiz\Exceptions;

use App\Models\QuizAttempt;
use RuntimeException;

/**
 * Thrown when a student tries to modify an attempt that is no longer open
 * (already submitted, or its timer ran out). Rendered as HTTP 409 so the
 * client can jump straight to the result screen.
 */
class AttemptClosedException extends RuntimeException
{
    public function __construct(public readonly QuizAttempt $attempt, string $message)
    {
        parent::__construct($message);
    }
}
