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
use RuntimeException;
use Tests\TestCase;

class PairingClaimTest extends TestCase
{
    use RefreshDatabase;

    private array $sent = [];

    private FcmResult $pushResult = FcmResult::Sent;

    protected function setUp(): void
    {
        parent::setUp();

        $this->withoutDefer();
        $test = $this;
        $this->app->instance(FcmClient::class, new class($test) extends FcmClient
        {
            public function __construct(private readonly PairingClaimTest $test) {}

            public function send(Device $device, PushSignal $signal): FcmResult
            {
                return $this->test->recordPush($device, $signal);
            }
        });
    }

    public function recordPush(Device $device, PushSignal $signal): FcmResult
    {
        $this->sent[] = ['device' => $device, 'signal' => $signal];

        return $this->pushResult;
    }

    private function parent(?string $timezone = 'Asia/Riyadh'): Device
    {
        return Device::create(['role' => 'parent', 'platform' => 'android', 'timezone' => $timezone]);
    }

    private function follower(): Device
    {
        return Device::create(['role' => 'follower', 'platform' => 'ios', 'follower_id' => Follower::create()->id]);
    }

    private function issue(Device $parent): array
    {
        return $this->asDevice($parent)->postJson('/api/v1/pairing/codes')->assertCreated()->json();
    }

    private function pivotRows(): int
    {
        return DB::table('follower_parent_profile')->count();
    }

    public function test_new_parent_creates_profile_attaches_device_and_links_follower(): void
    {
        $parent = $this->parent();
        $follower = $this->follower();
        ['id' => $id, 'code' => $code] = $this->issue($parent);

        $response = $this->asDevice($follower)->postJson('/api/v1/pairing/claim', [
            'code' => $code, 'intent' => 'new_parent', 'display_name' => 'الوالدة',
        ])->assertOk();

        $profile = ParentProfile::sole();
        $response->assertExactJson(['parent_profile' => ['id' => $profile->id, 'display_name' => 'الوالدة']]);
        $this->assertSame('Asia/Riyadh', $profile->timezone);
        $this->assertSame($profile->id, $parent->fresh()->parent_profile_id);
        $this->assertTrue($follower->follower->parentProfiles()->whereKey($profile->id)->exists());

        $row = PairingCode::findOrFail($id);
        $this->assertNotNull($row->consumed_at);
        $this->assertSame($profile->id, $row->parent_profile_id);

        $this->asDevice($parent)->getJson("/api/v1/pairing/codes/{$id}")
            ->assertExactJson(['id' => $id, 'consumed' => true, 'parent_profile_id' => $profile->id]);
        $this->asDevice($parent)->getJson('/api/v1/devices/me')
            ->assertExactJson(['device' => ['id' => $parent->id, 'role' => 'parent', 'parent_profile_id' => $profile->id]]);
    }

    public function test_new_parent_without_device_timezone_uses_utc(): void
    {
        $parent = $this->parent(null);
        ['code' => $code] = $this->issue($parent);

        $this->asDevice($this->follower())->postJson('/api/v1/pairing/claim', [
            'code' => $code, 'intent' => 'new_parent', 'display_name' => 'الوالد',
        ])->assertOk();

        $this->assertSame('UTC', ParentProfile::sole()->timezone);
    }

    public function test_display_name_is_required_and_at_most_50_characters_for_new_parent(): void
    {
        $parent = $this->parent();
        ['code' => $code] = $this->issue($parent);
        $follower = $this->follower();

        $this->asDevice($follower)->postJson('/api/v1/pairing/claim', ['code' => $code, 'intent' => 'new_parent'])
            ->assertStatus(422)
            ->assertJsonPath('error.code', 'validation_failed')
            ->assertJsonStructure(['error' => ['fields' => ['display_name']]]);

        $this->asDevice($follower)->postJson('/api/v1/pairing/claim', [
            'code' => $code, 'intent' => 'new_parent', 'display_name' => str_repeat('ب', 51),
        ])->assertStatus(422)->assertJsonStructure(['error' => ['fields' => ['display_name']]]);

        $this->asDevice($follower)->postJson('/api/v1/pairing/claim', ['code' => $code, 'intent' => 'replace_device'])
            ->assertStatus(422)->assertJsonStructure(['error' => ['fields' => ['parent_profile_id']]]);

        $this->asDevice($follower)->postJson('/api/v1/pairing/claim', ['code' => $code, 'intent' => 'other'])
            ->assertStatus(422)->assertJsonStructure(['error' => ['fields' => ['intent']]]);

        $this->assertSame(0, ParentProfile::count());
        $this->assertNull(PairingCode::sole()->consumed_at);
    }

    public function test_join_links_to_the_attached_profile_once_and_keeps_it_unchanged(): void
    {
        $parent = $this->parent();
        $profile = ParentProfile::create(['display_name' => 'الوالدة', 'timezone' => 'Asia/Riyadh', 'sync_version' => 7]);
        $parent->forceFill(['parent_profile_id' => $profile->id])->save();
        $follower = $this->follower();

        foreach ([1, 2] as $_) {
            ['code' => $code] = $this->issue($parent);
            $this->asDevice($follower)->postJson('/api/v1/pairing/claim', ['code' => $code, 'intent' => 'join'])
                ->assertOk()
                ->assertExactJson(['parent_profile' => ['id' => $profile->id, 'display_name' => 'الوالدة']]);
        }

        $this->assertSame(1, $this->pivotRows());
        $fresh = $profile->fresh();
        $this->assertSame('الوالدة', $fresh->display_name);
        $this->assertSame(7, $fresh->sync_version);
        $this->assertSame(1, ParentProfile::count());
    }

    public function test_a_wiped_follower_joins_the_same_profile_and_earlier_links_stay(): void
    {
        $parent = $this->parent();
        $first = $this->follower();
        ['code' => $code] = $this->issue($parent);
        $profileId = $this->asDevice($first)->postJson('/api/v1/pairing/claim', [
            'code' => $code, 'intent' => 'new_parent', 'display_name' => 'الوالدة',
        ])->json('parent_profile.id');
        $before = ParentProfile::findOrFail($profileId);

        $replacement = $this->follower();
        ['code' => $code] = $this->issue($parent);
        $this->asDevice($replacement)->postJson('/api/v1/pairing/claim', ['code' => $code, 'intent' => 'join'])
            ->assertOk()
            ->assertJsonPath('parent_profile.id', $profileId);

        $after = $before->fresh();
        $this->assertSame($before->display_name, $after->display_name);
        $this->assertSame($before->sync_version, $after->sync_version);
        $this->assertSame(2, $this->pivotRows());
        $this->assertTrue($first->follower->parentProfiles()->whereKey($profileId)->exists());
    }

    public function test_intent_mismatch_answers_409_and_keeps_the_code(): void
    {
        $unattached = $this->parent();
        ['code' => $code] = $this->issue($unattached);
        $follower = $this->follower();

        $this->asDevice($follower)->postJson('/api/v1/pairing/claim', ['code' => $code, 'intent' => 'join'])
            ->assertStatus(409)->assertJsonPath('error.code', 'pairing_intent_mismatch');
        $this->assertNull(PairingCode::sole()->consumed_at);

        $attached = $this->parent();
        $attached->forceFill(['parent_profile_id' => ParentProfile::create(['display_name' => 'x'])->id])->save();
        ['code' => $attachedCode, 'id' => $attachedId] = $this->issue($attached);

        $this->asDevice($follower)->postJson('/api/v1/pairing/claim', [
            'code' => $attachedCode, 'intent' => 'new_parent', 'display_name' => 'جديد',
        ])->assertStatus(409)->assertJsonPath('error.code', 'pairing_intent_mismatch');

        $this->assertNull(PairingCode::findOrFail($attachedId)->consumed_at);
        $this->assertSame(1, ParentProfile::count());
        $this->assertSame(0, $this->pivotRows());
        $this->assertSame([], $this->sent);
    }

    public function test_the_typed_short_code_inspects_and_claims_like_the_scanned_code(): void
    {
        $parent = $this->parent();
        $follower = $this->follower();
        ['id' => $id, 'short_code' => $shortCode] = $this->issue($parent);

        $this->asDevice($follower)->postJson('/api/v1/pairing/inspect', ['code' => $shortCode])
            ->assertOk()->assertExactJson(['attached' => false]);
        $this->asDevice($follower)->postJson('/api/v1/pairing/claim', [
            'code' => $shortCode, 'intent' => 'new_parent', 'display_name' => 'الوالدة',
        ])->assertOk();

        $profile = ParentProfile::sole();
        $this->assertSame($profile->id, $parent->fresh()->parent_profile_id);
        $this->assertNotNull(PairingCode::findOrFail($id)->consumed_at);

        $this->asDevice($this->follower())->postJson('/api/v1/pairing/inspect', ['code' => $shortCode])
            ->assertStatus(410)->assertJsonPath('error.code', 'pairing_code_invalid');
    }

    public function test_an_expired_or_reissued_short_code_is_invalid(): void
    {
        $parent = $this->parent();
        ['short_code' => $first] = $this->issue($parent);
        ['short_code' => $second] = $this->issue($parent);
        $follower = $this->follower();

        $this->asDevice($follower)->postJson('/api/v1/pairing/inspect', ['code' => $first])
            ->assertStatus(410)->assertJsonPath('error.code', 'pairing_code_invalid');

        $this->travel(PairingCode::TTL_MINUTES + 1)->minutes();
        $this->asDevice($follower)->postJson('/api/v1/pairing/inspect', ['code' => $second])
            ->assertStatus(410)->assertJsonPath('error.code', 'pairing_code_invalid');
    }

    public function test_consumed_code_cannot_be_claimed_again(): void
    {
        $parent = $this->parent();
        ['code' => $code] = $this->issue($parent);
        $this->asDevice($this->follower())->postJson('/api/v1/pairing/claim', [
            'code' => $code, 'intent' => 'new_parent', 'display_name' => 'الوالدة',
        ])->assertOk();

        $other = $this->follower();
        $this->asDevice($other)->postJson('/api/v1/pairing/inspect', ['code' => $code])
            ->assertStatus(410)->assertJsonPath('error.code', 'pairing_code_invalid');
        $this->asDevice($other)->postJson('/api/v1/pairing/claim', ['code' => $code, 'intent' => 'join'])
            ->assertStatus(410)->assertJsonPath('error.code', 'pairing_code_invalid');

        $this->assertSame(1, $this->pivotRows());
    }

    public function test_claim_is_atomic_when_consuming_the_code_fails(): void
    {
        $parent = $this->parent();
        ['code' => $code, 'id' => $id] = $this->issue($parent);
        PairingCode::updating(function (PairingCode $pairingCode) {
            if ($pairingCode->isDirty('consumed_at')) {
                throw new RuntimeException('consume failed');
            }
        });

        $this->asDevice($this->follower())->postJson('/api/v1/pairing/claim', [
            'code' => $code, 'intent' => 'new_parent', 'display_name' => 'الوالدة',
        ])->assertStatus(500)->assertJsonPath('error.code', 'server_error');

        $this->assertNull(PairingCode::findOrFail($id)->consumed_at);
        $this->assertSame(0, ParentProfile::count());
        $this->assertSame(0, $this->pivotRows());
        $this->assertNull($parent->fresh()->parent_profile_id);
        $this->assertSame([], $this->sent);
    }

    public function test_claim_sends_one_paired_push_to_the_scanned_parent_device(): void
    {
        $parent = $this->parent();
        ['code' => $code] = $this->issue($parent);

        $profileId = $this->asDevice($this->follower())->postJson('/api/v1/pairing/claim', [
            'code' => $code, 'intent' => 'new_parent', 'display_name' => 'الوالدة',
        ])->assertOk()->json('parent_profile.id');

        $this->assertCount(1, $this->sent);
        $this->assertSame($parent->id, $this->sent[0]['device']->id);
        $this->assertSame(['type' => 'paired', 'profile_id' => $profileId], $this->sent[0]['signal']->toData());
    }

    public function test_a_failed_or_skipped_push_never_fails_the_claim(): void
    {
        foreach ([FcmResult::Failed, FcmResult::Skipped] as $result) {
            $this->pushResult = $result;
            $parent = $this->parent();
            ['code' => $code] = $this->issue($parent);

            $this->asDevice($this->follower())->postJson('/api/v1/pairing/claim', [
                'code' => $code, 'intent' => 'new_parent', 'display_name' => 'الوالدة',
            ])->assertOk();
        }

        $this->assertSame(2, ParentProfile::count());
    }
}
