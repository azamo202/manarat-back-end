<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class QuizResult extends Model
{
    public $timestamps = false;

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'raw_score' => 'integer',
            'max_score' => 'integer',
            'final_score' => 'integer',
            'percentage' => 'float',
            'duration_seconds' => 'integer',
            'attempt_number' => 'integer',
            'passed' => 'boolean',
            'certificate_eligible' => 'boolean',
            'needs_review' => 'boolean',
            'reviewed_at' => 'datetime',
            'created_at' => 'datetime',
        ];
    }

    public function quiz(): BelongsTo
    {
        return $this->belongsTo(Quiz::class)->withTrashed();
    }

    public function attempt(): BelongsTo
    {
        return $this->belongsTo(QuizAttempt::class, 'attempt_id');
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function reviewer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'reviewed_by');
    }
}
