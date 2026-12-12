<?php

namespace App\Http\Controllers\Api\V1;

use App\Actions\Doses\BuildDoseBoardAction;
use App\Http\Controllers\Controller;
use App\Models\Device;
use App\Models\ParentProfile;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Gate;

class ParentProfileController extends Controller
{
    public function index(Request $request, BuildDoseBoardAction $board): JsonResponse
    {
        $device = $request->user();
        $follower = $device->follower;

        $profiles = $follower === null ? collect() : $follower->parentProfiles()
            ->orderBy('follower_parent_profile.created_at')
            ->orderBy('parent_profiles.id')
            ->get(['parent_profiles.id', 'parent_profiles.display_name', 'parent_profiles.timezone']);

        $today = $board->todaySummaries($profiles, Carbon::now());

        return response()->json([
            'data' => $profiles->map(fn (ParentProfile $profile) => [
                'id' => $profile->id,
                'display_name' => $profile->display_name,
                'today' => $today[$profile->id],
            ])->values(),
        ]);
    }

    public function show(Request $request, ParentProfile $parentProfile): JsonResponse
    {
        abort_unless(Gate::forUser($request->user())->allows('access', $parentProfile), 404);

        return response()->json([
            'id' => $parentProfile->id,
            'display_name' => $parentProfile->display_name,
            'timezone' => $parentProfile->timezone,
            'sync_version' => $parentProfile->sync_version,
        ]);
    }

    public function board(Request $request, ParentProfile $parentProfile, BuildDoseBoardAction $board): JsonResponse
    {
        abort_unless(Gate::forUser($request->user())->allows('access', $parentProfile), 404);

        return response()->json($board->execute($parentProfile, Carbon::now()));
    }

    public function unfollow(Request $request, ParentProfile $parentProfile): Response
    {
        $device = $request->user();
        abort_unless(Gate::forUser($device)->allows('access', $parentProfile), 404);

        $follower = $device->follower;
        abort_if($follower === null, 404);

        $follower->parentProfiles()->detach($parentProfile->id);

        return response()->noContent();
    }
}
