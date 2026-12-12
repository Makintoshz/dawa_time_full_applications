<?php

namespace App\Http\Controllers\Api\V1;

use App\Actions\Devices\RegisterDeviceAction;
use App\Actions\Lifecycle\DeleteDeviceDataAction;
use App\Http\Controllers\Controller;
use App\Http\Requests\RegisterDeviceRequest;
use App\Http\Requests\UpdatePushTokenRequest;
use App\Models\Device;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;

class DeviceController extends Controller
{
    public function store(RegisterDeviceRequest $request, RegisterDeviceAction $action): JsonResponse
    {
        ['device' => $device, 'token' => $token] = $action->execute($request->validated());

        return response()->json([
            'device' => ['id' => $device->id, 'role' => $device->role],
            'token' => $token,
        ], 201);
    }

    public function me(Request $request): JsonResponse
    {
        $device = $request->user();

        return response()->json([
            'device' => [
                'id' => $device->id,
                'role' => $device->role,
                'parent_profile_id' => $device->parent_profile_id,
            ],
        ]);
    }

    public function updatePushToken(UpdatePushTokenRequest $request): Response
    {
        $device = $request->user();
        $device->forceFill(['push_token' => $request->validated('push_token')])->save();

        return response()->noContent();
    }

    public function destroy(Request $request, DeleteDeviceDataAction $action): Response
    {
        $device = $request->user();
        $action->execute($device);

        return response()->noContent();
    }
}
