<?php

namespace Tests\Feature;

use App\Models\Device;
use App\Models\DoseEvent;
use App\Models\Medicine;
use App\Models\ParentProfile;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Tests\TestCase;

class DoseMaterializeTest extends TestCase
{
    use MedicineFixtures, RefreshDatabase;

    private ParentProfile $profileModel;

    private Device $follower;

    protected function setUp(): void
    {
        parent::setUp();
        $this->fakePush();
        $this->travelTo(Carbon::parse('2026-12-07T06:00:00Z'));
        $this->profileModel = $this->profile('Asia/Riyadh');
        $this->follower = $this->linkedFollower($this->profileModel);
    }

    private function pending(string $medicineId): array
    {
        return DoseEvent::query()->where('medicine_id', $medicineId)->where('status', DoseEvent::STATUS_PENDING)
            ->orderBy('scheduled_at')->get()
            ->map(fn (DoseEvent $e) => $e->scheduled_at->toIso8601ZuluString())->all();
    }

    private function rawMedicine(array $times, array $overrides = [], ?ParentProfile $profile = null): Medicine
    {
        $medicine = new Medicine(array_merge([
            'name' => 'دواء الضغط', 'dose' => 'حبة واحدة', 'food_relation' => 'any', 'start_date' => '2026-12-01', 'end_date' => null,
        ], $overrides));
        $medicine->parent_profile_id = ($profile ?? $this->profileModel)->id;
        $medicine->save();
        foreach ($times as $time) {
            $medicine->doseTimes()->create(['time' => $time]);
        }

        return $medicine;
    }

    private function insertEvent(string $medicineId, string $scheduledAt, string $status, ?string $takenAt = null): void
    {
        DB::table('dose_events')->insert([
            'id' => strtolower((string) Str::ulid()),
            'parent_profile_id' => $this->profileModel->id,
            'medicine_id' => $medicineId,
            'scheduled_at' => Carbon::parse($scheduledAt)->format('Y-m-d H:i:s'),
            'status' => $status,
            'taken_at' => $takenAt === null ? null : Carbon::parse($takenAt)->format('Y-m-d H:i:s'),
            'created_at' => now(),
            'updated_at' => now(),
        ]);
    }

    public function test_the_scheduled_run_fills_the_48_hour_window_in_the_profile_zone(): void
    {
        $medicine = $this->rawMedicine(['08:00', '20:00']);

        $this->artisan('doses:materialize')->assertSuccessful();

        $this->assertSame([
            '2026-12-07T17:00:00Z',
            '2026-12-08T05:00:00Z',
            '2026-12-08T17:00:00Z',
            '2026-12-09T05:00:00Z',
        ], $this->pending($medicine->id));

        $event = DoseEvent::query()->where('medicine_id', $medicine->id)->first();
        $this->assertSame($this->profileModel->id, $event->parent_profile_id);
        $this->assertNull($event->taken_at);
        $this->assertNull($event->missed_notified_at);
        $this->assertSame('2026-12-07 17:00:00', DB::table('dose_events')->where('medicine_id', $medicine->id)->min('scheduled_at'));
    }

    public function test_no_event_at_or_before_the_current_minute(): void
    {
        $this->travelTo(Carbon::parse('2026-12-07T06:00:30Z'));
        $medicine = $this->rawMedicine(['09:00']);

        $this->artisan('doses:materialize')->assertSuccessful();

        $this->assertSame(['2026-12-08T06:00:00Z', '2026-12-09T06:00:00Z'], $this->pending($medicine->id));
    }

    public function test_dst_changes_the_utc_time(): void
    {
        $berlin = $this->profile('Europe/Berlin');
        $medicine = $this->rawMedicine(['08:00'], [], $berlin);
        $this->travelTo(Carbon::parse('2027-03-27T09:00:00Z'));

        $this->artisan('doses:materialize')->assertSuccessful();

        $this->assertSame(['2027-03-28T06:00:00Z', '2027-03-29T06:00:00Z'], $this->pending($medicine->id));

        $this->travelTo(Carbon::parse('2027-03-26T09:00:00Z'));
        $this->artisan('doses:materialize')->assertSuccessful();
        $this->assertContains('2027-03-27T07:00:00Z', $this->pending($medicine->id));
    }

    public function test_start_and_end_dates_and_inactive_medicines(): void
    {
        $startsTomorrow = $this->rawMedicine(['08:00', '20:00'], ['start_date' => '2026-12-08']);
        $endsToday = $this->rawMedicine(['08:00', '20:00'], ['end_date' => '2026-12-07']);
        $paused = $this->rawMedicine(['08:00', '20:00']);
        $paused->forceFill(['paused_at' => now()])->save();
        $deleted = $this->rawMedicine(['08:00', '20:00']);
        $deleted->delete();

        $this->artisan('doses:materialize')->assertSuccessful();

        $this->assertSame(['2026-12-08T05:00:00Z', '2026-12-08T17:00:00Z', '2026-12-09T05:00:00Z'], $this->pending($startsTomorrow->id));
        $this->assertSame(['2026-12-07T17:00:00Z'], $this->pending($endsToday->id));
        $this->assertSame([], $this->pending($paused->id));
        $this->assertSame([], $this->pending($deleted->id));
    }

    public function test_end_date_is_read_in_the_profile_zone(): void
    {
        $this->travelTo(Carbon::parse('2026-12-07T23:30:00Z'));
        $ended = $this->rawMedicine(['08:00'], ['end_date' => '2026-12-07']);
        $endsToday = $this->rawMedicine(['08:00'], ['end_date' => '2026-12-08']);

        $this->artisan('doses:materialize')->assertSuccessful();

        $this->assertSame([], $this->pending($ended->id));
        $this->assertSame(['2026-12-08T05:00:00Z'], $this->pending($endsToday->id));
    }

    public function test_a_rerun_is_idempotent_and_keeps_an_existing_taken_row(): void
    {
        $medicine = $this->rawMedicine(['08:00', '20:00']);
        $this->insertEvent($medicine->id, '2026-12-08T05:00:00Z', DoseEvent::STATUS_TAKEN, '2026-12-08T05:01:00Z');

        $this->artisan('doses:materialize')->assertSuccessful();
        $this->artisan('doses:materialize')->assertSuccessful();

        $this->assertSame(4, DoseEvent::query()->where('medicine_id', $medicine->id)->count());
        $taken = DoseEvent::query()->where('medicine_id', $medicine->id)->where('scheduled_at', '2026-12-08 05:00:00')->first();
        $this->assertSame(DoseEvent::STATUS_TAKEN, $taken->status);
        $this->assertSame('2026-12-08T05:01:00Z', $taken->taken_at->toIso8601ZuluString());
    }

    public function test_create_materializes_in_the_request(): void
    {
        $id = $this->createMedicine($this->follower, $this->profileModel);

        $this->assertSame(['2026-12-07T17:00:00Z', '2026-12-08T05:00:00Z', '2026-12-08T17:00:00Z', '2026-12-09T05:00:00Z'], $this->pending($id));
    }

    public function test_an_edit_replaces_future_pending_and_keeps_past_and_confirmed_rows(): void
    {
        $this->travelTo(Carbon::parse('2026-12-07T04:00:00Z'));
        $id = $this->createMedicine($this->follower, $this->profileModel, ['dose_times' => ['08:00']]);
        $this->insertEvent($id, '2026-12-06T05:00:00Z', DoseEvent::STATUS_PENDING);
        $this->insertEvent($id, '2026-12-05T05:00:00Z', DoseEvent::STATUS_TAKEN, '2026-12-05T05:01:00Z');
        $this->assertSame(['2026-12-06T05:00:00Z', '2026-12-07T05:00:00Z', '2026-12-08T05:00:00Z'], $this->pending($id));

        $this->asDevice($this->follower)->putJson("/api/v1/medicines/{$id}", $this->medicineBody(['dose_times' => ['09:00']]))->assertOk();

        $this->assertSame(['2026-12-06T05:00:00Z', '2026-12-07T06:00:00Z', '2026-12-08T06:00:00Z'], $this->pending($id));
        $this->assertSame(1, DoseEvent::query()->where('medicine_id', $id)->where('status', DoseEvent::STATUS_TAKEN)->count());
    }

    public function test_pause_and_delete_clear_and_resume_refills(): void
    {
        $id = $this->createMedicine($this->follower, $this->profileModel);
        $this->insertEvent($id, '2026-12-06T17:00:00Z', DoseEvent::STATUS_PENDING);

        $this->asDevice($this->follower)->postJson("/api/v1/medicines/{$id}/pause")->assertOk();
        $this->assertSame(['2026-12-06T17:00:00Z'], $this->pending($id));

        $this->artisan('doses:materialize')->assertSuccessful();
        $this->assertSame(['2026-12-06T17:00:00Z'], $this->pending($id));

        $this->asDevice($this->follower)->postJson("/api/v1/medicines/{$id}/resume")->assertOk();
        $this->assertSame(['2026-12-06T17:00:00Z', '2026-12-07T17:00:00Z', '2026-12-08T05:00:00Z', '2026-12-08T17:00:00Z', '2026-12-09T05:00:00Z'], $this->pending($id));

        $this->asDevice($this->follower)->deleteJson("/api/v1/medicines/{$id}")->assertSuccessful();
        $this->assertSame(['2026-12-06T17:00:00Z'], $this->pending($id));
        $this->artisan('doses:materialize')->assertSuccessful();
        $this->assertSame(['2026-12-06T17:00:00Z'], $this->pending($id));
    }

    public function test_a_zone_change_rekeys_future_pending_rows(): void
    {
        $parent = $this->parentDevice($this->profileModel);
        $id = $this->createMedicine($this->follower, $this->profileModel);
        $this->insertEvent($id, '2026-12-07T05:00:00Z', DoseEvent::STATUS_TAKEN, '2026-12-07T05:02:00Z');

        $response = $this->asDevice($parent)->getJson('/api/v1/parent/snapshot?timezone=Asia/Dubai')->assertOk();

        $this->assertSame('Asia/Dubai', $response->json('timezone'));
        $this->assertSame(['id', 'display_name', 'timezone', 'sync_version', 'medicines'], array_keys($response->json()));
        $this->assertSame(['2026-12-07T16:00:00Z', '2026-12-08T04:00:00Z', '2026-12-08T16:00:00Z', '2026-12-09T04:00:00Z'], $this->pending($id));
        $taken = DoseEvent::query()->where('medicine_id', $id)->where('status', DoseEvent::STATUS_TAKEN)->sole();
        $this->assertSame('2026-12-07T05:00:00Z', $taken->scheduled_at->toIso8601ZuluString());
    }

    public function test_a_zone_change_does_not_refill_a_slot_taken_early_under_the_old_zone(): void
    {
        $parent = $this->parentDevice($this->profileModel);
        $id = $this->createMedicine($this->follower, $this->profileModel);
        $this->travelTo(Carbon::parse('2026-12-07T16:30:00Z'));
        DoseEvent::query()->where('medicine_id', $id)->where('scheduled_at', Carbon::parse('2026-12-07T17:00:00Z')->format('Y-m-d H:i:s'))
            ->update(['status' => DoseEvent::STATUS_TAKEN, 'taken_at' => Carbon::parse('2026-12-07T16:25:00Z')->format('Y-m-d H:i:s')]);

        $this->asDevice($parent)->getJson('/api/v1/parent/snapshot?timezone=Africa/Cairo')->assertOk();

        $this->assertSame(['2026-12-08T06:00:00Z', '2026-12-08T18:00:00Z', '2026-12-09T06:00:00Z'], $this->pending($id));
        $this->assertSame(1, DoseEvent::query()->where('medicine_id', $id)->where('status', DoseEvent::STATUS_TAKEN)->count());
    }

    public function test_an_unchanged_zone_does_not_rematerialize(): void
    {
        $parent = $this->parentDevice($this->profileModel);
        $id = $this->createMedicine($this->follower, $this->profileModel);
        $this->insertEvent($id, '2026-12-08T09:00:00Z', DoseEvent::STATUS_PENDING);

        $this->asDevice($parent)->getJson('/api/v1/parent/snapshot?timezone=Asia/Riyadh')->assertOk();

        $this->assertContains('2026-12-08T09:00:00Z', $this->pending($id));
    }
}
