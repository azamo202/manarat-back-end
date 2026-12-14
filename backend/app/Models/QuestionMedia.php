<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Facades\Storage;

class QuestionMedia extends Model
{
    protected $guarded = [];

    protected static function booted(): void
    {
        static::deleting(function (QuestionMedia $media): void {
            Storage::disk('public')->delete($media->file_path);
        });
    }

    public function question(): BelongsTo
    {
        return $this->belongsTo(Question::class);
    }
}
