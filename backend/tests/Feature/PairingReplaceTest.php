<?php

namespace Tests\Feature;

use App\Models\Device;
use App\Models\Follower;
use App\Models\PairingCode;
use App\Models\ParentProfile;
use App\Services\Push\FcmClient;
use App\Services\Push\FcmResult;
use App\Services\Push\PushSignal;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Testing\TestResponse;
use RuntimeException;
use Tests\TestCase;

class PairingReplaceTest extends TestCase
{
    use RefreshDatabase;

    private array $sent = [];

    private bool $pushThrows = false;

    protected function setUp(): void
    {
        parent::setUp();

        $this->withoutDefer();
        $test = $this;
        $this->app->instance(FcmClient::class, new class($test) extends FcmClient
        {
            public function __construct(private readonly PairingReplaceTest $test) {}

            public function send(Device $device, PushSignal $signal): FcmResult
            {
                return $this->test->recordPush($device, $signal);
            }
        });
    }

    public function recordPush(Device $device, PushSignal $signal): FcmResult
    {
        $this->sent[] = ['device' => $device, 'signal' => $signal];
        if ($this->pushThrows) {
            throw new RuntimeException('fcm down');
        }

        return FcmResult::Sent;
    }

    private function parentDevice(): Device
    {
        return Device::create(['role' => 'parent', 'platform' => 'android', 'timezone' => 'Europe/Berlin']);
    }

    private function follower(): Device
    {
        return Device::create(['role' => 'follower', 'platform' => 'ios', 'follower_id' => Follower::create()->id]);
    }

    private function profileWith(Device $parent, Device ...$followers): ParentProfile
    {
        $profile = ParentProfile::create(['display_name' => 'الوالدة', 'timezone' => 'Asia/Riyadh', 'sync_version' => 7]);
        $parent->forceFill(['parent_profile_id' => $profile->id])->save();
        foreach ($followers as $follower) {
            $follower->follower->parentProfiles()->attach($profile->id);
        }

        return $profile;
    }

    private function issue(Device $parent): array
    {
        return $this->asDevice($parent)->postJson('/api/v1/pairing/codes')->assertCreated()->json();
    }

    private function replace(Device $follower, string $code, string $profileId): TestResponse
    {
        return $this->asDevice($follower)->postJson('/api/v1/pairing/claim', [
            'code' => $code, 'intent' => 'replace_device', 'parent_profile_id' => $profileId,
        ]);
    }

    public function test_replace_attaches_the_new_device_and_consumes_the_code(): void
    {
        $old = $this->parentDevice();
        $follower = $this->follower();
        $profile = $this->profileWith($old, $follower);
        $new = $this->parentDevice();
        ['id' => $id, 'code' => $code] = $this->issue($new);

        $this->replace($follower, $code, $profile->id)
            ->assertOk()
            ->assertExactJson(['parent_profile' => ['id' => $profile->id, 'display_name' => 'الوالدة']]);

        $this->assertSame($profile->id, $new->fresh()->parent_profile_id);
        $row = PairingCode::findOrFail($id);
        $this->assertNotNull($row->consumed_at);
        $this->assertSame($profile->id, $row->parent_profile_id);
        $this->assertSame(1, Device::where('parent_profile_id', $profile->id)->count());
    }

    public function test_parent_profile_id_is_required_and_bounded_for_replace(): void
    {
        $new = $this->parentDevice();
        ['code' => $code] = $this->issue($new);
        $follower = $this->follower();

        $this->asDevice($follower)->postJson('/api/v1/pairing/claim', ['code' => $code, 'intent' => 'replace_device'])
            ->assertStatus(422)
            ->assertJsonPath('error.code', 'validation_failed')
            ->assertJsonStructure(['error' => ['fields' => ['parent_profile_id']]]);

        $this->replace($follower, $code, str_repeat('A', 27))
            ->assertStatus(422)->assertJsonStructure(['error' => ['fields' => ['parent_profile_id']]]);

        $this->assertNull(PairingCode::sole()->consumed_at);
    }

    public function test_replace_of_an_unfollowed_or_unknown_profile_answers_404_and_changes_nothing(): void
    {
        $old = $this->parentDevice();
        $other = $this->follower();
        $profile = $this->profileWith($old, $other);
        $old->createToken('device');
        $follower = $this->follower();
        $new = $this->parentDevice();
        ['id' => $id, 'code' => $code] = $this->issue($new);

        foreach ([$profile->id, '01JUNKNOWNPROFILE000000000'] as $target) {
            $this->replace($follower, $code, $target)
                ->assertNotFound()
                ->assertJsonPath('error.code', 'not_found');
        }

        $this->assertNull(PairingCode::findOrFail($id)->consumed_at);
        $this->assertNull($new->fresh()->parent_profile_id);
        $this->assertSame($profile->id, $old->fresh()->parent_profile_id);
        $this->assertSame(1, $old->tokens()->count());
        $this->assertFalse($follower->follower->parentProfiles()->exists());
        $this->assertSame([], $this->sent);
    }

    public function test_replace_with_an_attached_device_code_answers_409_and_keeps_the_code(): void
    {
        $old = $this->parentDevice();
        $follower = $this->follower();
        $profile = $this->profileWith($old, $follower);
        $otherAttached = $this->parentDevice();
        $this->profileWith($otherAttached);
        ['id' => $id, 'code' => $code] = $this->issue($otherAttached);

        $this->replace($follower, $code, $profile->id)
            ->assertStatus(409)
            ->assertJsonPath('error.code', 'pairing_intent_mismatch');

        $this->assertNull(PairingCode::findOrFail($id)->consumed_at);
        $this->assertSame($profile->id, $old->fresh()->parent_profile_id);
        $this->assertSame([], $this->sent);
    }

    public function test_the_old_device_is_detached_and_its_tokens_and_codes_revoked(): void
    {
        $old = $this->parentDevice();
        $follower = $this->follower();
        $profile = $this->profileWith($old, $follower);
        ['code' => $oldCode] = $this->issue($old);
        $this->asDevice($old)->getJson('/api/v1/devices/me')->assertOk();
        $new = $this->parentDevice();
        ['code' => $code] = $this->issue($new);

        $this->replace($follower, $code, $profile->id)->assertOk();

        $old->refresh();
        $this->assertNull($old->parent_profile_id);
        $this->assertSame(0, $old->tokens()->count());
        $this->assertSame(0, PairingCode::where('device_id', $old->id)->usable()->count());
        $this->asDevice($old)->getJson('/api/v1/devices/me')
            ->assertUnauthorized()
            ->assertJsonPath('error.code', 'unauthenticated');

        $this->asDevice($this->follower())->postJson('/api/v1/pairing/claim', ['code' => $oldCode, 'intent' => 'join'])
            ->assertStatus(410);

        $this->assertNotNull(Device::find($old->id));
    }

    public function test_replace_pushes_paired_to_the_new_and_the_old_device(): void
    {
        $old = $this->parentDevice();
        $follower = $this->follower();
        $profile = $this->profileWith($old, $follower);
        $new = $this->parentDevice();
        ['code' => $code] = $this->issue($new);

        $this->replace($follower, $code, $profile->id)->assertOk();

        $this->assertCount(2, $this->sent);
        $this->assertEqualsCanonicalizing([$new->id, $old->id], array_map(fn ($s) => $s['device']->id, $this->sent));
        foreach ($this->sent as $sent) {
            $this->assertSame(['type' => 'paired', 'profile_id' => $profile->id], $sent['signal']->toData());
        }
    }

    public function test_a_failing_push_never_fails_the_replace(): void
    {
        $this->pushThrows = true;
        $old = $this->parentDevice();
        $follower = $this->follower();
        $profile = $this->profileWith($old, $follower);
        $new = $this->parentDevice();
        ['code' => $code] = $this->issue($new);

        $this->replace($follower, $code, $profile->id)->assertOk();

        $this->assertCount(2, $this->sent);
        $this->assertSame($profile->id, $new->fresh()->parent_profile_id);
    }

    public function test_profile_data_and_every_link_survive_the_replace(): void
    {
        $old = $this->parentDevice();
        $f = $this->follower();
        $g = $this->follower();
        $profile = $this->profileWith($old, $f, $g);
        $new = $this->parentDevice();
        ['code' => $code] = $this->issue($new);

        $this->replace($f, $code, $profile->id)->assertOk();

        $h = $this->follower();
        ['code' => $next] = $this->issue($new);
        $this->asDevice($h)->postJson('/api/v1/pairing/claim', ['code' => $next, 'intent' => 'join'])
            ->assertOk()->assertJsonPath('parent_profile.id', $profile->id);

        $fresh = $profile->fresh();
        $this->assertSame(1, ParentProfile::count());
        $this->assertSame('الوالدة', $fresh->display_name);
        $this->assertSame('Asia/Riyadh', $fresh->timezone);
        $this->assertSame(7, $fresh->sync_version);
        foreach ([$f, $g, $h] as $follower) {
            $this->assertTrue($follower->follower->parentProfiles()->whereKey($profile->id)->exists());
        }
        $this->assertSame(3, DB::table('follower_parent_profile')->count());
    }

    public function test_a_double_replace_leaves_only_the_last_device_attached(): void
    {
        $d1 = $this->parentDevice();
        $follower = $this->follower();
        $profile = $this->profileWith($d1, $follower);
        $this->asDevice($d1)->getJson('/api/v1/devices/me')->assertOk();

        $d2 = $this->parentDevice();
        ['code' => $code2] = $this->issue($d2);
        $this->replace($follower, $code2, $profile->id)->assertOk();

        $d3 = $this->parentDevice();
        ['code' => $code3] = $this->issue($d3);
        $this->replace($follower, $code3, $profile->id)->assertOk()->assertJsonPath('parent_profile.id', $profile->id);

        $this->assertSame([$d3->id], Device::where('parent_profile_id', $profile->id)->pluck('id')->all());
        foreach ([$d1, $d2] as $revoked) {
            $this->asDevice($revoked)->getJson('/api/v1/devices/me')->assertUnauthorized();
        }
        $this->asDevice($d3)->getJson('/api/v1/devices/me')
            ->assertOk()->assertJsonPath('device.parent_profile_id', $profile->id);
        $this->assertSame(1, ParentProfile::count());
    }

    public function test_a_parent_device_cannot_claim(): void
    {
        $new = $this->parentDevice();
        ['code' => $code] = $this->issue($new);

        $this->replace($this->parentDevice(), $code, 'x')->assertForbidden();
    }
}
