<?php

namespace App\Http\Controllers\Api\V1;

use App\Actions\Doses\ConfirmDosesAction;
use App\Http\Controllers\Controller;
use App\Http\Requests\ConfirmDosesRequest;
use App\Models\Device;
use Illuminate\Http\JsonResponse;

class DoseConfirmationController extends Controller
{
    public function store(ConfirmDosesRequest $request, ConfirmDosesAction $action): JsonResponse
    {
        $device = $request->user();

        return response()->json($action->execute($device, $request->validated('confirmations')));
    }
}
