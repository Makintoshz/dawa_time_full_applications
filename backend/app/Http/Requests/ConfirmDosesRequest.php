<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class ConfirmDosesRequest extends FormRequest
{
    public const MAX_ITEMS = 100;

    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'confirmations' => ['required', 'array', 'min:1', 'max:'.self::MAX_ITEMS],
            'confirmations.*' => ['required', 'array'],
            'confirmations.*.medicine_id' => ['required', 'string', 'max:64'],
            'confirmations.*.scheduled_at' => ['required', 'string', 'date_format:Y-m-d\TH:i:s\Z', 'regex:/:00Z$/'],
            'confirmations.*.taken_at' => ['required', 'date'],
        ];
    }
}
