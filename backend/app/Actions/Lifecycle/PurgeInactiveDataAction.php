<?php

namespace App\Actions\Lifecycle;

use App\Models\Device;
use App\Models\Follower;
use App\Models\PairingCode;
use App\Models\ParentProfile;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Query\Builder as QueryBuilder;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Throwable;

class PurgeInactiveDataAction
{
    public const INACTIVE_DAYS = 30;

    private const LIVE_SQL = 'COALESCE(devices.last_seen_at, devices.created_at) >= ?';

    public function __construct(private readonly DeleteParentProfileAction $deleteProfile) {}

    public function execute(bool $dryRun = false): array
    {
        $cutoff = now()->subDays(self::INACTIVE_DAYS);

        $profileIds = $this->orphanProfiles($cutoff)->orderBy('id')->pluck('id')->all();
        $followerIds = $this->staleFollowers($cutoff)->orderBy('id')->pluck('id')->all();
        $deviceIds = $this->detachedParentDevices($cutoff)->orderBy('id')->pluck('id')->all();

        if ($dryRun) {
            return ['profiles' => count($profileIds), 'followers' => count($followerIds), 'devices' => count($deviceIds), 'failed' => 0];
        }

        $result = ['profiles' => 0, 'followers' => 0, 'devices' => 0, 'failed' => 0];

        foreach ($profileIds as $id) {
            $this->attempt($result, 'profiles', 'parent_profile_id', $id, function () use ($cutoff, $id) {
                $this->lockLinkedDevices($id);
                $profile = $this->orphanProfiles($cutoff)->whereKey($id)->lockForUpdate()->first();
                if ($profile === null) {
                    return false;
                }
                $this->deleteProfile->delete($profile);

                return true;
            });
        }

        foreach ($followerIds as $id) {
            $this->attempt($result, 'followers', 'follower_id', $id, function () use ($cutoff, $id) {
                $deviceIds = Device::query()->where('follower_id', $id)->lockForUpdate()->pluck('id')->all();
                $follower = $this->staleFollowers($cutoff)->whereKey($id)->lockForUpdate()->first();
                if ($follower === null) {
                    return false;
                }
                $follower->parentProfiles()->detach();
                $this->deleteTokens($deviceIds);
                Device::query()->whereIn('id', $deviceIds)->delete();
                Follower::query()->whereKey($id)->delete();

                return true;
            });
        }

        foreach ($deviceIds as $id) {
            $this->attempt($result, 'devices', 'device_id', $id, function () use ($cutoff, $id) {
                $device = $this->detachedParentDevices($cutoff)->whereKey($id)->lockForUpdate()->first();
                if ($device === null) {
                    return false;
                }
                $this->deleteTokens([$id]);
                PairingCode::query()->where('device_id', $id)->delete();
                Device::query()->whereKey($id)->delete();

                return true;
            });
        }

        return $result;
    }

    private function attempt(array &$result, string $kind, string $idKey, string $id, callable $delete): void
    {
        try {
            if (DB::transaction($delete)) {
                $result[$kind]++;
            }
        } catch (Throwable $e) {
            $result['failed']++;
            Log::error('lifecycle purge failed', ['kind' => $kind, $idKey => $id, 'exception' => $e::class]);
        }
    }

    private function lockLinkedDevices(string $profileId): void
    {
        Device::query()
            ->where(function (Builder $q) use ($profileId) {
                $q->where(function (Builder $parents) use ($profileId) {
                    $parents->where('role', Device::ROLE_PARENT)->where('parent_profile_id', $profileId);
                })->orWhere(function (Builder $followers) use ($profileId) {
                    $followers->where('role', Device::ROLE_FOLLOWER)->whereIn('follower_id', function (QueryBuilder $links) use ($profileId) {
                        $links->select('follower_id')->from('follower_parent_profile')->where('parent_profile_id', $profileId);
                    });
                });
            })
            ->orderBy('id')
            ->lockForUpdate()
            ->pluck('id');
    }

    private function orphanProfiles(Carbon $cutoff): Builder
    {
        return ParentProfile::query()
            ->whereNotExists(fn (QueryBuilder $q) => $this->linkedDevices($q)->whereRaw(self::LIVE_SQL, [$cutoff]))
            ->where(function (Builder $q) use ($cutoff) {
                $q->whereExists(fn (QueryBuilder $devices) => $this->linkedDevices($devices))
                    ->orWhere('parent_profiles.created_at', '<', $cutoff);
            });
    }

    private function linkedDevices(QueryBuilder $query): QueryBuilder
    {
        return $query->select(DB::raw(1))->from('devices')->where(function (QueryBuilder $q) {
            $q->where(function (QueryBuilder $parents) {
                $parents->where('devices.role', Device::ROLE_PARENT)
                    ->whereColumn('devices.parent_profile_id', 'parent_profiles.id');
            })->orWhere(function (QueryBuilder $followers) {
                $followers->where('devices.role', Device::ROLE_FOLLOWER)
                    ->whereIn('devices.follower_id', function (QueryBuilder $links) {
                        $links->select('follower_parent_profile.follower_id')
                            ->from('follower_parent_profile')
                            ->whereColumn('follower_parent_profile.parent_profile_id', 'parent_profiles.id');
                    });
            });
        });
    }

    private function staleFollowers(Carbon $cutoff): Builder
    {
        $devices = fn (QueryBuilder $q) => $q->select(DB::raw(1))->from('devices')->whereColumn('devices.follower_id', 'followers.id');

        return Follower::query()
            ->whereNotExists(fn (QueryBuilder $q) => $devices($q)->whereRaw(self::LIVE_SQL, [$cutoff]))
            ->whereNotExists(fn (QueryBuilder $q) => $devices($q)->whereNotNull('devices.push_token'))
            ->where(function (Builder $q) use ($cutoff, $devices) {
                $q->whereExists($devices)->orWhere('followers.created_at', '<', $cutoff);
            });
    }

    private function detachedParentDevices(Carbon $cutoff): Builder
    {
        return Device::query()
            ->where('role', Device::ROLE_PARENT)
            ->whereNull('parent_profile_id')
            ->whereRaw('COALESCE(devices.last_seen_at, devices.created_at) < ?', [$cutoff]);
    }

    private function deleteTokens(array $deviceIds): void
    {
        DB::table('personal_access_tokens')
            ->where('tokenable_type', (new Device)->getMorphClass())
            ->whereIn('tokenable_id', $deviceIds)
            ->delete();
    }
}
