<?php

namespace App\Actions\Lifecycle;

use App\Models\Device;
use App\Models\Medicine;
use App\Models\PairingCode;
use App\Models\ParentProfile;
use App\Services\Push\FcmClient;
use App\Services\Push\PushSignal;
use App\Services\Push\PushSignalType;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Storage;
use Throwable;

class DeleteParentProfileAction
{
    public function __construct(private readonly FcmClient $fcm) {}

    public function delete(ParentProfile $profile, array $excludeDeviceIds = []): void
    {
        $profileId = $profile->id;

        $followerIds = DB::table('follower_parent_profile')
            ->where('parent_profile_id', $profileId)
            ->pluck('follower_id');

        $recipientIds = Device::query()
            ->where(function ($query) use ($profileId, $followerIds) {
                $query->where(function ($parents) use ($profileId) {
                    $parents->where('role', Device::ROLE_PARENT)->where('parent_profile_id', $profileId);
                })->orWhere(function ($followers) use ($followerIds) {
                    $followers->where('role', Device::ROLE_FOLLOWER)->whereIn('follower_id', $followerIds);
                });
            })
            ->whereNotNull('push_token')
            ->when($excludeDeviceIds !== [], fn ($query) => $query->whereNotIn('id', $excludeDeviceIds))
            ->orderBy('id')
            ->pluck('id')
            ->all();

        Medicine::withTrashed()->where('parent_profile_id', $profileId)->get()
            ->each(fn (Medicine $medicine) => $medicine->forceDelete());
        PairingCode::query()->where('parent_profile_id', $profileId)->delete();
        ParentProfile::query()->whereKey($profileId)->delete();

        $fcm = $this->fcm;
        DB::afterCommit(function () use ($fcm, $profileId, $recipientIds) {
            Storage::disk('local')->deleteDirectory("photos/{$profileId}");

            if ($recipientIds === []) {
                return;
            }

            defer(function () use ($fcm, $profileId, $recipientIds) {
                $devices = Device::query()->whereIn('id', $recipientIds)->whereNotNull('push_token')->get();

                foreach ($devices as $device) {
                    try {
                        $fcm->send($device, new PushSignal(PushSignalType::ProfileDeleted, $profileId));
                    } catch (Throwable $e) {
                        Log::warning('push failed: profile_deleted signal', ['device_id' => $device->id, 'exception' => $e::class]);
                    }
                }
            })->always();
        });
    }
}
