<?php

namespace App\Http\Controllers\Api\V1;

use App\Actions\Medicines\StoreMedicinePhotoAction;
use App\Http\Controllers\Controller;
use App\Http\Requests\UploadMedicinePhotoRequest;
use App\Http\Resources\MedicineResource;
use App\Models\Medicine;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\Storage;
use Symfony\Component\HttpFoundation\StreamedResponse;

class MedicinePhotoController extends Controller
{
    public function store(UploadMedicinePhotoRequest $request, Medicine $medicine, StoreMedicinePhotoAction $action): MedicineResource
    {
        return new MedicineResource($action->execute($medicine, $request->file('photo')));
    }

    public function show(Request $request, Medicine $medicine): StreamedResponse
    {
        $profile = $medicine->parentProfile;
        abort_unless($profile !== null && Gate::forUser($request->user())->allows('access', $profile), 404);

        $path = $medicine->photoPath();
        $disk = Storage::disk('local');
        abort_if($path === null || ! $disk->exists($path), 404);

        return $disk->response($path, null, [
            'Content-Type' => 'image/jpeg',
            'Cache-Control' => 'private, no-store',
        ]);
    }
}
