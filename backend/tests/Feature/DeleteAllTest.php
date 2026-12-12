<?php

namespace Tests\Feature;

use App\Models\Device;
use App\Models\DoseEvent;
use App\Models\DoseTime;
use App\Models\Follower;
use App\Models\Medicine;
use App\Models\PairingCode;
use App\Models\ParentProfile;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use RuntimeException;
use Tests\TestCase;

class DeleteAllTest extends TestCase
{
    use MedicineFixtures, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->fakePush();
        Storage::fake('local');
    }

    private function withPushToken(Device $device, string $token = 'push-token'): Device
    {
        $device->forceFill(['push_token' => $token.'-'.$device->id])->save();

        return $device->fresh();
    }

    private function code(Device $device, ?ParentProfile $profile = null): PairingCode
    {
        return PairingCode::create([
            'device_id' => $device->id,
            'code_hash' => PairingCode::hashCode(bin2hex(random_bytes(8))),
            'expires_at' => now()->addMinutes(5),
            'parent_profile_id' => $profile?->id,
        ]);
    }

    private function fullProfile(Device $follower, ?Device $parent = null): array
    {
        $profile = $follower->follower->parentProfiles()->first() ?? $this->profile();
        $kept = $this->createMedicine($follower, $profile);
        $trashed = $this->createMedicine($follower, $profile, ['name' => 'ب']);
        $this->asDevice($follower)->deleteJson("/api/v1/medicines/{$trashed}")->assertNoContent();
        foreach ([$kept, $trashed] as $medicineId) {
            DoseEvent::create([
                'parent_profile_id' => $profile->id,
                'medicine_id' => $medicineId,
                'scheduled_at' => now()->subDay()->startOfMinute(),
                'status' => DoseEvent::STATUS_TAKEN,
                'taken_at' => now()->subDay(),
            ]);
        }
        Storage::disk('local')->put("photos/{$profile->id}/x.jpg", 'jpeg');
        if ($parent !== null) {
            $this->code($parent, $profile);
        }

        return ['profile' => $profile, 'medicines' => [$kept, $trashed]];
    }

    private function assertProfileGone(string $profileId, array $medicineIds): void
    {
        $this->assertNull(ParentProfile::find($profileId));
        $this->assertSame(0, Medicine::withTrashed()->where('parent_profile_id', $profileId)->count());
        $this->assertSame(0, DoseTime::whereIn('medicine_id', $medicineIds)->count());
        $this->assertSame(0, DoseEvent::where('parent_profile_id', $profileId)->count());
        $this->assertSame(0, DoseEvent::whereIn('medicine_id', $medicineIds)->count());
        $this->assertSame(0, DB::table('follower_parent_profile')->where('parent_profile_id', $profileId)->count());
        $this->assertSame(0, PairingCode::where('parent_profile_id', $profileId)->count());
        $this->assertFalse(Storage::disk('local')->exists("photos/{$profileId}"));
        $this->assertSame([], Storage::disk('local')->allFiles("photos/{$profileId}"));
    }

    private function tokenCount(Device $device): int
    {
        return DB::table('personal_access_tokens')->where('tokenable_id', $device->id)->count();
    }

    private function sentProfileDeleted(): array
    {
        return array_values(array_map(
            fn (array $sent) => ['device' => $sent['device']->id, 'data' => $sent['signal']->toData()],
            array_filter($this->sent, fn (array $sent) => $sent['signal']->toData()['type'] === 'profile_deleted'),
        ));
    }

    public function test_a_paired_parent_deletes_its_whole_profile_and_itself(): void
    {
        $profile = $this->profile();
        $sara = $this->linkedFollower($profile);
        $brother = $this->linkedFollower($profile);
        $parent = $this->parentDevice($profile);
        ['medicines' => $medicineIds] = $this->fullProfile($sara, $parent);
        $this->asDevice($parent)->getJson('/api/v1/devices/me')->assertOk();
        $this->assertSame(1, $this->tokenCount($parent));
        $this->assertGreaterThan(0, DoseTime::whereIn('medicine_id', $medicineIds)->count());

        $this->asDevice($parent)->deleteJson('/api/v1/devices/me')->assertNoContent();

        $this->assertProfileGone($profile->id, $medicineIds);
        $this->assertNull(Device::find($parent->id));
        $this->assertSame(0, $this->tokenCount($parent));
        $this->assertSame(0, PairingCode::where('device_id', $parent->id)->count());
        $this->assertNotNull(Device::find($sara->id));
        $this->assertNotNull(Device::find($brother->id));
        $this->assertSame(2, Follower::count());
        $this->assertSame(1, $this->tokenCount($sara));
    }

    public function test_the_photo_folder_goes_and_other_profiles_files_stay(): void
    {
        $other = $this->profile();
        Storage::disk('local')->put("photos/{$other->id}/keep.jpg", 'jpeg');
        $profile = $this->profile();
        $this->linkedFollower($profile);
        $parent = $this->parentDevice($profile);
        Storage::disk('local')->put("photos/{$profile->id}/x.jpg", 'jpeg');

        $this->asDevice($parent)->deleteJson('/api/v1/devices/me')->assertNoContent();

        $this->assertSame(["photos/{$other->id}/keep.jpg"], Storage::disk('local')->allFiles());
    }

    public function test_a_failure_inside_the_transaction_rolls_back_every_row_and_keeps_files(): void
    {
        $profile = $this->profile();
        $sara = $this->withPushToken($this->linkedFollower($profile));
        $parent = $this->parentDevice($profile);
        ['medicines' => $medicineIds] = $this->fullProfile($sara, $parent);
        $this->asDevice($parent)->getJson('/api/v1/devices/me')->assertOk();
        $counts = $this->rowCounts();
        $this->sent = [];
        DB::statement('CREATE TRIGGER abort_profile_delete BEFORE DELETE ON parent_profiles BEGIN SELECT RAISE(ABORT, \'boom\'); END');

        $this->asDevice($parent)->deleteJson('/api/v1/devices/me')
            ->assertServerError()->assertJsonPath('error.code', 'server_error');

        $this->assertSame($counts, $this->rowCounts());
        $this->assertNotNull(ParentProfile::find($profile->id));
        $this->assertSame(2, Medicine::withTrashed()->whereIn('id', $medicineIds)->count());
        $this->assertSame(["photos/{$profile->id}/x.jpg"], Storage::disk('local')->allFiles());
        $this->assertSame([], $this->sent);
    }

    private function rowCounts(): array
    {
        $tables = ['parent_profiles', 'medicines', 'dose_times', 'dose_events', 'follower_parent_profile',
            'pairing_codes', 'devices', 'followers', 'personal_access_tokens'];

        return array_combine($tables, array_map(fn (string $table) => DB::table($table)->count(), $tables));
    }

    public function test_a_parent_delete_signals_each_follower_device_holding_a_token_after_commit(): void
    {
        $profile = $this->profile();
        $sara = $this->withPushToken($this->linkedFollower($profile));
        $this->linkedFollower($profile);
        $parent = $this->withPushToken($this->parentDevice($profile));
        $this->sent = [];

        $this->asDevice($parent)->deleteJson('/api/v1/devices/me')->assertNoContent();

        $this->assertSame(
            [['device' => $sara->id, 'data' => ['type' => 'profile_deleted', 'profile_id' => $profile->id]]],
            $this->sentProfileDeleted(),
        );
        $this->assertCount(1, $this->sent);
    }

    public function test_a_push_failure_never_fails_the_delete(): void
    {
        $profile = $this->profile();
        $this->withPushToken($this->linkedFollower($profile));
        $parent = $this->parentDevice($profile);
        $this->pushThrows = new RuntimeException('fcm down');

        $this->asDevice($parent)->deleteJson('/api/v1/devices/me')->assertNoContent();

        $this->assertNull(ParentProfile::find($profile->id));
    }

    public function test_an_unpaired_parent_deletes_only_its_device_tokens_and_codes(): void
    {
        $profile = $this->profile();
        $sara = $this->linkedFollower($profile);
        $this->parentDevice($profile);
        $unpaired = $this->parentDevice();
        $this->code($unpaired);
        $this->asDevice($unpaired)->getJson('/api/v1/devices/me')->assertOk();
        $before = $this->rowCounts();

        $this->asDevice($unpaired)->deleteJson('/api/v1/devices/me')->assertNoContent();

        $this->assertNull(Device::find($unpaired->id));
        $this->assertSame(0, $this->tokenCount($unpaired));
        $this->assertSame(0, PairingCode::where('device_id', $unpaired->id)->count());
        $after = $this->rowCounts();
        $this->assertSame($before['devices'] - 1, $after['devices']);
        $this->assertSame($before['pairing_codes'] - 1, $after['pairing_codes']);
        $this->assertSame($before['personal_access_tokens'] - 1, $after['personal_access_tokens']);
        unset($before['devices'], $before['pairing_codes'], $before['personal_access_tokens'],
            $after['devices'], $after['pairing_codes'], $after['personal_access_tokens']);
        $this->assertSame($before, $after);
        $this->assertNotNull(Device::find($sara->id));
        $this->assertSame([], $this->sent);
    }

    public function test_a_follower_deletes_itself_its_sole_profile_and_leaves_a_shared_one_untouched(): void
    {
        $soleProfile = $this->profile();
        $sara = $this->withPushToken($this->linkedFollower($soleProfile));
        $soleParent = $this->withPushToken($this->parentDevice($soleProfile));
        ['medicines' => $soleMedicines] = $this->fullProfile($sara, $soleParent);

        $shared = $this->profile();
        $sara->follower->parentProfiles()->attach($shared->id);
        $brother = $this->withPushToken($this->linkedFollower($shared));
        $sharedParent = $this->withPushToken($this->parentDevice($shared));
        $sharedMedicine = $this->createMedicine($brother, $shared);
        Storage::disk('local')->put("photos/{$shared->id}/y.jpg", 'jpeg');
        $sharedCode = $this->code($sharedParent, $shared);

        $saraTablet = Device::create(['role' => 'follower', 'platform' => 'android', 'follower_id' => $sara->follower_id]);
        $saraTablet = $this->withPushToken($saraTablet);
        $this->asDevice($saraTablet)->getJson('/api/v1/devices/me')->assertOk();

        $sharedRows = [
            'medicines' => Medicine::withTrashed()->where('parent_profile_id', $shared->id)->count(),
            'dose_times' => DoseTime::where('medicine_id', $sharedMedicine)->count(),
            'dose_events' => DoseEvent::where('parent_profile_id', $shared->id)->count(),
        ];
        $this->sent = [];

        $this->asDevice($sara)->deleteJson('/api/v1/devices/me')->assertNoContent();

        $this->assertNull(Follower::find($sara->follower_id));
        $this->assertNull(Device::find($sara->id));
        $this->assertNull(Device::find($saraTablet->id));
        $this->assertSame(0, $this->tokenCount($sara));
        $this->assertSame(0, $this->tokenCount($saraTablet));
        $this->assertSame(0, DB::table('follower_parent_profile')->where('follower_id', $sara->follower_id)->count());

        $this->assertProfileGone($soleProfile->id, $soleMedicines);
        $this->assertNull($soleParent->fresh()->parent_profile_id);

        $this->assertNotNull(ParentProfile::find($shared->id));
        $this->assertSame($shared->id, $sharedParent->fresh()->parent_profile_id);
        $this->assertSame(1, DB::table('follower_parent_profile')->where('parent_profile_id', $shared->id)->count());
        $this->assertSame($sharedRows, [
            'medicines' => Medicine::withTrashed()->where('parent_profile_id', $shared->id)->count(),
            'dose_times' => DoseTime::where('medicine_id', $sharedMedicine)->count(),
            'dose_events' => DoseEvent::where('parent_profile_id', $shared->id)->count(),
        ]);
        $this->assertNotNull(PairingCode::find($sharedCode->id));
        $this->assertSame(["photos/{$shared->id}/y.jpg"], Storage::disk('local')->allFiles());

        $this->assertSame(
            [['device' => $soleParent->id, 'data' => ['type' => 'profile_deleted', 'profile_id' => $soleProfile->id]]],
            $this->sentProfileDeleted(),
        );
        $this->assertCount(1, $this->sent);
    }

    public function test_the_deleted_token_answers_401_everywhere(): void
    {
        $profile = $this->profile();
        $sara = $this->linkedFollower($profile);
        $token = $sara->createToken('device')->plainTextToken;

        $this->withToken($token)->deleteJson('/api/v1/devices/me')->assertNoContent();

        $this->app['auth']->forgetGuards();
        $this->withToken($token)->getJson('/api/v1/devices/me')->assertUnauthorized();
        $this->app['auth']->forgetGuards();
        $this->withToken($token)->getJson('/api/v1/parent-profiles')->assertUnauthorized();
        $this->app['auth']->forgetGuards();
        $this->withToken($token)->deleteJson('/api/v1/devices/me')->assertUnauthorized();
    }
}
