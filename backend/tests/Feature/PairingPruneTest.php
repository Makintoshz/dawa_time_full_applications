<?php

namespace Tests\Feature;

use App\Models\Device;
use App\Models\PairingCode;
use Illuminate\Console\Scheduling\Schedule;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Str;
use Tests\TestCase;

class PairingPruneTest extends TestCase
{
    use RefreshDatabase;

    private function codeExpiredAt(Device $device, \DateTimeInterface $expiresAt): PairingCode
    {
        return PairingCode::create([
            'device_id' => $device->id,
            'code_hash' => hash('sha256', Str::random(43)),
            'expires_at' => $expiresAt,
        ]);
    }

    public function test_prune_deletes_only_codes_expired_more_than_an_hour_ago(): void
    {
        $device = Device::create(['role' => 'parent', 'platform' => 'android']);
        $old = $this->codeExpiredAt($device, now()->subHours(2));
        $recent = $this->codeExpiredAt($device, now()->subMinutes(10));
        $live = $this->codeExpiredAt($device, now()->addMinutes(3));

        $this->artisan('model:prune', ['--model' => PairingCode::class])->assertSuccessful();

        $this->assertNull(PairingCode::find($old->id));
        $this->assertNotNull(PairingCode::find($recent->id));
        $this->assertNotNull(PairingCode::find($live->id));
    }

    public function test_prune_is_scheduled_hourly(): void
    {
        $events = collect(app(Schedule::class)->events())
            ->filter(fn ($event) => str_contains((string) $event->command, 'model:prune')
                && str_contains((string) $event->command, 'PairingCode'));

        $this->assertCount(1, $events);
        $this->assertSame('0 * * * *', $events->first()->expression);
    }
}
