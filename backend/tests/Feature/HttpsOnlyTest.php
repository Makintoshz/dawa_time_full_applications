<?php

namespace Tests\Feature;

use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class HttpsOnlyTest extends TestCase
{
    use RefreshDatabase;

    private array $payload = ['role' => 'parent', 'platform' => 'android'];

    public function test_plain_http_is_rejected_in_production(): void
    {
        $this->app['env'] = 'production';

        $this->postJson('http://localhost/api/v1/devices', $this->payload)
            ->assertForbidden()
            ->assertJsonPath('error.code', 'https_required');

        $this->putJson('http://localhost/api/v1/devices/me/push-token', ['push_token' => 'x'])
            ->assertForbidden()
            ->assertJsonPath('error.code', 'https_required');
    }

    public function test_https_passes_in_production(): void
    {
        $this->app['env'] = 'production';

        $this->postJson('https://localhost/api/v1/devices', $this->payload)->assertCreated();
    }

    public function test_plain_http_is_allowed_outside_production(): void
    {
        $this->postJson('http://localhost/api/v1/devices', $this->payload)->assertCreated();
    }
}
