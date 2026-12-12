<?php

namespace App\Http\Requests;

use App\Models\Medicine;
use App\Models\ParentProfile;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Support\Facades\Gate;

class UploadMedicinePhotoRequest extends FormRequest
{
    public function authorize(): bool
    {
        $medicine = $this->route('medicine');
        $profile = $medicine instanceof Medicine ? $medicine->parentProfile : null;

        return $profile instanceof ParentProfile && Gate::forUser($this->user())->allows('access', $profile);
    }

    protected function failedAuthorization(): never
    {
        abort(404);
    }

    public function rules(): array
    {
        return [
            'photo' => [
                'required',
                'file',
                'max:5120',
                'mimetypes:image/jpeg,image/png,image/webp,image/heic,image/heif',
            ],
        ];
    }
}
