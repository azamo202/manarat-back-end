<?php

namespace App\Http\Requests\Admin;

use Illuminate\Foundation\Http\FormRequest;

class QuizRequest extends FormRequest
{
    public function authorize(): bool
    {
        return (bool) $this->user()?->is_admin;
    }

    public function rules(): array
    {
        return [
            'title' => ['required', 'string', 'max:255'],
            'description' => ['nullable', 'string', 'max:5000'],
            'lesson_id' => ['nullable', 'integer', 'exists:lessons,id'],
            'course_id' => ['nullable', 'integer', 'exists:courses,id'],
            'category' => ['nullable', 'string', 'max:100'],
            'difficulty' => ['nullable', 'in:easy,medium,hard'],
            'passing_score' => ['required', 'integer', 'min:1', 'max:100'],
            'time_limit_minutes' => ['nullable', 'integer', 'min:1', 'max:600'],
            'max_attempts' => ['required', 'integer', 'min:0', 'max:255'],
            'shuffle_questions' => ['nullable', 'boolean'],
            'shuffle_answers' => ['nullable', 'boolean'],
            'show_correct_answers' => ['nullable', 'boolean'],
            'show_score_after_submit' => ['nullable', 'boolean'],
            'active_from' => ['nullable', 'date'],
            'active_until' => ['nullable', 'date', 'after:active_from'],
        ];
    }

    /** Normalised attributes ready for the model. */
    public function quizAttributes(): array
    {
        $data = $this->validated();

        return [
            'title' => $data['title'],
            'description' => $data['description'] ?? null,
            'lesson_id' => $data['lesson_id'] ?? null,
            'course_id' => $data['course_id'] ?? null,
            'category' => $data['category'] ?? null,
            'difficulty' => $data['difficulty'] ?? 'medium',
            'passing_score' => (int) $data['passing_score'],
            'time_limit_minutes' => $data['time_limit_minutes'] ?? null,
            'max_attempts' => (int) $data['max_attempts'],
            'shuffle_questions' => (bool) ($data['shuffle_questions'] ?? false),
            'shuffle_answers' => (bool) ($data['shuffle_answers'] ?? false),
            'show_correct_answers' => (bool) ($data['show_correct_answers'] ?? true),
            'show_score_after_submit' => (bool) ($data['show_score_after_submit'] ?? true),
            'active_from' => $data['active_from'] ?? null,
            'active_until' => $data['active_until'] ?? null,
        ];
    }
}
