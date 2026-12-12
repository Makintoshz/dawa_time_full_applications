<?php

namespace Tests\Feature;

use App\Actions\Medicines\RaiseSyncVersionAction;
use App\Models\Device;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use RuntimeException;
use Tests\TestCase;

class MedicineSyncVersionTest extends TestCase
{
    use MedicineFixtures, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->fakePush();
    }

    public function test_create_and_edit_raise_the_version_and_record_the_change_time(): void
    {
        $profile = $this->profile(version: 3);
        $follower = $this->linkedFollower($profile);

        $this->travelTo(Carbon::parse('2026-12-06T08:00:00Z'));
        $id = $this->createMedicine($follower, $profile);
        $this->assertSame(4, $profile->fresh()->sync_version);

        $this->travelTo(Carbon::parse('2026-12-06T09:30:00Z'));
        $this->asDevice($follower)->putJson("/api/v1/medicines/{$id}", $this->medicineBody(['dose_times' => ['08:00', '21:00']]))
            ->assertOk();

        $fresh = $profile->fresh();
        $this->assertSame(5, $fresh->sync_version);
        $this->assertSame('2026-12-06T09:30:00Z', $fresh->sync_version_changed_at->toIso8601ZuluString());
    }

    public function test_rollback_leaves_the_version_unchanged(): void
    {
        $profile = $this->profile(version: 3);

        try {
            DB::transaction(function () use ($profile) {
                app(RaiseSyncVersionAction::class)->execute($profile);
                throw new RuntimeException('boom');
            });
        } catch (RuntimeException) {
        }

        $fresh = $profile->fresh();
        $this->assertSame(3, $fresh->sync_version);
        $this->assertNull($fresh->sync_version_changed_at);
        $this->assertSame([], $this->sent);
    }

    public function test_save_pushes_one_sync_signal_to_the_parent_device_only(): void
    {
        $profile = $this->profile(version: 4);
        $follower = $this->linkedFollower($profile);
        $this->linkedFollower($profile);
        $parent = $this->parentDevice($profile);
        $this->parentDevice($this->profile());

        $this->createMedicine($follower, $profile);

        $this->assertCount(1, $this->sent);
        $this->assertSame($parent->id, $this->sent[0]['device']->id);
        $this->assertSame(
            ['type' => 'sync', 'profile_id' => $profile->id, 'v' => '5'],
            $this->sent[0]['signal']->toData(),
        );
    }

    public function test_a_failing_push_never_fails_the_save_and_logs_ids_only(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $parent = $this->parentDevice($profile);
        $this->pushThrows = new RuntimeException('fcm down token=abc');

        Log::spy();

        $this->asDevice($follower)
            ->postJson("/api/v1/parent-profiles/{$profile->id}/medicines", $this->medicineBody())
            ->assertCreated();

        $this->assertSame(1, $profile->fresh()->sync_version);
        Log::shouldHaveReceived('warning')->once()->withArgs(function (string $message, array $context) use ($parent) {
            return $message === 'push failed: sync signal'
                && $context === ['device_id' => $parent->id, 'exception' => RuntimeException::class];
        });
    }

    public function test_okr3_latency_is_computable_after_a_save_and_ack(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $parent = $this->parentDevice($profile);

        $this->travelTo(Carbon::parse('2026-12-06T08:00:00Z'));
        $this->createMedicine($follower, $profile);

        $this->travelTo(Carbon::parse('2026-12-06T08:00:42Z'));
        $this->asDevice($parent)->postJson('/api/v1/parent/sync-ack', ['version' => 1])->assertNoContent();

        $device = Device::find($parent->id);
        $changedAt = $profile->fresh()->sync_version_changed_at;
        $this->assertSame($profile->fresh()->sync_version, $device->synced_version);
        $this->assertSame(42, (int) $changedAt->diffInSeconds($device->synced_at));
    }

    public function test_two_saves_one_second_apart_end_at_the_later_version(): void
    {
        $profile = $this->profile();
        $a = $this->linkedFollower($profile);
        $b = $this->linkedFollower($profile);
        $parent = $this->parentDevice($profile);

        $id = $this->createMedicine($a, $profile);
        $this->travel(1)->seconds();
        $this->asDevice($b)->putJson("/api/v1/medicines/{$id}", $this->medicineBody(['dose' => 'حبتين']))->assertOk();

        $snapshot = $this->asDevice($parent)->getJson('/api/v1/parent/snapshot')->assertOk()->json();
        $this->assertSame(2, $snapshot['sync_version']);
        $this->assertSame('حبتين', $snapshot['medicines'][0]['dose']);
        $this->assertSame(['1', '2'], array_map(fn ($s) => $s['signal']->toData()['v'], $this->sent));
    }
}
