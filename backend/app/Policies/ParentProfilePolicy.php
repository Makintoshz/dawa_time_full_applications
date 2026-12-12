<?php

namespace App\Policies;

use App\Models\Device;
use App\Models\ParentProfile;

class ParentProfilePolicy
{
    public function access(Device $device, ParentProfile $profile): bool
    {
        if ($device->isParent()) {
            return $device->parent_profile_id !== null && $device->parent_profile_id === $profile->id;
        }

        if ($device->isFollower() && $device->follower_id !== null) {
            return $profile->followers()->whereKey($device->follower_id)->exists();
        }

        return false;
    }
}
