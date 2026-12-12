<?php

namespace App\Actions\Medicines;

use App\Models\Device;
use Illuminate\Validation\ValidationException;

class AcknowledgeSyncAction
{
    public function execute(Device $device, int $version): void
    {
        $profile = $device->parent_profile_id === null ? null : $device->parentProfile;
        abort_if($profile === null, 404);

        if ($version > $profile->sync_version) {
            throw ValidationException::withMessages([
                'version' => 'The version is above the profile sync version.',
            ]);
        }

        if ($device->synced_version !== null && $version <= $device->synced_version) {
            return;
        }

        $device->forceFill(['synced_version' => $version, 'synced_at' => now()])->save();
    }
}
