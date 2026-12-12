<?php

namespace App\Actions\Pairing;

use App\Exceptions\ApiException;
use App\Models\Device;
use App\Models\Follower;
use App\Models\PairingCode;
use App\Models\ParentProfile;
use App\Services\Push\FcmClient;
use App\Services\Push\PushSignal;
use App\Services\Push\PushSignalType;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Throwable;

class ClaimPairingCodeAction
{
    public const INTENT_JOIN = 'join';

    public const INTENT_NEW_PARENT = 'new_parent';

    public const INTENT_REPLACE_DEVICE = 'replace_device';

    public function __construct(private readonly FcmClient $fcm) {}

    public function execute(
        Device $follower,
        string $code,
        string $intent,
        ?string $displayName = null,
        ?string $parentProfileId = null,
    ): ParentProfile {
        $result = DB::transaction(function () use ($follower, $code, $intent, $displayName, $parentProfileId) {
            $pairingCode = PairingCode::query()
                ->matchingCode($code)
                ->lockForUpdate()
                ->first();

            if ($pairingCode === null || ! $pairingCode->isUsable()) {
                throw ApiException::pairingCodeInvalid();
            }

            $parentDevice = Device::query()->lockForUpdate()->find($pairingCode->device_id);
            if ($parentDevice === null) {
                throw ApiException::pairingCodeInvalid();
            }

            $followerRecord = $follower->follower;
            if ($followerRecord === null) {
                abort(403);
            }

            $oldDevices = [];
            $profile = match ($intent) {
                self::INTENT_JOIN => $this->join($parentDevice),
                self::INTENT_NEW_PARENT => $this->newParent($parentDevice, (string) $displayName),
                self::INTENT_REPLACE_DEVICE => $this->replaceDevice(
                    $followerRecord, $parentDevice, (string) $parentProfileId, $oldDevices,
                ),
            };

            $followerRecord->parentProfiles()->syncWithoutDetaching([$profile->id]);

            $pairingCode->forceFill([
                'consumed_at' => now(),
                'parent_profile_id' => $profile->id,
            ])->save();

            return [$profile, [$parentDevice, ...$oldDevices]];
        });

        [$profile, $pushDevices] = $result;

        $fcm = $this->fcm;
        defer(function () use ($fcm, $pushDevices, $profile) {
            foreach ($pushDevices as $device) {
                try {
                    $fcm->send($device, new PushSignal(PushSignalType::Paired, $profile->id));
                } catch (Throwable $e) {
                    Log::warning('push failed: paired signal', ['device_id' => $device->id, 'exception' => $e::class]);
                }
            }
        });

        return $profile;
    }

    private function join(Device $parentDevice): ParentProfile
    {
        $profile = $parentDevice->parent_profile_id === null ? null : $parentDevice->parentProfile;
        if ($profile === null) {
            throw ApiException::pairingIntentMismatch();
        }

        return $profile;
    }

    private function newParent(Device $parentDevice, string $displayName): ParentProfile
    {
        if ($parentDevice->parent_profile_id !== null) {
            throw ApiException::pairingIntentMismatch();
        }

        $profile = ParentProfile::create([
            'display_name' => $displayName,
            'timezone' => $parentDevice->timezone ?? 'UTC',
        ]);

        $parentDevice->forceFill(['parent_profile_id' => $profile->id])->save();

        return $profile;
    }

    private function replaceDevice(
        Follower $followerRecord,
        Device $parentDevice,
        string $parentProfileId,
        array &$oldDevices,
    ): ParentProfile {
        if ($parentDevice->parent_profile_id !== null) {
            throw ApiException::pairingIntentMismatch();
        }

        $profile = $followerRecord->parentProfiles()
            ->whereKey($parentProfileId)
            ->lockForUpdate()
            ->first();
        if ($profile === null) {
            abort(404);
        }

        $previous = Device::query()
            ->where('parent_profile_id', $profile->id)
            ->whereKeyNot($parentDevice->id)
            ->lockForUpdate()
            ->get();

        foreach ($previous as $old) {
            $old->tokens()->delete();
            $old->forceFill(['parent_profile_id' => null])->save();
            PairingCode::query()
                ->where('device_id', $old->id)
                ->usable()
                ->update(['expires_at' => now()]);
            $oldDevices[] = $old;
        }

        $parentDevice->forceFill(['parent_profile_id' => $profile->id])->save();

        return $profile;
    }
}
