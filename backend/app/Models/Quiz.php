<?php

namespace App\Models;

use App\Domain\Quiz\Enums\DifficultyLevel;
use App\Domain\Quiz\Enums\QuizStatus;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\SoftDeletes;

class Quiz extends Model
{
    use HasFactory, SoftDeletes;

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'status' => QuizStatus::class,
            'difficulty' => DifficultyLevel::class,
            'passing_score' => 'integer',
            'time_limit_minutes' => 'integer',
            'max_attempts' => 'integer',
            'shuffle_questions' => 'boolean',
            'shuffle_answers' => 'boolean',
            'show_correct_answers' => 'boolean',
            'show_score_after_submit' => 'boolean',
            'active_from' => 'datetime',
            'active_until' => 'datetime',
        ];
    }

    public function lesson(): BelongsTo
    {
        return $this->belongsTo(Lesson::class);
    }

    public function course(): BelongsTo
    {
        return $this->belongsTo(Course::class);
    }

    public function creator(): BelongsTo
    {
        return $this->belongsTo(User::class, 'created_by');
    }

    public function questions(): BelongsToMany
    {
        return $this->belongsToMany(Question::class, 'quiz_questions')
            ->withPivot(['order_number', 'points_override'])
            ->withTimestamps()
            ->orderByPivot('order_number');
    }

    public function attempts(): HasMany
    {
        return $this->hasMany(QuizAttempt::class);
    }

    public function results(): HasMany
    {
        return $this->hasMany(QuizResult::class);
    }

    public function scopePublished($query)
    {
        return $query->where('status', QuizStatus::Published->value);
    }

    /** Published and inside its availability window. */
    public function scopeAvailable($query)
    {
        return $query->published()
            ->where(fn ($q) => $q->whereNull('active_from')->orWhere('active_from', '<=', now()))
            ->where(fn ($q) => $q->whereNull('active_until')->orWhere('active_until', '>=', now()));
    }

    public function isAvailable(): bool
    {
        if ($this->status !== QuizStatus::Published) {
            return false;
        }

        if ($this->active_from && now()->lt($this->active_from)) {
            return false;
        }

        return ! ($this->active_until && now()->gt($this->active_until));
    }
}
