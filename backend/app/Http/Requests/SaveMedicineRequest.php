<?php

namespace App\Http\Requests;

use App\Models\Medicine;
use App\Models\ParentProfile;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Support\Facades\Gate;
use Illuminate\Validation\Rule;

class SaveMedicineRequest extends FormRequest
{
    public function authorize(): bool
    {
        $medicine = $this->route('medicine');
        $profile = $medicine instanceof Medicine ? $medicine->parentProfile : $this->route('parentProfile');

        return $profile instanceof ParentProfile && Gate::forUser($this->user())->allows('access', $profile);
    }

    protected function failedAuthorization(): never
    {
        abort(404);
    }

    public function rules(): array
    {
        return [
            'name' => ['required', 'string', 'max:100'],
            'dose' => ['required', 'string', 'max:100'],
            'food_relation' => ['required', 'string', Rule::in(Medicine::FOOD_RELATIONS)],
            'start_date' => ['required', 'date_format:Y-m-d'],
            'end_date' => ['nullable', 'date_format:Y-m-d', 'after_or_equal:start_date'],
            'dose_times' => ['required', 'array', 'min:1', 'max:12'],
            'dose_times.*' => ['required', 'date_format:H:i', 'distinct'],
        ];
    }
}
