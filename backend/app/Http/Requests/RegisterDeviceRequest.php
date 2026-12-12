<?php

namespace App\Http\Requests;

use App\Models\Device;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class RegisterDeviceRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'role' => ['required', 'string', Rule::in([Device::ROLE_PARENT, Device::ROLE_FOLLOWER])],
            'platform' => ['required', 'string', Rule::in(['android', 'ios'])],
            'locale' => ['nullable', 'string', Rule::in(['ar', 'en'])],
            'timezone' => ['nullable', 'string', 'max:64', 'timezone:all'],
        ];
    }
}
