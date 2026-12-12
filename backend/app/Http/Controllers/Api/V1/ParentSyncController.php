<?php

namespace App\Http\Controllers\Api\V1;

use App\Actions\Medicines\AcknowledgeSyncAction;
use App\Actions\Medicines\BuildParentSnapshotAction;
use App\Http\Controllers\Controller;
use App\Http\Requests\ParentSnapshotRequest;
use App\Http\Requests\SyncAckRequest;
use App\Models\Device;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Response;

class ParentSyncController extends Controller
{
    public function snapshot(ParentSnapshotRequest $request, BuildParentSnapshotAction $action): JsonResponse
    {
        $device = $request->user();

        return response()->json($action->execute($device, $request->validated('timezone')));
    }

    public function ack(SyncAckRequest $request, AcknowledgeSyncAction $action): Response
    {
        $device = $request->user();
        $action->execute($device, (int) $request->validated('version'));

        return response()->noContent();
    }
}
