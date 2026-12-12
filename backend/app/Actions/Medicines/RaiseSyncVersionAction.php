<?php

namespace App\Actions\Medicines;

use App\Models\Device;
use App\Models\ParentProfile;
use App\Services\Push\FcmClient;
use App\Services\Push\PushSignal;
use App\Services\Push\PushSignalType;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Throwable;

class RaiseSyncVersionAction
{
    public function __construct(private readonly FcmClient $fcm) {}

    public function execute(ParentProfile $profile): int
    {
        $locked = ParentProfile::query()->whereKey($profile->id)->lockForUpdate()->firstOrFail();
        $locked->increment('sync_version', 1, ['sync_version_changed_at' => now()]);

        $version = (int) $locked->sync_version;
        $profile->forceFill([
            'sync_version' => $version,
            'sync_version_changed_at' => $locked->sync_version_changed_at,
        ])->syncOriginal();

        $profileId = $profile->id;
        $fcm = $this->fcm;
        DB::afterCommit(function () use ($fcm, $profileId, $version) {
            defer(function () use ($fcm, $profileId, $version) {
                $devices = Device::query()
                    ->where('parent_profile_id', $profileId)
                    ->where('role', Device::ROLE_PARENT)
                    ->get();

                foreach ($devices as $device) {
                    try {
                        $fcm->send($device, new PushSignal(PushSignalType::Sync, $profileId, $version));
                    } catch (Throwable $e) {
                        Log::warning('push failed: sync signal', ['device_id' => $device->id, 'exception' => $e::class]);
                    }
                }
            });
        });

        return $version;
    }
}
