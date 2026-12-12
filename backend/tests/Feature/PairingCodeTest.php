<?php

namespace Tests\Feature;

use App\Models\Device;
use App\Models\Follower;
use App\Models\PairingCode;
use App\Models\ParentProfile;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class PairingCodeTest extends TestCase
{
    use RefreshDatabase;

    private function parent(): Device
    {
        return Device::create(['role' => 'parent', 'platform' => 'android', 'timezone' => 'Asia/Riyadh']);
    }

    private function follower(): Device
    {
        return Device::create(['role' => 'follower', 'platform' => 'ios', 'follower_id' => Follower::create()->id]);
    }

    public function test_parent_issues_a_code_whose_hash_only_is_stored(): void
    {
        $this->freezeSecond();
        $parent = $this->parent();

        $response = $this->asDevice($parent)->postJson('/api/v1/pairing/codes')
            ->assertCreated()
            ->assertJsonStructure(['id', 'code', 'short_code', 'expires_at']);

        $code = $response->json('code');
        $this->assertMatchesRegularExpression('/^[A-Za-z0-9_-]{43}$/', $code);

        $shortCode = $response->json('short_code');
        $this->assertMatchesRegularExpression('/^\d{8}$/', $shortCode);

        $row = PairingCode::findOrFail($response->json('id'));
        $this->assertSame(hash('sha256', $code), $row->code_hash);
        $this->assertSame(hash('sha256', $shortCode), $row->short_code_hash);
        $this->assertTrue($row->expires_at->equalTo(now()->addMinutes(5)));
        $this->assertNull($row->consumed_at);
        $this->assertSame($parent->id, $row->device_id);
        $this->assertSame(now()->addMinutes(5)->toIso8601ZuluString(), $response->json('expires_at'));

        foreach ($row->getAttributes() as $value) {
            $this->assertNotSame($code, $value);
            $this->assertNotSame($shortCode, $value);
        }
    }

    public function test_reissue_invalidates_the_previous_code(): void
    {
        $parent = $this->parent();
        $parentDevice = $parent;
        $first = $this->asDevice($parentDevice)->postJson('/api/v1/pairing/codes')->json('code');
        $second = $this->asDevice($parentDevice)->postJson('/api/v1/pairing/codes')->json('code');

        $followerDevice = $this->follower();
        $this->asDevice($followerDevice)->postJson('/api/v1/pairing/inspect', ['code' => $first])
            ->assertStatus(410)
            ->assertJsonPath('error.code', 'pairing_code_invalid');
        $this->asDevice($followerDevice)->postJson('/api/v1/pairing/inspect', ['code' => $second])
            ->assertOk();
    }

    public function test_inspect_reports_attachment_without_consuming(): void
    {
        $parent = $this->parent();
        $code = $this->asDevice($parent)->postJson('/api/v1/pairing/codes')->json('code');
        $followerDevice = $this->follower();

        foreach ([1, 2] as $_) {
            $this->asDevice($followerDevice)->postJson('/api/v1/pairing/inspect', ['code' => $code])
                ->assertOk()
                ->assertExactJson(['attached' => false]);
        }
        $this->assertNull(PairingCode::sole()->consumed_at);

        $parent->forceFill(['parent_profile_id' => ParentProfile::create(['display_name' => 'x'])->id])->save();
        $this->asDevice($followerDevice)->postJson('/api/v1/pairing/inspect', ['code' => $code])
            ->assertOk()
            ->assertExactJson(['attached' => true]);
    }

    public function test_expired_consumed_and_unknown_codes_are_invalid(): void
    {
        $parent = $this->parent();
        $code = $this->asDevice($parent)->postJson('/api/v1/pairing/codes')->json('code');
        $followerDevice = $this->follower();

        $this->asDevice($followerDevice)->postJson('/api/v1/pairing/inspect', ['code' => 'not-a-real-code'])
            ->assertStatus(410)->assertJsonPath('error.code', 'pairing_code_invalid');

        $this->travel(5 * 60 + 1)->seconds();
        $this->asDevice($followerDevice)->postJson('/api/v1/pairing/inspect', ['code' => $code])
            ->assertStatus(410)->assertJsonPath('error.code', 'pairing_code_invalid');
        $this->asDevice($followerDevice)->postJson('/api/v1/pairing/claim', [
            'code' => $code, 'intent' => 'new_parent', 'display_name' => 'الوالدة',
        ])->assertStatus(410)->assertJsonPath('error.code', 'pairing_code_invalid');

        $this->assertSame(0, ParentProfile::count());
        $this->assertNull($parent->fresh()->parent_profile_id);
    }

    public function test_status_poll_belongs_to_the_issuing_device(): void
    {
        $parent = $this->parent();
        $parentDevice = $parent;
        $id = $this->asDevice($parentDevice)->postJson('/api/v1/pairing/codes')->json('id');

        $this->asDevice($parentDevice)->getJson("/api/v1/pairing/codes/{$id}")
            ->assertOk()
            ->assertExactJson(['id' => $id, 'consumed' => false, 'parent_profile_id' => null]);

        $this->asDevice($this->parent())->getJson("/api/v1/pairing/codes/{$id}")
            ->assertNotFound()->assertJsonPath('error.code', 'not_found');
    }

    public function test_status_poll_is_not_rate_limited_by_pairing(): void
    {
        $parentDevice = $this->parent();
        $id = $this->asDevice($parentDevice)->postJson('/api/v1/pairing/codes')->json('id');

        for ($i = 0; $i < 25; $i++) {
            $this->asDevice($parentDevice)->getJson("/api/v1/pairing/codes/{$id}")->assertOk();
        }
    }

    public function test_wrong_role_gets_forbidden(): void
    {
        $parentDevice = $this->parent();
        $followerDevice = $this->follower();
        $id = $this->asDevice($parentDevice)->postJson('/api/v1/pairing/codes')->json('id');

        $this->asDevice($followerDevice)->postJson('/api/v1/pairing/codes')
            ->assertForbidden()->assertJsonPath('error.code', 'forbidden');
        $this->asDevice($followerDevice)->getJson("/api/v1/pairing/codes/{$id}")
            ->assertForbidden()->assertJsonPath('error.code', 'forbidden');

        $this->asDevice($parentDevice)->postJson('/api/v1/pairing/inspect', ['code' => 'x'])
            ->assertForbidden()->assertJsonPath('error.code', 'forbidden');
        $this->asDevice($parentDevice)->postJson('/api/v1/pairing/claim', ['code' => 'x', 'intent' => 'join'])
            ->assertForbidden()->assertJsonPath('error.code', 'forbidden');
        $this->asDevice($parentDevice)->getJson('/api/v1/parent-profiles')
            ->assertForbidden()->assertJsonPath('error.code', 'forbidden');
    }

    public function test_pairing_calls_are_limited_per_device(): void
    {
        $parentDevice = $this->parent();
        for ($i = 0; $i < 20; $i++) {
            $this->asDevice($parentDevice)->postJson('/api/v1/pairing/codes')->assertCreated();
        }
        $this->asDevice($parentDevice)->postJson('/api/v1/pairing/codes')
            ->assertStatus(429)->assertJsonPath('error.code', 'too_many_requests');

        $otherDevice = $this->parent();
        $code = $this->asDevice($otherDevice)->postJson('/api/v1/pairing/codes')->assertCreated()->json('code');

        $followerDevice = $this->follower();
        for ($i = 0; $i < 10; $i++) {
            $this->asDevice($followerDevice)->postJson('/api/v1/pairing/inspect', ['code' => $code])->assertOk();
            $this->asDevice($followerDevice)->postJson('/api/v1/pairing/claim', ['code' => $code, 'intent' => 'join'])
                ->assertStatus(409);
        }
        $this->asDevice($followerDevice)->postJson('/api/v1/pairing/inspect', ['code' => $code])
            ->assertStatus(429)->assertJsonPath('error.code', 'too_many_requests');
        $this->asDevice($this->follower())->postJson('/api/v1/pairing/inspect', ['code' => $code])
            ->assertOk();
    }
}
