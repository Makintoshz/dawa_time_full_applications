<?php

namespace Tests\Feature;

use App\Models\Medicine;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class MedicineAccessTest extends TestCase
{
    use MedicineFixtures, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->fakePush();
    }

    public function test_unlinked_follower_gets_404_on_every_route(): void
    {
        $profile = $this->profile();
        $id = $this->createMedicine($this->linkedFollower($profile), $profile);
        $stranger = $this->linkedFollower();

        $this->asDevice($stranger)->getJson("/api/v1/parent-profiles/{$profile->id}/medicines")
            ->assertNotFound()->assertJsonPath('error.code', 'not_found');
        $this->asDevice($stranger)->getJson("/api/v1/medicines/{$id}")
            ->assertNotFound()->assertJsonPath('error.code', 'not_found');
        $this->asDevice($stranger)->putJson("/api/v1/medicines/{$id}", $this->medicineBody(['name' => 'x']))
            ->assertNotFound()->assertJsonPath('error.code', 'not_found');
        $this->asDevice($stranger)->putJson("/api/v1/medicines/{$id}", [])
            ->assertNotFound()->assertJsonPath('error.code', 'not_found');
        $this->asDevice($stranger)->postJson("/api/v1/parent-profiles/{$profile->id}/medicines", $this->medicineBody())
            ->assertNotFound()->assertJsonPath('error.code', 'not_found');

        $this->assertSame('دواء الضغط', Medicine::sole()->name);
        $this->assertSame(1, $profile->fresh()->sync_version);
    }

    public function test_unknown_ids_get_404(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $unknown = '01JUNKNOWNMEDICINE00000000';

        $this->asDevice($follower)->getJson("/api/v1/medicines/{$unknown}")
            ->assertNotFound()->assertJsonPath('error.code', 'not_found');
        $this->asDevice($follower)->putJson("/api/v1/medicines/{$unknown}", $this->medicineBody())
            ->assertNotFound()->assertJsonPath('error.code', 'not_found');
        $this->asDevice($follower)->getJson('/api/v1/parent-profiles/01JUNKNOWNPROFILE000000000/medicines')
            ->assertNotFound()->assertJsonPath('error.code', 'not_found');
    }

    public function test_parent_device_cannot_write_but_reads_its_own(): void
    {
        $profile = $this->profile();
        $id = $this->createMedicine($this->linkedFollower($profile), $profile);
        $parent = $this->parentDevice($profile);

        $this->asDevice($parent)->postJson("/api/v1/parent-profiles/{$profile->id}/medicines", $this->medicineBody())
            ->assertForbidden()->assertJsonPath('error.code', 'forbidden');
        $this->asDevice($parent)->putJson("/api/v1/medicines/{$id}", $this->medicineBody(['name' => 'x']))
            ->assertForbidden()->assertJsonPath('error.code', 'forbidden');

        $this->asDevice($parent)->getJson("/api/v1/medicines/{$id}")->assertOk();
        $this->assertSame('دواء الضغط', Medicine::sole()->name);
    }

    public function test_routes_require_a_token(): void
    {
        $profile = $this->profile();

        $this->getJson("/api/v1/parent-profiles/{$profile->id}/medicines")->assertUnauthorized();
        $this->getJson('/api/v1/parent/snapshot')->assertUnauthorized();
        $this->postJson('/api/v1/parent/sync-ack', ['version' => 0])->assertUnauthorized();
    }
}
