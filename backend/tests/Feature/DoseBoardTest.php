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

class DoseBoardTest extends TestCase
{
    use MedicineFixtures, RefreshDatabase;

    private ParentProfile $profileModel;

    private Device $follower;

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo(Carbon::parse('2026-12-07T20:30:00Z'));
        $this->profileModel = $this->profile('Asia/Riyadh', 5);
        $this->follower = $this->linkedFollower($this->profileModel);
    }

    private function medicine(string $name, ?string $photoId = null, ?ParentProfile $profile = null): Medicine
    {
        $medicine = new Medicine(['name' => $name, 'dose' => 'حبة واحدة', 'food_relation' => 'any', 'start_date' => '2026-12-01']);
        $medicine->parent_profile_id = ($profile ?? $this->profileModel)->id;
        $medicine->photo_id = $photoId;
        $medicine->save();

        return $medicine;
    }

    private function event(Medicine $medicine, string $scheduledAt, string $status = DoseEvent::STATUS_PENDING, ?string $takenAt = null): string
    {
        $id = strtolower((string) Str::ulid());
        DB::table('dose_events')->insert([
            'id' => $id,
            'parent_profile_id' => $medicine->parent_profile_id,
            'medicine_id' => $medicine->id,
            'scheduled_at' => Carbon::parse($scheduledAt)->format('Y-m-d H:i:s'),
            'status' => $status,
            'taken_at' => $takenAt === null ? null : Carbon::parse($takenAt)->format('Y-m-d H:i:s'),
            'created_at' => '2026-12-01 00:00:00',
            'updated_at' => '2026-12-01 00:00:00',
        ]);

        return $id;
    }

    private function board(?Device $device = null)
    {
        return $this->asDevice($device ?? $this->follower)->getJson("/api/v1/parent-profiles/{$this->profileModel->id}/board");
    }

    public function test_board_holds_today_in_the_profile_zone_with_every_field(): void
    {
        $medicine = $this->medicine('دواء الضغط', 'photo1');
        $today = $this->event($medicine, '2026-12-07T05:00:00Z', DoseEvent::STATUS_TAKEN_LATE, '2026-12-07T06:10:00Z');
        $this->event($medicine, '2026-12-08T05:00:00Z');
        $this->event($medicine, '2026-12-06T20:00:00Z');

        $this->board()->assertOk()->assertExactJson([
            'date' => '2026-12-07',
            'timezone' => 'Asia/Riyadh',
            'doses' => [[
                'event_id' => $today,
                'medicine_id' => $medicine->id,
                'name' => 'دواء الضغط',
                'dose' => 'حبة واحدة',
                'has_photo' => true,
                'time' => '08:00',
                'scheduled_at' => '2026-12-07T05:00:00Z',
                'status' => 'taken_late',
                'taken_at' => '2026-12-07T06:10:00Z',
            ]],
        ]);
    }

    public function test_board_day_starts_at_local_midnight(): void
    {
        $medicine = $this->medicine('دواء الضغط');
        $this->event($medicine, '2026-12-06T21:00:00Z');
        $this->event($medicine, '2026-12-06T20:59:00Z');
        $this->event($medicine, '2026-12-07T20:59:00Z');
        $this->event($medicine, '2026-12-07T21:00:00Z');

        $this->board()->assertOk()
            ->assertJsonPath('doses.0.time', '00:00')
            ->assertJsonPath('doses.1.time', '23:59')
            ->assertJsonCount(2, 'doses');
    }

    public function test_board_orders_by_time_then_name(): void
    {
        $b = $this->medicine('ب');
        $a = $this->medicine('أ');
        $early = $this->medicine('ي');
        $this->event($b, '2026-12-07T05:00:00Z');
        $this->event($a, '2026-12-07T05:00:00Z');
        $this->event($early, '2026-12-07T04:00:00Z');

        $names = collect($this->board()->assertOk()->json('doses'))->pluck('name')->all();
        $this->assertSame(['ي', 'أ', 'ب'], $names);
    }

    public function test_board_includes_paused_and_deleted_medicines(): void
    {
        $paused = $this->medicine('موقوف', 'photo-p');
        $paused->paused_at = now();
        $paused->save();
        $deleted = $this->medicine('محذوف', 'photo-d');
        $deleted->delete();
        $this->event($paused, '2026-12-07T05:00:00Z', DoseEvent::STATUS_MISSED);
        $this->event($deleted, '2026-12-07T06:00:00Z', DoseEvent::STATUS_TAKEN, '2026-12-07T06:01:00Z');

        $doses = $this->board()->assertOk()->json('doses');
        $this->assertCount(2, $doses);
        $this->assertSame(['موقوف', true], [$doses[0]['name'], $doses[0]['has_photo']]);
        $this->assertSame(['محذوف', false], [$doses[1]['name'], $doses[1]['has_photo']]);
    }

    public function test_empty_board(): void
    {
        $this->board()->assertOk()->assertExactJson(['date' => '2026-12-07', 'timezone' => 'Asia/Riyadh', 'doses' => []]);
    }

    public function test_own_parent_device_reads_the_board(): void
    {
        $this->board($this->parentDevice($this->profileModel))->assertOk()->assertJsonPath('date', '2026-12-07');
    }

    public function test_devices_without_a_link_get_404_and_no_token_gets_401(): void
    {
        $this->event($this->medicine('دواء الضغط'), '2026-12-07T05:00:00Z');
        $this->getJson("/api/v1/parent-profiles/{$this->profileModel->id}/board")->assertUnauthorized();
        $other = $this->profile('Asia/Riyadh');

        $this->board($this->linkedFollower())->assertNotFound()->assertJsonPath('error.code', 'not_found');
        $this->board($this->parentDevice($other))->assertNotFound()->assertJsonPath('error.code', 'not_found');
        $this->asDevice($this->follower)->getJson('/api/v1/parent-profiles/01JUNKNOWNPROFILE000000000/board')
            ->assertNotFound()->assertJsonPath('error.code', 'not_found');
    }

    public function test_board_is_read_only(): void
    {
        $medicine = $this->medicine('دواء الضغط');
        $this->event($medicine, '2026-12-07T05:00:00Z');
        $this->event($medicine, '2026-12-07T19:00:00Z');
        $before = DB::table('dose_events')->orderBy('id')->get()->map(fn ($row) => (array) $row)->all();

        $this->board()->assertOk()->assertJsonCount(2, 'doses');

        $this->assertSame($before, DB::table('dose_events')->orderBy('id')->get()->map(fn ($row) => (array) $row)->all());
        $this->assertSame(5, (int) $this->profileModel->fresh()->sync_version);
    }
}
