<?php

namespace Tests\Feature;

use App\Models\Device;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class LivenessTest extends TestCase
{
    use RefreshDatabase;

    public function test_last_seen_is_written_at_most_once_per_hour(): void
    {
        $this->travelTo(now()->startOfMinute());
        $device = Device::create(['role' => 'follower', 'platform' => 'ios']);
        $token = $device->createToken('device')->plainTextToken;

        $call = fn () => $this->withToken($token)
            ->putJson('/api/v1/devices/me/push-token', ['push_token' => 'p'])
            ->assertNoContent();

        $this->travel(5)->minutes();
        $call();
        $first = $device->fresh()->last_seen_at;
        $this->assertNotNull($first);
        $this->assertTrue($first->equalTo(now()));

        $this->travel(30)->minutes();
        $call();
        $this->assertTrue($device->fresh()->last_seen_at->equalTo($first));

        $this->travel(31)->minutes();
        $call();
        $this->assertTrue($device->fresh()->last_seen_at->equalTo(now()));
        $this->assertTrue($device->fresh()->last_seen_at->gt($first));
    }

    public function test_liveness_does_not_touch_updated_at(): void
    {
        $this->travelTo(now()->startOfMinute());
        $device = Device::create(['role' => 'follower', 'platform' => 'ios']);
        $token = $device->createToken('device')->plainTextToken;
        $updatedAt = $device->fresh()->updated_at;

        $this->travel(10)->minutes();
        $this->withToken($token)->putJson('/api/v1/devices/me/push-token', [])->assertStatus(422);

        $fresh = $device->fresh();
        $this->assertNotNull($fresh->last_seen_at);
        $this->assertTrue($fresh->updated_at->equalTo($updatedAt));
    }
}
