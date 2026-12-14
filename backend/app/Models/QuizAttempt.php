<?php

namespace App\Models;

use App\Domain\Quiz\Enums\AttemptStatus;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;

class QuizAttempt extends Model
{
    use HasFactory;

    /** Seconds of tolerance after the deadline to absorb network latency on the final submit. */
    public const SUBMIT_GRACE_SECONDS = 30;

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'status' => AttemptStatus::class,
            'started_at' => 'datetime',
            'submitted_at' => 'datetime',
            'time_limit_expires_at' => 'datetime',
            'shuffled_question_order' => 'array',
            'shuffled_answer_orders' => 'array',
        ];
    }

    public function quiz(): BelongsTo
    {
        return $this->belongsTo(Quiz::class)->withTrashed();
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function answers(): HasMany
    {
        return $this->hasMany(QuizAnswer::class, 'attempt_id');
    }

    public function result(): HasOne
    {
        return $this->hasOne(QuizResult::class, 'attempt_id');
    }

    public function isInProgress(): bool
    {
        return $this->status === AttemptStatus::InProgress;
    }

    public function isTerminal(): bool
    {
        return $this->status->isTerminal();
    }

    public function isTimerExpired(): bool
    {
        return $this->time_limit_expires_at !== null
            && now()->greaterThan($this->time_limit_expires_at);
    }

    /** True once even the grace window for a late submit has passed. */
    public function isPastGrace(): bool
    {
        return $this->time_limit_expires_at !== null
            && now()->greaterThan($this->time_limit_expires_at->copy()->addSeconds(self::SUBMIT_GRACE_SECONDS));
    }

    /** Remaining seconds, or null when the quiz has no time limit. */
    public function remainingSeconds(): ?int
    {
        if ($this->time_limit_expires_at === null) {
            return null;
        }

        return max(0, (int) ceil(now()->diffInSeconds($this->time_limit_expires_at, false)));
    }
}
