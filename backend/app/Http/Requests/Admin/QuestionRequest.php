<?php

namespace App\Http\Requests\Admin;

use App\Domain\Quiz\Enums\QuestionType;
use App\Models\QuestionMedia;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;
use Illuminate\Validation\Validator;

class QuestionRequest extends FormRequest
{
    public function authorize(): bool
    {
        return (bool) $this->user()?->is_admin;
    }

    protected function prepareForValidation(): void
    {
        // Multipart forms (media upload) send the options as a JSON string.
        if (is_string($this->input('options'))) {
            $decoded = json_decode($this->input('options'), true);
            $this->merge(['options' => is_array($decoded) ? $decoded : null]);
        }
    }

    public function rules(): array
    {
        return [
            'type' => ['required', Rule::enum(QuestionType::class)],
            'content' => ['required', 'string', 'max:5000'],
            'explanation' => ['nullable', 'string', 'max:5000'],
            'hint' => ['nullable', 'string', 'max:1000'],
            'difficulty' => ['nullable', 'in:easy,medium,hard'],
            'points' => ['required', 'integer', 'min:1', 'max:1000'],
            'options' => ['nullable', 'array', 'max:20'],
            'options.*.content' => ['required', 'string', 'max:1000'],
            'options.*.is_correct' => ['nullable', 'boolean'],
            'options.*.match_target' => ['nullable', 'string', 'max:1000'],
            'media' => ['nullable', 'array', 'max:5'],
            'media.*' => ['file', 'max:51200', 'mimes:jpeg,jpg,png,gif,webp,mp3,wav,ogg,m4a,mp4,webm,mov'],
        ];
    }

    public function messages(): array
    {
        return [
            'options.*.content.required' => 'لا يمكن ترك نص الخيار فارغاً.',
        ];
    }

    /** Structural rules that depend on the question type. */
    public function after(): array
    {
        return [function (Validator $validator): void {
            if ($validator->errors()->isNotEmpty()) {
                return;
            }

            $type = QuestionType::from($this->input('type'));
            $options = collect($this->input('options', []));
            $correct = $options->filter(fn ($o) => filter_var($o['is_correct'] ?? false, FILTER_VALIDATE_BOOLEAN))->count();
            $fail = fn (string $message) => $validator->errors()->add('options', $message);

            match (true) {
                $type === QuestionType::TrueFalse => $options->count() === 2 && $correct === 1
                    ?: $fail('سؤال الصح والخطأ يحتاج خيارين أحدهما فقط صحيح.'),
                $type->isSingleChoice() => $options->count() >= 2 && $correct === 1
                    ?: $fail('أضف خيارين على الأقل وحدّد إجابة صحيحة واحدة فقط.'),
                $type === QuestionType::MultipleSelect => $options->count() >= 2 && $correct >= 1
                    ?: $fail('أضف خيارين على الأقل وحدّد إجابة صحيحة واحدة أو أكثر.'),
                $type === QuestionType::Ordering => $options->count() >= 2
                    ?: $fail('سؤال الترتيب يحتاج عنصرين على الأقل (بالترتيب الصحيح).'),
                $type === QuestionType::Matching => $options->count() >= 2
                    && $options->every(fn ($o) => trim((string) ($o['match_target'] ?? '')) !== '')
                    ?: $fail('سؤال المطابقة يحتاج زوجين على الأقل، ولكل عنصر ما يقابله.'),
                $type === QuestionType::FillInBlank => $options->count() >= 1
                    ?: $fail('أضف الإجابة الصحيحة لكل فراغ.'),
                default => null,
            };

            if ($type->requiresMedia() && ! $this->hasFile('media') && ! $this->existingQuestionHasMedia()) {
                $validator->errors()->add('media', 'هذا النوع من الأسئلة يحتاج ملفاً مرفقاً (صورة أو مقطعاً).');
            }
        }];
    }

    /**
     * Option rows normalised for storage: the answer-key types are always
     * stored as "correct", and the order is the order they were sent in.
     *
     * @return list<array{content:string,is_correct:bool,order_number:int,match_target:?string}>
     */
    /** On update, media uploaded earlier still counts. */
    private function existingQuestionHasMedia(): bool
    {
        $id = $this->route('id');

        return $id !== null && QuestionMedia::where('question_id', (int) $id)->exists();
    }

    public function optionRows(): array
    {
        $type = QuestionType::from($this->input('type'));

        if ($type === QuestionType::LongText) {
            return [];
        }

        return collect($this->validated('options', []))
            ->values()
            ->map(fn (array $option, int $index) => [
                'content' => trim($option['content']),
                'is_correct' => $type->isChoice()
                    ? filter_var($option['is_correct'] ?? false, FILTER_VALIDATE_BOOLEAN)
                    : true,
                'order_number' => $index,
                'match_target' => $type === QuestionType::Matching ? trim((string) ($option['match_target'] ?? '')) : null,
            ])
            ->all();
    }
}
