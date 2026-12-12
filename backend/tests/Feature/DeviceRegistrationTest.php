<?php

namespace Tests\Feature;

use App\Actions\Devices\RegisterDeviceAction;
use App\Models\Device;
use App\Models\Follower;
use Illuminate\Foundation\Testing\RefreshDatabase;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\TestCase;

class DeviceRegistrationTest extends TestCase
{
    use RefreshDatabase;

    private function payload(array $overrides = []): array
    {
        return array_merge([
            'role' => 'follower',
            'platform' => 'android',
            'locale' => 'ar',
            'timezone' => 'Asia/Riyadh',
        ], $overrides);
    }

    public function test_follower_registers_with_a_follower_row_and_a_working_token(): void
    {
        $response = $this->postJson('/api/v1/devices', $this->payload());

        $response->assertCreated()
            ->assertJsonStructure(['device' => ['id', 'role'], 'token'])
            ->assertJsonPath('device.role', 'follower');

        $device = Device::findOrFail($response->json('device.id'));
        $this->assertSame('follower', $device->role);
        $this->assertSame('android', $device->platform);
        $this->assertSame('ar', $device->locale);
        $this->assertSame('Asia/Riyadh', $device->timezone);
        $this->assertNotNull($device->follower_id);
        $this->assertNull($device->parent_profile_id);
        $this->assertSame(1, Follower::count());

        $this->withToken($response->json('token'))
            ->putJson('/api/v1/devices/me/push-token', ['push_token' => 'fcm-token'])
            ->assertNoContent();
    }

    public function test_parent_registers_without_follower_or_profile(): void
    {
        $response = $this->postJson('/api/v1/devices', $this->payload(['role' => 'parent', 'platform' => 'ios']));

        $response->assertCreated()->assertJsonPath('device.role', 'parent');

        $device = Device::findOrFail($response->json('device.id'));
        $this->assertNull($device->follower_id);
        $this->assertNull($device->parent_profile_id);
        $this->assertSame(0, Follower::count());
        $this->assertSame(1, $device->tokens()->count());
    }

    public function test_locale_and_timezone_are_optional(): void
    {
        $this->postJson('/api/v1/devices', ['role' => 'parent', 'platform' => 'android'])
            ->assertCreated();
    }

    public function test_token_is_returned_once_and_stored_hashed(): void
    {
        $token = $this->postJson('/api/v1/devices', $this->payload())->json('token');
        [, $secret] = explode('|', $token, 2);

        $this->assertDatabaseMissing('personal_access_tokens', ['token' => $secret]);
        $this->assertDatabaseHas('personal_access_tokens', ['token' => hash('sha256', $secret)]);
    }

    public static function invalidPayloads(): array
    {
        return [
            'unknown role' => [['role' => 'admin'], 'role'],
            'missing role' => [['role' => null], 'role'],
            'missing platform' => [['platform' => null], 'platform'],
            'unknown platform' => [['platform' => 'windows'], 'platform'],
            'unknown locale' => [['locale' => 'fr'], 'locale'],
            'bad timezone' => [['timezone' => 'Mars/Base'], 'timezone'],
        ];
    }

    #[DataProvider('invalidPayloads')]
    public function test_invalid_body_returns_validation_envelope_and_writes_nothing(array $overrides, string $field): void
    {
        $this->postJson('/api/v1/devices', array_filter($this->payload($overrides), fn ($v) => $v !== null))
            ->assertStatus(422)
            ->assertJsonPath('error.code', 'validation_failed')
            ->assertJsonStructure(['error' => ['code', 'message', 'fields' => [$field]]]);

        $this->assertSame(0, Device::count());
        $this->assertSame(0, Follower::count());
    }

    public function test_eleventh_registration_from_one_ip_within_an_hour_is_throttled(): void
    {
        for ($i = 0; $i < 10; $i++) {
            $this->postJson('/api/v1/devices', $this->payload())->assertCreated();
        }

        $this->postJson('/api/v1/devices', $this->payload())
            ->assertStatus(429)
            ->assertJsonPath('error.code', 'too_many_requests')
            ->assertHeader('Retry-After');

        $this->assertSame(10, Device::count());

        $this->withServerVariables(['REMOTE_ADDR' => '10.0.0.2'])
            ->postJson('/api/v1/devices', $this->payload())
            ->assertCreated();
    }

    public function test_unknown_api_route_and_wrong_method_use_the_envelope(): void
    {
        $this->getJson('/api/v1/nope')->assertNotFound()->assertJsonPath('error.code', 'not_found');
        $this->getJson('/api/v1/devices')->assertStatus(405)->assertJsonPath('error.code', 'method_not_allowed');
    }

    public function test_server_errors_hide_internals(): void
    {
        $this->app->bind(RegisterDeviceAction::class, fn () => new class extends RegisterDeviceAction
        {
            public function execute(array $data): array
            {
                throw new \RuntimeException('secret internals');
            }
        });

        $response = $this->postJson('/api/v1/devices', $this->payload());

        $response->assertStatus(500)->assertExactJson([
            'error' => ['code' => 'server_error', 'message' => 'Server error.'],
        ]);
    }
}
