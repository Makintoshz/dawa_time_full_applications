<?php

namespace Tests\Feature;

use App\Models\DoseEvent;
use App\Models\Medicine;
use App\Models\ParentProfile;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Tests\TestCase;

class ParentsTodaySummaryTest extends TestCase
{
    use MedicineFixtures, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo(Carbon::parse('2026-12-07T06:00:00Z'));
    }

    private function medicine(ParentProfile $profile, string $name): Medicine
    {
        $medicine = new Medicine(['name' => $name, 'dose' => 'حبة', 'food_relation' => 'any', 'start_date' => '2026-12-01']);
        $medicine->parent_profile_id = $profile->id;
        $medicine->save();

        return $medicine;
    }

    private function events(ParentProfile $profile, array $events): void
    {
        foreach ($events as $i => [$scheduledAt, $status]) {
            $medicine = $this->medicine($profile, "دواء {$i}");
            DB::table('dose_events')->insert([
                'id' => strtolower((string) Str::ulid()),
                'parent_profile_id' => $profile->id,
                'medicine_id' => $medicine->id,
                'scheduled_at' => Carbon::parse($scheduledAt)->format('Y-m-d H:i:s'),
                'status' => $status,
                'taken_at' => in_array($status, [DoseEvent::STATUS_TAKEN, DoseEvent::STATUS_TAKEN_LATE], true)
                    ? Carbon::parse($scheduledAt)->format('Y-m-d H:i:s') : null,
                'created_at' => now(),
                'updated_at' => now(),
            ]);
        }
    }

    public function test_summary_counts_taken_late_as_taken_and_ranks_the_worst_status(): void
    {
        $mixed = $this->profile();
        $pending = $this->profile();
        $allTaken = $this->profile();
        $empty = $this->profile();
        $follower = $this->linkedFollower();
        foreach ([$mixed, $pending, $allTaken, $empty] as $i => $profile) {
            $follower->follower->parentProfiles()->attach($profile->id);
            $this->travel(1)->seconds();
        }

        $this->events($mixed, [
            ['2026-12-07T03:00:00Z', DoseEvent::STATUS_TAKEN],
            ['2026-12-07T04:00:00Z', DoseEvent::STATUS_TAKEN_LATE],
            ['2026-12-07T05:00:00Z', DoseEvent::STATUS_MISSED],
        ]);
        $this->events($pending, [
            ['2026-12-07T05:00:00Z', DoseEvent::STATUS_TAKEN],
            ['2026-12-07T17:00:00Z', DoseEvent::STATUS_PENDING],
        ]);
        $this->events($allTaken, [
            ['2026-12-07T05:00:00Z', DoseEvent::STATUS_TAKEN],
            ['2026-12-06T05:00:00Z', DoseEvent::STATUS_MISSED],
        ]);
        $this->events($empty, [['2026-12-08T05:00:00Z', DoseEvent::STATUS_PENDING]]);

        $items = collect($this->asDevice($follower)->getJson('/api/v1/parent-profiles')->assertOk()->json('data'));

        $this->assertSame(
            [
                ['taken' => 2, 'total' => 3, 'worst' => 'missed'],
                ['taken' => 1, 'total' => 2, 'worst' => 'pending'],
                ['taken' => 1, 'total' => 1, 'worst' => 'taken'],
                ['taken' => 0, 'total' => 0, 'worst' => null],
            ],
            $items->pluck('today')->all(),
        );
        $this->assertSame([$mixed->id, $pending->id, $allTaken->id, $empty->id], $items->pluck('id')->all());
    }

    public function test_taken_late_is_the_worst_when_nothing_is_missed_or_pending(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $this->events($profile, [
            ['2026-12-07T04:00:00Z', DoseEvent::STATUS_TAKEN],
            ['2026-12-07T05:00:00Z', DoseEvent::STATUS_TAKEN_LATE],
        ]);

        $this->asDevice($follower)->getJson('/api/v1/parent-profiles')
            ->assertOk()
            ->assertJsonPath('data.0.today', ['taken' => 2, 'total' => 2, 'worst' => 'taken_late']);
    }

    public function test_each_profile_uses_its_own_zone_day(): void
    {
        $riyadh = $this->profile('Asia/Riyadh');
        $la = $this->profile('America/Los_Angeles');
        $follower = $this->linkedFollower($riyadh);
        $this->travel(1)->seconds();
        $follower->follower->parentProfiles()->attach($la->id);
        foreach ([$riyadh, $la] as $profile) {
            $this->events($profile, [
                ['2026-12-06T10:00:00Z', DoseEvent::STATUS_MISSED],
                ['2026-12-07T10:00:00Z', DoseEvent::STATUS_PENDING],
            ]);
        }

        $items = $this->asDevice($follower)->getJson('/api/v1/parent-profiles')->assertOk()->json('data');
        $this->assertSame(['taken' => 0, 'total' => 1, 'worst' => 'pending'], $items[0]['today']);
        $this->assertSame(['taken' => 0, 'total' => 1, 'worst' => 'missed'], $items[1]['today']);
    }
}
