<?php

namespace Tests\Feature;

use App\Models\Device;
use App\Models\Follower;
use App\Models\ParentProfile;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Tests\TestCase;

class ParentProfileUnlinkTest extends TestCase
{
    use RefreshDatabase;

    private function follower(): Device
    {
        return Device::create(['role' => 'follower', 'platform' => 'ios', 'follower_id' => Follower::create()->id]);
    }

    public function test_unlink_removes_only_the_callers_link_and_keeps_the_profile(): void
    {
        $parent = Device::create(['role' => 'parent', 'platform' => 'android']);
        $profile = ParentProfile::create(['display_name' => 'الوالدة', 'timezone' => 'Asia/Riyadh', 'sync_version' => 7]);
        $parent->forceFill(['parent_profile_id' => $profile->id])->save();
        $other = ParentProfile::create(['display_name' => 'الوالد']);
        $f = $this->follower();
        $g = $this->follower();
        $f->follower->parentProfiles()->attach([$profile->id, $other->id]);
        $g->follower->parentProfiles()->attach($profile->id);

        $this->asDevice($f)->deleteJson("/api/v1/parent-profiles/{$profile->id}/follow")->assertNoContent();

        $this->assertFalse($f->follower->parentProfiles()->whereKey($profile->id)->exists());
        $this->assertTrue($f->follower->parentProfiles()->whereKey($other->id)->exists());
        $this->assertTrue($g->follower->parentProfiles()->whereKey($profile->id)->exists());
        $this->assertSame($profile->id, $parent->fresh()->parent_profile_id);
        $this->asDevice($f)->getJson('/api/v1/parent-profiles')->assertJsonCount(1, 'data');

        $this->asDevice($g)->deleteJson("/api/v1/parent-profiles/{$profile->id}/follow")->assertNoContent();

        $fresh = $profile->fresh();
        $this->assertNotNull($fresh);
        $this->assertSame('الوالدة', $fresh->display_name);
        $this->assertSame(7, $fresh->sync_version);
        $this->assertSame(0, $fresh->followers()->count());
        $this->assertSame(1, DB::table('follower_parent_profile')->count());
        $this->assertSame($profile->id, $parent->fresh()->parent_profile_id);
    }

    public function test_unlink_of_an_unfollowed_or_unknown_profile_answers_404(): void
    {
        $profile = ParentProfile::create(['display_name' => 'الوالدة']);
        $g = $this->follower();
        $g->follower->parentProfiles()->attach($profile->id);
        $f = $this->follower();

        $this->asDevice($f)->deleteJson("/api/v1/parent-profiles/{$profile->id}/follow")
            ->assertNotFound()->assertJsonPath('error.code', 'not_found');
        $this->asDevice($f)->deleteJson('/api/v1/parent-profiles/01JUNKNOWNPROFILE000000000/follow')
            ->assertNotFound()->assertJsonPath('error.code', 'not_found');

        $this->assertSame(1, DB::table('follower_parent_profile')->count());
    }

    public function test_a_parent_device_gets_403_and_an_anonymous_call_401(): void
    {
        $parent = Device::create(['role' => 'parent', 'platform' => 'android']);
        $profile = ParentProfile::create(['display_name' => 'الوالدة']);
        $parent->forceFill(['parent_profile_id' => $profile->id])->save();

        $this->asDevice($parent)->deleteJson("/api/v1/parent-profiles/{$profile->id}/follow")->assertForbidden();

        $this->app['auth']->forgetGuards();
        $this->withToken('')->deleteJson("/api/v1/parent-profiles/{$profile->id}/follow")->assertUnauthorized();
        $this->assertNotNull($profile->fresh());
    }
}
