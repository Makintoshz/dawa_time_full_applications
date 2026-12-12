<?php

namespace Tests\Feature;

use App\Models\DoseEvent;
use App\Models\Medicine;
use App\Models\ParentProfile;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\DB;
use Tests\TestCase;

class EscalationReportTest extends TestCase
{
    use MedicineFixtures, RefreshDatabase;

    private ParentProfile $profileModel;

    private Medicine $medicine;

    private int $seq = 0;

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo(Carbon::parse('2026-12-10T12:00:00Z'));
        $this->profileModel = $this->profile();
        $this->medicine = new Medicine(['name' => 'دواء الضغط', 'dose' => 'حبة واحدة', 'food_relation' => 'any', 'start_date' => '2026-12-01']);
        $this->medicine->parent_profile_id = $this->profileModel->id;
        $this->medicine->save();
    }

    private function event(string $scheduledAt, string $status, ?string $notifiedAt = null, ?string $takenAt = null): string
    {
        $id = sprintf('01event%019d', ++$this->seq);
        DB::table('dose_events')->insert([
            'id' => $id,
            'parent_profile_id' => $this->profileModel->id,
            'medicine_id' => $this->medicine->id,
            'scheduled_at' => Carbon::parse($scheduledAt)->format('Y-m-d H:i:s'),
            'status' => $status,
            'taken_at' => $takenAt === null ? null : Carbon::parse($takenAt)->format('Y-m-d H:i:s'),
            'missed_notified_at' => $notifiedAt === null ? null : Carbon::parse($notifiedAt)->format('Y-m-d H:i:s'),
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        return $id;
    }

    private function report(): string
    {
        $this->assertSame(0, Artisan::call('doses:escalation-report'));

        return Artisan::output();
    }

    public function test_prints_count_p95_max_events_and_false_alerts(): void
    {
        $ids = [];
        foreach ([10, 20, 30, 40, 60] as $i => $latency) {
            $scheduled = Carbon::parse('2026-12-09T05:00:00Z')->addHours($i);
            $ids[] = $this->event($scheduled->toIso8601ZuluString(), DoseEvent::STATUS_MISSED, $scheduled->copy()->addMinutes(30)->addSeconds($latency)->toIso8601ZuluString());
        }
        $late = $this->event('2026-12-09T12:00:00Z', DoseEvent::STATUS_TAKEN_LATE, '2026-12-09T12:30:05Z', '2026-12-09T12:50:00Z');
        $this->event('2026-12-01T05:00:00Z', DoseEvent::STATUS_MISSED, '2026-12-01T05:30:00Z');
        $this->event('2026-12-09T13:00:00Z', DoseEvent::STATUS_MISSED);
        $this->event('2026-12-10T13:00:00Z', DoseEvent::STATUS_PENDING);
        $this->event('2026-12-08T05:00:00Z', DoseEvent::STATUS_TAKEN_LATE, null, '2026-12-08T05:20:00Z');
        $this->event('2026-12-08T17:00:00Z', DoseEvent::STATUS_TAKEN_LATE, null, '2026-12-08T17:50:00Z');

        $output = $this->report();

        $this->assertStringContainsString('Missed doses notified: 6', $output);
        $this->assertStringContainsString('Notification latency p95: 60 s', $output);
        $this->assertStringContainsString('Notification latency max: 60 s', $output);
        $this->assertStringContainsString("{$ids[0]}  scheduled 2026-12-09T05:00:00Z  latency 10 s", $output);
        $this->assertStringContainsString("{$late}  scheduled 2026-12-09T12:00:00Z  latency 5 s", $output);
        $this->assertStringContainsString('False alerts (taken_late within 30 min): 1', $output);
        $this->assertStringNotContainsString('دواء', $output);
    }

    public function test_p95_uses_the_nearest_rank(): void
    {
        foreach (range(1, 20) as $i) {
            $scheduled = Carbon::parse('2026-12-09T00:00:00Z')->addMinutes($i);
            $this->event($scheduled->toIso8601ZuluString(), DoseEvent::STATUS_MISSED, $scheduled->copy()->addMinutes(30)->addSeconds($i)->toIso8601ZuluString());
        }

        $output = $this->report();

        $this->assertStringContainsString('Missed doses notified: 20', $output);
        $this->assertStringContainsString('Notification latency p95: 19 s', $output);
        $this->assertStringContainsString('Notification latency max: 20 s', $output);
    }

    public function test_no_rows_prints_zero_and_na(): void
    {
        $output = $this->report();

        $this->assertStringContainsString('Missed doses notified: 0', $output);
        $this->assertStringContainsString('Notification latency p95: n/a', $output);
        $this->assertStringContainsString('Notification latency max: n/a', $output);
        $this->assertStringContainsString('False alerts (taken_late within 30 min): 0', $output);
    }
}
