<?php

namespace Tests\Feature;

use App\Models\Device;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Route;
use Tests\TestCase;

class PushTokenTest extends TestCase
{
    use RefreshDatabase;

    private function device(string $role = 'parent'): Device
    {
        return Device::create(['role' => $role, 'platform' => 'android']);
    }

    public function test_push_token_is_stored_on_the_calling_device_only(): void
    {
        $me = $this->device();
        $other = $this->device();
        $token = $me->createToken('device')->plainTextToken;

        $this->withToken($token)
            ->putJson('/api/v1/devices/me/push-token', ['push_token' => 'fcm-abc'])
            ->assertNoContent();

        $this->assertSame('fcm-abc', $me->fresh()->push_token);
        $this->assertNull($other->fresh()->push_token);
    }

    public function test_missing_or_too_long_push_token_is_rejected(): void
    {
        $device = $this->device();
        $token = $device->createToken('device')->plainTextToken;

        $this->withToken($token)->putJson('/api/v1/devices/me/push-token', [])
            ->assertStatus(422)
            ->assertJsonPath('error.code', 'validation_failed')
            ->assertJsonStructure(['error' => ['fields' => ['push_token']]]);

        $this->withToken($token)->putJson('/api/v1/devices/me/push-token', ['push_token' => str_repeat('a', 4097)])
            ->assertStatus(422);

        $this->assertNull($device->fresh()->push_token);
    }

    public function test_requests_without_or_with_a_bad_token_get_401(): void
    {
        $this->putJson('/api/v1/devices/me/push-token', ['push_token' => 'x'])
            ->assertUnauthorized()
            ->assertJsonPath('error.code', 'unauthenticated');

        $this->withToken('01ABC|not-a-token')
            ->putJson('/api/v1/devices/me/push-token', ['push_token' => 'x'])
            ->assertUnauthorized()
            ->assertJsonPath('error.code', 'unauthenticated');

        $this->put('/api/v1/devices/me/push-token', ['push_token' => 'x'])
            ->assertUnauthorized()
            ->assertJsonPath('error.code', 'unauthenticated');
    }

    public function test_every_api_route_except_registration_requires_a_token(): void
    {
        $routes = collect(Route::getRoutes()->getRoutes())
            ->filter(fn ($route) => str_starts_with($route->uri(), 'api/'))
            ->reject(fn ($route) => $route->uri() === 'api/v1/devices' && in_array('POST', $route->methods()));

        $this->assertNotEmpty($routes);

        foreach ($routes as $route) {
            $method = collect($route->methods())->reject(fn ($m) => $m === 'HEAD')->first();
            $this->json($method, '/'.$route->uri())->assertUnauthorized();
        }
    }
}
