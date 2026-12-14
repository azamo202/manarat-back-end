<?php

namespace App\Models;

use App\Domain\Quiz\Enums\DifficultyLevel;
use App\Domain\Quiz\Enums\QuestionType;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\SoftDeletes;

class Question extends Model
{
    use HasFactory, SoftDeletes;

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'type' => QuestionType::class,
            'difficulty' => DifficultyLevel::class,
            'points' => 'integer',
        ];
    }

    public function creator(): BelongsTo
    {
        return $this->belongsTo(User::class, 'created_by');
    }

    public function options(): HasMany
    {
        return $this->hasMany(QuestionOption::class)->orderBy('order_number')->orderBy('id');
    }

    public function media(): HasMany
    {
        return $this->hasMany(QuestionMedia::class);
    }

    public function quizzes(): BelongsToMany
    {
        return $this->belongsToMany(Quiz::class, 'quiz_questions')
            ->withPivot(['order_number', 'points_override']);
    }

    public function answers(): HasMany
    {
        return $this->hasMany(QuizAnswer::class);
    }

    /** @return list<int> */
    public function correctOptionIds(): array
    {
        return $this->options
            ->filter(fn (QuestionOption $option) => $option->is_correct)
            ->pluck('id')
            ->map(fn ($id) => (int) $id)
            ->values()
            ->all();
    }

    /** Points this question is worth, honouring a per-quiz override when loaded through a quiz. */
    public function pointsAvailable(): int
    {
        return (int) ($this->pivot?->points_override ?? $this->points);
    }

    /** Whether the answer must be marked by a human reviewer. */
    public function needsManualGrading(): bool
    {
        return match ($this->type) {
            QuestionType::LongText => true,
            QuestionType::ShortText => $this->options->isEmpty(),
            default => false,
        };
    }
}
