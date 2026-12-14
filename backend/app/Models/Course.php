<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Facades\Storage;

class Course extends Model
{
    use HasFactory;

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'is_active' => 'boolean',
        ];
    }

    protected static function booted(): void
    {
        static::deleting(function (Course $course): void {
            foreach (array_filter([$course->cover_image, $course->plan_file]) as $path) {
                Storage::disk('public')->delete($path);
            }

            $course->lessonGroups()->get()->each->delete();
        });
    }

    public function lessons(): HasMany
    {
        return $this->hasMany(Lesson::class)->orderBy('order_number')->orderBy('id');
    }

    public function lessonGroups(): HasMany
    {
        return $this->hasMany(LessonGroup::class)->orderBy('order_number')->orderBy('id');
    }

    public function quizzes(): HasMany
    {
        return $this->hasMany(Quiz::class);
    }

    public function scopeActive($query)
    {
        return $query->where('is_active', true);
    }
}
