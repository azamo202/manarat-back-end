<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rules\Password;

class RegisterUserRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    protected function prepareForValidation(): void
    {
        $this->merge([
            'email' => mb_strtolower(trim((string) $this->input('email'))),
            'phone_number' => preg_replace('/\s+/', '', (string) $this->input('phone_number')),
        ]);
    }

    public function rules(): array
    {
        return [
            'full_name' => ['required', 'string', 'min:3', 'max:255'],
            'phone_number' => ['required', 'string', 'min:9', 'max:20', 'unique:users,phone_number'],
            'city' => ['required', 'string', 'max:100'],
            'email' => ['required', 'string', 'email', 'max:255', 'unique:users,email'],
            'password' => ['required', 'string', 'confirmed', Password::min(8)],
        ];
    }

    /** Only the fields a visitor is allowed to set on their own account. */
    public function validated($key = null, $default = null): array
    {
        return collect(parent::validated())
            ->only(['full_name', 'phone_number', 'city', 'email', 'password'])
            ->all();
    }
}
