<?php

namespace App\Actions\Lifecycle;

use App\Models\Device;
use App\Models\Follower;
use App\Models\PairingCode;
use App\Models\ParentProfile;
use Illuminate\Support\Facades\DB;

class DeleteDeviceDataAction
{
    public function __construct(private readonly DeleteParentProfileAction $deleteProfile) {}

    public function execute(Device $device): void
    {
        DB::transaction(function () use ($device) {
            if ($device->isFollower()) {
                $this->deleteFollower($device);

                return;
            }

            $this->deleteParentDevice($device);
        });
    }

    private function deleteParentDevice(Device $device): void
    {
        if ($device->parent_profile_id !== null) {
            $profile = ParentProfile::query()->whereKey($device->parent_profile_id)->lockForUpdate()->first();
            if ($profile !== null) {
                $this->deleteProfile->delete($profile, [$device->id]);
            }
        }

        PairingCode::query()->where('device_id', $device->id)->delete();
        $device->tokens()->delete();
        Device::query()->whereKey($device->id)->delete();
    }

    private function deleteFollower(Device $device): void
    {
        $followerId = $device->follower_id;
        if ($followerId === null) {
            $device->tokens()->delete();
            Device::query()->whereKey($device->id)->delete();

            return;
        }

        $follower = Follower::query()->whereKey($followerId)->lockForUpdate()->firstOrFail();

        $profileIds = DB::table('follower_parent_profile')
            ->where('follower_id', $followerId)
            ->lockForUpdate()
            ->pluck('parent_profile_id')
            ->all();

        $profiles = ParentProfile::query()
            ->whereIn('id', $profileIds)
            ->orderBy('id')
            ->lockForUpdate()
            ->get();

        $followerDeviceIds = Device::query()->where('follower_id', $followerId)->lockForUpdate()->pluck('id')->all();

        $follower->parentProfiles()->detach();

        foreach ($profiles as $profile) {
            $remaining = DB::table('follower_parent_profile')
                ->where('parent_profile_id', $profile->id)
                ->lockForUpdate()
                ->count();
            if ($remaining === 0) {
                $this->deleteProfile->delete($profile, $followerDeviceIds);
            }
        }

        DB::table('personal_access_tokens')
            ->where('tokenable_type', $device->getMorphClass())
            ->whereIn('tokenable_id', $followerDeviceIds)
            ->delete();
        Device::query()->whereIn('id', $followerDeviceIds)->delete();
        Follower::query()->whereKey($followerId)->delete();
    }
}
