<?php

namespace App\Http\Controllers\Api\V1;

use App\Actions\Pairing\ClaimPairingCodeAction;
use App\Actions\Pairing\InspectPairingCodeAction;
use App\Actions\Pairing\IssuePairingCodeAction;
use App\Http\Controllers\Controller;
use App\Http\Requests\ClaimPairingCodeRequest;
use App\Http\Requests\InspectPairingCodeRequest;
use App\Models\Device;
use App\Models\PairingCode;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class PairingController extends Controller
{
    public function store(Request $request, IssuePairingCodeAction $action): JsonResponse
    {
        $device = $request->user();
        ['pairing_code' => $pairingCode, 'code' => $code, 'short_code' => $shortCode] = $action->execute($device);

        return response()->json([
            'id' => $pairingCode->id,
            'code' => $code,
            'short_code' => $shortCode,
            'expires_at' => $pairingCode->expires_at->toIso8601ZuluString(),
        ], 201);
    }

    public function show(Request $request, PairingCode $pairingCode): JsonResponse
    {
        abort_unless($pairingCode->device_id === $request->user()->getAuthIdentifier(), 404);

        return response()->json([
            'id' => $pairingCode->id,
            'consumed' => $pairingCode->consumed_at !== null,
            'parent_profile_id' => $pairingCode->parent_profile_id,
        ]);
    }

    public function inspect(InspectPairingCodeRequest $request, InspectPairingCodeAction $action): JsonResponse
    {
        return response()->json($action->execute($request->validated('code')));
    }

    public function claim(ClaimPairingCodeRequest $request, ClaimPairingCodeAction $action): JsonResponse
    {
        $device = $request->user();
        $profile = $action->execute(
            $device,
            $request->validated('code'),
            $request->validated('intent'),
            $request->validated('display_name'),
            $request->validated('parent_profile_id'),
        );

        return response()->json([
            'parent_profile' => ['id' => $profile->id, 'display_name' => $profile->display_name],
        ]);
    }
}
