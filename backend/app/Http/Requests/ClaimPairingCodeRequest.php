<?php

namespace App\Http\Requests;

use App\Actions\Pairing\ClaimPairingCodeAction;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class ClaimPairingCodeRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'code' => ['required', 'string', 'max:64'],
            'intent' => ['required', 'string', Rule::in([
                ClaimPairingCodeAction::INTENT_JOIN,
                ClaimPairingCodeAction::INTENT_NEW_PARENT,
                ClaimPairingCodeAction::INTENT_REPLACE_DEVICE,
            ])],
            'display_name' => [
                'nullable',
                Rule::requiredIf(fn () => $this->input('intent') === ClaimPairingCodeAction::INTENT_NEW_PARENT),
                'string',
                'max:50',
            ],
            'parent_profile_id' => [
                'nullable',
                'required_if:intent,'.ClaimPairingCodeAction::INTENT_REPLACE_DEVICE,
                'string',
                'max:26',
            ],
        ];
    }
}
