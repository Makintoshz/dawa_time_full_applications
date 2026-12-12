<?php

namespace Tests\Feature;

use App\Models\Medicine;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class MedicinePauseTest extends TestCase
{
    use MedicineFixtures, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->fakePush();
    }

    public function test_pause_then_resume_raises_the_version_and_pushes_once_each(): void
    {
        $profile = $this->profile(version: 4);
        $follower = $this->linkedFollower($profile);
        $parent = $this->parentDevice($profile);
        $id = $this->createMedicine($follower, $profile);
        $this->assertSame(5, $profile->fresh()->sync_version);
        $this->sent = [];

        $this->asDevice($follower)->postJson("/api/v1/medicines/{$id}/pause")
            ->assertOk()
            ->assertJsonPath('data.id', $id)
            ->assertJsonPath('data.paused', true)
            ->assertJsonPath('data.dose_times', ['08:00', '20:00']);
        $this->assertSame(6, $profile->fresh()->sync_version);
        $this->assertNotNull(Medicine::find($id)->paused_at);
        $this->asDevice($follower)->getJson("/api/v1/parent-profiles/{$profile->id}/medicines")
            ->assertOk()->assertJsonCount(1, 'data')->assertJsonPath('data.0.paused', true);

        $this->asDevice($follower)->postJson("/api/v1/medicines/{$id}/resume")
            ->assertOk()
            ->assertJsonPath('data.paused', false);
        $this->assertSame(7, $profile->fresh()->sync_version);
        $this->assertNull(Medicine::find($id)->paused_at);
        $this->asDevice($follower)->getJson("/api/v1/parent-profiles/{$profile->id}/medicines")
            ->assertOk()->assertJsonCount(1, 'data')->assertJsonPath('data.0.paused', false);

        $this->assertCount(2, $this->sent);
        $this->assertSame($parent->id, $this->sent[0]['device']->id);
        $this->assertSame(['type' => 'sync', 'profile_id' => $profile->id, 'v' => '6'], $this->sent[0]['signal']->toData());
        $this->assertSame(['type' => 'sync', 'profile_id' => $profile->id, 'v' => '7'], $this->sent[1]['signal']->toData());
    }

    public function test_resuming_an_active_medicine_changes_nothing_and_pushes_nothing(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $this->parentDevice($profile);
        $id = $this->createMedicine($follower, $profile);
        $version = $profile->fresh()->sync_version;
        $this->sent = [];

        $this->asDevice($follower)->postJson("/api/v1/medicines/{$id}/resume")
            ->assertOk()->assertJsonPath('data.paused', false);

        $this->assertSame($version, $profile->fresh()->sync_version);
        $this->assertNull(Medicine::find($id)->paused_at);
        $this->assertSame([], $this->sent);
    }

    public function test_pausing_a_paused_medicine_changes_nothing_and_pushes_nothing(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $this->parentDevice($profile);
        $id = $this->createMedicine($follower, $profile);
        $this->asDevice($follower)->postJson("/api/v1/medicines/{$id}/pause")->assertOk();
        $version = $profile->fresh()->sync_version;
        $pausedAt = Medicine::find($id)->paused_at;
        $this->sent = [];
        $this->travel(5)->minutes();

        $this->asDevice($follower)->postJson("/api/v1/medicines/{$id}/pause")
            ->assertOk()->assertJsonPath('data.paused', true);

        $this->assertSame($version, $profile->fresh()->sync_version);
        $this->assertEquals($pausedAt, Medicine::find($id)->paused_at);
        $this->assertSame([], $this->sent);
    }

    public function test_an_edit_keeps_a_paused_medicine_paused(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $id = $this->createMedicine($follower, $profile);
        $this->asDevice($follower)->postJson("/api/v1/medicines/{$id}/pause")->assertOk();

        $this->asDevice($follower)->putJson("/api/v1/medicines/{$id}", $this->medicineBody(['dose' => 'حبتين']))
            ->assertOk()->assertJsonPath('data.paused', true);
    }

    public function test_parent_device_gets_403_and_unlinked_follower_404(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $id = $this->createMedicine($follower, $profile);
        $version = $profile->fresh()->sync_version;
        $parent = $this->parentDevice($profile);
        $stranger = $this->linkedFollower();

        foreach (['pause', 'resume'] as $action) {
            $this->asDevice($parent)->postJson("/api/v1/medicines/{$id}/{$action}")
                ->assertForbidden()->assertJsonPath('error.code', 'forbidden');
            $this->asDevice($stranger)->postJson("/api/v1/medicines/{$id}/{$action}")
                ->assertNotFound()->assertJsonPath('error.code', 'not_found');
        }
        $this->asDevice($follower)->postJson('/api/v1/medicines/01jzzzzzzzzzzzzzzzzzzzzzzz/pause')->assertNotFound();

        $this->assertNull(Medicine::find($id)->paused_at);
        $this->assertSame($version, $profile->fresh()->sync_version);
    }
}
