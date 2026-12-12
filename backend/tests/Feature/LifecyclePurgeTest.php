<?php

namespace Tests\Feature;

use App\Models\Device;
use App\Models\DoseEvent;
use App\Models\DoseTime;
use App\Models\Follower;
use App\Models\Medicine;
use App\Models\PairingCode;
use App\Models\ParentProfile;
use Illuminate\Console\Scheduling\Event;
use Illuminate\Console\Scheduling\Schedule;
use Illuminate\Contracts\Console\Kernel as ConsoleKernel;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Storage;
use Illuminate\Testing\PendingCommand;
use RuntimeException;
use Tests\TestCase;

class LifecyclePurgeTest extends TestCase
{
    use MedicineFixtures, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->fakePush();
        Storage::fake('local');
    }

    private function age(Model $model, ?int $createdMinutesAgo = null, ?int $lastSeenMinutesAgo = null): Model
    {
        $columns = [];
        if ($createdMinutesAgo !== null) {
            $columns['created_at'] = now()->subMinutes($createdMinutesAgo);
        }
        if ($model instanceof Device) {
            $columns['last_seen_at'] = $lastSeenMinutesAgo === null ? null : now()->subMinutes($lastSeenMinutesAgo);
        }
        $model->newQuery()->whereKey($model->getKey())->toBase()->update($columns);

        return $model->fresh();
    }

    private function days(int $days, int $minutes = 0): int
    {
        return $days * 24 * 60 + $minutes;
    }

    private function withPushToken(Device $device): Device
    {
        $device->forceFill(['push_token' => 'push-'.$device->id])->save();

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

    private function tokenCount(Device $device): int
    {
        return DB::table('personal_access_tokens')->where('tokenable_id', $device->id)->count();
    }

    private function rowCounts(): array
    {
        $counts = [];
        foreach (['parent_profiles', 'followers', 'devices', 'follower_parent_profile', 'personal_access_tokens', 'pairing_codes', 'medicines', 'dose_times', 'dose_events'] as $table) {
            $counts[$table] = DB::table($table)->count();
        }

        return $counts;
    }

    private function purge(bool $dryRun = false): PendingCommand
    {
        return $this->artisan('lifecycle:purge', $dryRun ? ['--dry-run' => true] : []);
    }

    private function pairedProfile(int $minutes): array
    {
        $profile = $this->age($this->profile(), $this->days(60));
        $parent = $this->age($this->parentDevice($profile), $this->days(60), $minutes);
        $follower = $this->age($this->linkedFollower($profile), $this->days(60), $minutes);
        $this->age($follower->follower, $this->days(60));

        return [$profile, $parent, $follower];
    }

    public function test_the_purge_is_scheduled_daily_without_a_day_long_overlap_lock(): void
    {
        $event = collect(app(Schedule::class)->events())
            ->first(fn (Event $e) => str_contains((string) $e->command, 'lifecycle:purge'));

        $this->assertNotNull($event);
        $this->assertSame('0 0 * * *', $event->expression);
        $this->assertTrue($event->withoutOverlapping);
        $this->assertSame(60, $event->expiresAt);

        $this->artisan('schedule:list')
            ->expectsOutputToContain('lifecycle:purge')
            ->expectsOutputToContain('doses:materialize')
            ->expectsOutputToContain('doses:mark-missed')
            ->expectsOutputToContain('model:prune')
            ->assertSuccessful();
    }

    public function test_liveness_uses_last_seen_then_created_at_with_a_strict_30_day_cutoff(): void
    {
        [$p1] = $this->pairedProfile($this->days(30, 1));
        [$p2] = $this->pairedProfile($this->days(30, -1));

        $p3 = $this->age($this->profile(), $this->days(60));
        $this->age($this->parentDevice($p3), $this->days(31));
        $p3Follower = $this->age($this->linkedFollower($p3), $this->days(31));
        $this->age($p3Follower->follower, $this->days(31));

        [$p4, , $p4Follower] = $this->pairedProfile($this->days(40));
        $this->age(Device::create(['role' => 'follower', 'platform' => 'android', 'follower_id' => $p4Follower->follower_id]), $this->days(60), 10);

        $this->purge()->expectsOutput('Purged 2 profiles, 2 followers, 0 devices.')->assertSuccessful();

        $this->assertNull(ParentProfile::find($p1->id));
        $this->assertNull(ParentProfile::find($p3->id));
        $this->assertNotNull(ParentProfile::find($p2->id));
        $this->assertNotNull(ParentProfile::find($p4->id));
        $this->assertSame(1, DB::table('follower_parent_profile')->where('parent_profile_id', $p2->id)->count());
        $this->assertSame(1, DB::table('follower_parent_profile')->where('parent_profile_id', $p4->id)->count());
        $this->assertSame(1, Device::where('parent_profile_id', $p2->id)->count());
        $this->assertSame(1, Device::where('parent_profile_id', $p4->id)->count());
    }

    public function test_a_profile_with_no_linked_device_counts_by_its_own_created_at(): void
    {
        $old = $this->age($this->profile(), $this->days(31));
        $young = $this->age($this->profile(), $this->days(29));

        $this->purge()->expectsOutput('Purged 1 profile, 0 followers, 0 devices.')->assertSuccessful();

        $this->assertNull(ParentProfile::find($old->id));
        $this->assertNotNull(ParentProfile::find($young->id));
    }

    public function test_an_orphan_loses_every_row_and_file_and_only_the_token_holder_is_told(): void
    {
        $profile = $this->profile();
        $holder = $this->withPushToken($this->linkedFollower($profile));
        $tokenless = $this->linkedFollower($profile);
        $parent = $this->parentDevice($profile);

        $kept = $this->createMedicine($holder, $profile);
        $trashed = $this->createMedicine($holder, $profile, ['name' => 'ب']);
        $this->asDevice($holder)->deleteJson("/api/v1/medicines/{$trashed}")->assertNoContent();
        foreach ([$kept, $trashed] as $medicineId) {
            DoseEvent::create([
                'parent_profile_id' => $profile->id,
                'medicine_id' => $medicineId,
                'scheduled_at' => now()->subDay()->startOfMinute(),
                'status' => DoseEvent::STATUS_TAKEN,
                'taken_at' => now()->subDay(),
            ]);
        }
        $this->code($parent, $profile);
        Storage::disk('local')->put("photos/{$profile->id}/x.jpg", 'jpeg');
        $other = $this->profile();
        Storage::disk('local')->put("photos/{$other->id}/keep.jpg", 'jpeg');
        $otherParent = $this->parentDevice($other);
        $this->assertGreaterThan(0, DoseTime::whereIn('medicine_id', [$kept, $trashed])->count());

        $this->travel(31)->days();
        $this->age($otherParent, null, 5);
        $this->sent = [];
        $this->purge()->expectsOutput('Purged 1 profile, 1 follower, 0 devices.')->assertSuccessful();

        $this->assertNull(ParentProfile::find($profile->id));
        $this->assertSame(0, Medicine::withTrashed()->where('parent_profile_id', $profile->id)->count());
        $this->assertSame(0, DoseTime::whereIn('medicine_id', [$kept, $trashed])->count());
        $this->assertSame(0, DoseEvent::where('parent_profile_id', $profile->id)->count());
        $this->assertSame(0, DB::table('follower_parent_profile')->where('parent_profile_id', $profile->id)->count());
        $this->assertSame(0, PairingCode::where('parent_profile_id', $profile->id)->count());
        $this->assertSame(0, Device::where('parent_profile_id', $profile->id)->count());
        $this->assertSame(["photos/{$other->id}/keep.jpg"], Storage::disk('local')->allFiles());
        $this->assertNotNull(ParentProfile::find($other->id));
        $this->assertCount(1, $this->sent);
        $this->assertSame($holder->id, $this->sent[0]['device']->id);
        $this->assertSame(['type' => 'profile_deleted', 'profile_id' => $profile->id], $this->sent[0]['signal']->toData());
        $this->assertNotNull(Device::find($holder->id));
        $this->assertNull(Device::find($tokenless->id));
    }

    public function test_a_push_failure_is_logged_and_the_profile_still_counts(): void
    {
        $profile = $this->profile();
        $this->withPushToken($this->linkedFollower($profile));
        $this->travel(31)->days();
        $this->pushThrows = new RuntimeException('fcm down');

        $this->purge()->expectsOutput('Purged 1 profile, 0 followers, 0 devices.')->assertSuccessful();

        $this->assertNull(ParentProfile::find($profile->id));
    }

    public function test_only_stale_tokenless_followers_are_purged_and_live_profiles_stay(): void
    {
        $live = $this->profile();
        $this->age($this->parentDevice($live), $this->days(60), 5);

        $a = $this->age($this->linkedFollower($live), $this->days(60), $this->days(31));
        $this->asDevice($a);
        $b = $this->age($this->withPushToken($this->linkedFollower($live)), $this->days(60), $this->days(31));
        $c = $this->age($this->linkedFollower($live), $this->days(60), $this->days(1));
        $this->assertSame(1, $this->tokenCount($a));

        $this->purge()->expectsOutput('Purged 0 profiles, 1 follower, 0 devices.')->assertSuccessful();

        $this->assertNull(Device::find($a->id));
        $this->assertNull(Follower::find($a->follower_id));
        $this->assertSame(0, $this->tokenCount($a));
        $this->assertSame(0, DB::table('follower_parent_profile')->where('follower_id', $a->follower_id)->count());
        $this->assertNotNull(Device::find($b->id));
        $this->assertNotNull(Device::find($c->id));
        $this->assertNotNull(ParentProfile::find($live->id));
        $this->assertSame(2, DB::table('follower_parent_profile')->where('parent_profile_id', $live->id)->count());
    }

    public function test_a_follower_with_no_device_counts_by_its_own_created_at(): void
    {
        $old = $this->age(Follower::create(), $this->days(31));
        $young = $this->age(Follower::create(), $this->days(29));

        $this->purge()->expectsOutput('Purged 0 profiles, 1 follower, 0 devices.')->assertSuccessful();

        $this->assertNull(Follower::find($old->id));
        $this->assertNotNull(Follower::find($young->id));
    }

    public function test_only_stale_detached_parent_devices_are_purged(): void
    {
        $stale = $this->age($this->parentDevice(), $this->days(60), $this->days(31));
        $this->asDevice($stale);
        $code = $this->code($stale);
        $fresh = $this->age($this->parentDevice(), $this->days(60), $this->days(29));

        $profile = $this->profile();
        $paired = $this->age($this->parentDevice($profile), $this->days(60), $this->days(31));
        $this->age($this->linkedFollower($profile), $this->days(60), 10);

        $this->purge()->expectsOutput('Purged 0 profiles, 0 followers, 1 device.')->assertSuccessful();

        $this->assertNull(Device::find($stale->id));
        $this->assertSame(0, $this->tokenCount($stale));
        $this->assertNull(PairingCode::find($code->id));
        $this->assertNotNull(Device::find($fresh->id));
        $this->assertNotNull(Device::find($paired->id));
        $this->assertNotNull(ParentProfile::find($profile->id));
    }

    public function test_the_profile_is_purged_before_its_sole_stale_follower(): void
    {
        [$profile, $parent, $follower] = $this->pairedProfile($this->days(31));

        $this->purge()->expectsOutput('Purged 1 profile, 1 follower, 0 devices.')->assertSuccessful();

        $this->assertNull(ParentProfile::find($profile->id));
        $this->assertNull(Follower::find($follower->follower_id));
        $this->assertNull(Device::find($follower->id));
        $this->assertNull(Device::find($parent->id)?->parent_profile_id);
        $this->assertNotNull(Device::find($parent->id));
    }

    public function test_a_dry_run_reports_the_same_counts_and_changes_nothing(): void
    {
        [$profile] = $this->pairedProfile($this->days(31));
        Storage::disk('local')->put("photos/{$profile->id}/x.jpg", 'jpeg');
        $this->age(Follower::create(), $this->days(31));
        $this->age($this->parentDevice(), $this->days(60), $this->days(31));
        $counts = $this->rowCounts();

        $this->purge(true)->expectsOutput('Dry run: would purge 1 profile, 2 followers, 1 device.')->assertSuccessful();

        $this->assertSame($counts, $this->rowCounts());
        $this->assertTrue(Storage::disk('local')->exists("photos/{$profile->id}/x.jpg"));
        $this->assertSame([], $this->sent);

        $this->purge()->expectsOutput('Purged 1 profile, 2 followers, 1 device.')->assertSuccessful();
        $this->assertFalse(Storage::disk('local')->exists("photos/{$profile->id}"));
    }

    public function test_the_re_check_locks_the_linked_devices_before_reading_liveness(): void
    {
        [$profile, $parent, $follower] = $this->pairedProfile($this->days(31));
        $this->withPushToken($follower);
        DB::enableQueryLog();

        $this->purge()->expectsOutput('Purged 1 profile, 0 followers, 0 devices.')->assertSuccessful();

        $queries = collect(DB::getQueryLog())->pluck('query')->values();
        $lock = $queries->search(fn (string $q) => str_starts_with($q, 'select "id" from "devices"') && str_contains($q, '"follower_parent_profile"'));
        $recheck = $queries->search(fn (string $q) => str_starts_with($q, 'select * from "parent_profiles"') && str_contains($q, '"parent_profiles"."id" = ?'));
        $this->assertIsInt($lock);
        $this->assertIsInt($recheck);
        $this->assertLessThan($recheck, $lock);
        $this->assertNull(ParentProfile::find($profile->id));
    }

    public function test_a_failing_item_is_logged_and_skipped_and_the_command_fails(): void
    {
        Log::spy();
        [$failing, , $failingFollower] = $this->pairedProfile($this->days(31));
        $failingFollower = $this->withPushToken($failingFollower);
        $medicineId = $this->createMedicine($failingFollower, $failing);
        Storage::disk('local')->put("photos/{$failing->id}/x.jpg", 'jpeg');
        [$other, , $otherFollower] = $this->pairedProfile($this->days(31));
        $otherFollower = $this->withPushToken($otherFollower);
        $stale = $this->age($this->parentDevice(), $this->days(60), $this->days(31));
        DB::statement("CREATE TRIGGER abort_profile_delete BEFORE DELETE ON parent_profiles WHEN OLD.id = '{$failing->id}' BEGIN SELECT RAISE(ABORT, 'boom'); END");
        $doseTimes = DoseTime::where('medicine_id', $medicineId)->count();
        $this->assertGreaterThan(0, $doseTimes);
        $this->age($failingFollower, null, $this->days(31));
        $this->age($otherFollower, null, $this->days(31));
        $this->withDefer();
        $this->app->make(ConsoleKernel::class)->rerouteSymfonyCommandEvents();
        $this->sent = [];

        $this->purge()->expectsOutput('Purged 1 profile, 0 followers, 1 device.')->assertFailed();

        $this->assertNotNull(ParentProfile::find($failing->id));
        $this->assertSame(1, Device::where('parent_profile_id', $failing->id)->count());
        $this->assertSame(1, DB::table('follower_parent_profile')->where('parent_profile_id', $failing->id)->count());
        $this->assertNotNull(Medicine::find($medicineId));
        $this->assertSame($doseTimes, DoseTime::where('medicine_id', $medicineId)->count());
        $this->assertTrue(Storage::disk('local')->exists("photos/{$failing->id}/x.jpg"));
        $this->assertNull(ParentProfile::find($other->id));
        $this->assertNull(Device::find($stale->id));
        Log::shouldHaveReceived('error')->withArgs(fn (string $message, array $context) => $context['parent_profile_id'] === $failing->id && is_string($context['exception']))->once();
        $this->assertCount(1, $this->sent);
        $this->assertSame($otherFollower->id, $this->sent[0]['device']->id);
        $this->assertSame(['type' => 'profile_deleted', 'profile_id' => $other->id], $this->sent[0]['signal']->toData());
    }
}
