<?php

namespace Tests\Feature;

use App\Models\Device;
use App\Models\Follower;
use App\Models\ParentProfile;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class ParentProfileAccessTest extends TestCase
{
    use RefreshDatabase;

    private function follower(): Device
    {
        return Device::create(['role' => 'follower', 'platform' => 'ios', 'follower_id' => Follower::create()->id]);
    }

    private function profile(string $name): ParentProfile
    {
        return ParentProfile::create(['display_name' => $name, 'timezone' => 'Asia/Riyadh', 'sync_version' => 3]);
    }

    public function test_linked_follower_and_own_parent_device_can_read_the_profile(): void
    {
        $profile = $this->profile('الوالدة');
        $follower = $this->follower();
        $follower->follower->parentProfiles()->attach($profile->id);
        $parent = Device::create(['role' => 'parent', 'platform' => 'android', 'parent_profile_id' => $profile->id]);

        $expected = ['id' => $profile->id, 'display_name' => 'الوالدة', 'timezone' => 'Asia/Riyadh', 'sync_version' => 3];
        $this->asDevice($follower)->getJson("/api/v1/parent-profiles/{$profile->id}")->assertOk()->assertExactJson($expected);
        $this->asDevice($parent)->getJson("/api/v1/parent-profiles/{$profile->id}")->assertOk()->assertExactJson($expected);
    }

    public function test_unlinked_devices_and_unknown_ids_get_404(): void
    {
        $profile = $this->profile('الوالدة');
        $other = $this->profile('الوالد');
        $parent = Device::create(['role' => 'parent', 'platform' => 'android', 'parent_profile_id' => $other->id]);
        $unattached = Device::create(['role' => 'parent', 'platform' => 'android']);

        $this->asDevice($this->follower())->getJson("/api/v1/parent-profiles/{$profile->id}")
            ->assertNotFound()->assertJsonPath('error.code', 'not_found');
        $this->asDevice($parent)->getJson("/api/v1/parent-profiles/{$profile->id}")
            ->assertNotFound()->assertJsonPath('error.code', 'not_found');
        $this->asDevice($unattached)->getJson("/api/v1/parent-profiles/{$profile->id}")
            ->assertNotFound()->assertJsonPath('error.code', 'not_found');
        $this->asDevice($this->follower())->getJson('/api/v1/parent-profiles/01JUNKNOWNPROFILE000000000')
            ->assertNotFound()->assertJsonPath('error.code', 'not_found');
    }

    public function test_follower_lists_linked_parents_in_link_order(): void
    {
        $follower = $this->follower();
        $this->asDevice($follower)->getJson('/api/v1/parent-profiles')->assertOk()->assertExactJson(['data' => []]);

        $second = $this->profile('الوالد');
        $first = $this->profile('الوالدة');
        $follower->follower->parentProfiles()->attach($first->id);
        $this->travel(1)->minutes();
        $follower->follower->parentProfiles()->attach($second->id);
        $this->follower()->follower->parentProfiles()->attach($this->profile('غريب')->id);

        $this->asDevice($follower)->getJson('/api/v1/parent-profiles')
            ->assertOk()
            ->assertExactJson(['data' => [
                ['id' => $first->id, 'display_name' => 'الوالدة', 'today' => ['taken' => 0, 'total' => 0, 'worst' => null]],
                ['id' => $second->id, 'display_name' => 'الوالد', 'today' => ['taken' => 0, 'total' => 0, 'worst' => null]],
            ]]);
    }
}
