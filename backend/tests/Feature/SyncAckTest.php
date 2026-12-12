<?php

namespace Tests\Feature;

use App\Models\Device;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Tests\TestCase;

class SyncAckTest extends TestCase
{
    use MedicineFixtures, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->fakePush();
    }

    public function test_ack_records_the_version_and_time(): void
    {
        $this->travelTo(Carbon::parse('2026-12-06T10:00:00Z'));
        $profile = $this->profile(version: 5);
        $parent = $this->parentDevice($profile);

        $this->asDevice($parent)->postJson('/api/v1/parent/sync-ack', ['version' => 5])->assertNoContent();

        $device = Device::find($parent->id);
        $this->assertSame(5, $device->synced_version);
        $this->assertSame('2026-12-06T10:00:00Z', $device->synced_at->toIso8601ZuluString());
    }

    public function test_a_version_above_the_profile_is_refused_and_values_are_kept(): void
    {
        $this->travelTo(Carbon::parse('2026-12-06T10:00:00Z'));
        $profile = $this->profile(version: 5);
        $parent = $this->parentDevice($profile);
        $this->asDevice($parent)->postJson('/api/v1/parent/sync-ack', ['version' => 5])->assertNoContent();

        $this->travel(5)->minutes();
        $this->asDevice($parent)->postJson('/api/v1/parent/sync-ack', ['version' => 9])
            ->assertUnprocessable()
            ->assertJsonPath('error.code', 'validation_failed')
            ->assertJsonValidationErrors(['version'], 'error.fields');

        $device = Device::find($parent->id);
        $this->assertSame(5, $device->synced_version);
        $this->assertSame('2026-12-06T10:00:00Z', $device->synced_at->toIso8601ZuluString());
    }

    public function test_an_older_or_repeated_ack_changes_nothing(): void
    {
        $this->travelTo(Carbon::parse('2026-12-06T10:00:00Z'));
        $profile = $this->profile(version: 5);
        $parent = $this->parentDevice($profile);
        $this->asDevice($parent)->postJson('/api/v1/parent/sync-ack', ['version' => 5])->assertNoContent();

        $this->travel(5)->minutes();
        foreach ([5, 3] as $version) {
            $this->asDevice($parent)->postJson('/api/v1/parent/sync-ack', ['version' => $version])->assertNoContent();
        }

        $device = Device::find($parent->id);
        $this->assertSame(5, $device->synced_version);
        $this->assertSame('2026-12-06T10:00:00Z', $device->synced_at->toIso8601ZuluString());
    }

    public function test_body_rules(): void
    {
        $parent = $this->parentDevice($this->profile());

        foreach ([[], ['version' => -1], ['version' => 'x']] as $body) {
            $this->asDevice($parent)->postJson('/api/v1/parent/sync-ack', $body)
                ->assertUnprocessable()->assertJsonValidationErrors(['version'], 'error.fields');
        }
    }

    public function test_unpaired_parent_gets_404_and_followers_403(): void
    {
        $profile = $this->profile(version: 2);

        $this->asDevice($this->parentDevice())->postJson('/api/v1/parent/sync-ack', ['version' => 0])
            ->assertNotFound()->assertJsonPath('error.code', 'not_found');
        $this->asDevice($this->linkedFollower($profile))->postJson('/api/v1/parent/sync-ack', ['version' => 1])
            ->assertForbidden()->assertJsonPath('error.code', 'forbidden');
    }
}
