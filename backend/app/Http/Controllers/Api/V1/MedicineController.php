<?php

namespace App\Http\Controllers\Api\V1;

use App\Actions\Medicines\CreateMedicineAction;
use App\Actions\Medicines\DeleteMedicineAction;
use App\Actions\Medicines\SetMedicinePausedAction;
use App\Actions\Medicines\UpdateMedicineAction;
use App\Http\Controllers\Controller;
use App\Http\Requests\SaveMedicineRequest;
use App\Http\Resources\MedicineResource;
use App\Models\Medicine;
use App\Models\ParentProfile;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Gate;

class MedicineController extends Controller
{
    public function index(Request $request, ParentProfile $parentProfile): AnonymousResourceCollection
    {
        $this->authorizeProfile($request, $parentProfile);

        return MedicineResource::collection($parentProfile->medicines()->with('doseTimes')->get());
    }

    public function show(Request $request, Medicine $medicine): MedicineResource
    {
        $this->authorizeProfile($request, $medicine->parentProfile);

        return new MedicineResource($medicine->load('doseTimes'));
    }

    public function store(SaveMedicineRequest $request, ParentProfile $parentProfile, CreateMedicineAction $action): JsonResponse
    {
        $this->authorizeProfile($request, $parentProfile);

        $medicine = $action->execute($parentProfile, $request->validated());

        return (new MedicineResource($medicine))->response()->setStatusCode(201);
    }

    public function update(SaveMedicineRequest $request, Medicine $medicine, UpdateMedicineAction $action): MedicineResource
    {
        $this->authorizeProfile($request, $medicine->parentProfile);

        return new MedicineResource($action->execute($medicine, $request->validated()));
    }

    public function pause(Request $request, Medicine $medicine, SetMedicinePausedAction $action): MedicineResource
    {
        $this->authorizeProfile($request, $medicine->parentProfile);

        return new MedicineResource($action->execute($medicine, true));
    }

    public function resume(Request $request, Medicine $medicine, SetMedicinePausedAction $action): MedicineResource
    {
        $this->authorizeProfile($request, $medicine->parentProfile);

        return new MedicineResource($action->execute($medicine, false));
    }

    public function destroy(Request $request, Medicine $medicine, DeleteMedicineAction $action): Response
    {
        $this->authorizeProfile($request, $medicine->parentProfile);

        $action->execute($medicine);

        return response()->noContent();
    }

    private function authorizeProfile(Request $request, ?ParentProfile $profile): void
    {
        abort_unless($profile !== null && Gate::forUser($request->user())->allows('access', $profile), 404);
    }
}
