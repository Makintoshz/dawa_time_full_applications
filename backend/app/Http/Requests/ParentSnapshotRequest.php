<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class ParentSnapshotRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'timezone' => ['nullable', 'string', 'max:64', 'timezone:all'],
        ];
    }
}
