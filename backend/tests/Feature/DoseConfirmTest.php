<?php

namespace Tests\Feature;

use App\Models\Device;
use App\Models\DoseEvent;
use App\Models\Medicine;
use App\Models\ParentProfile;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Tests\TestCase;

class DoseConfirmTest extends TestCase
{
    use MedicineFixtures, RefreshDatabase;

    private const URL = '/api/v1/parent/doses/confirm';

    private ParentProfile $profileModel;

    private Device $follower;

    private Device $parent;

    protected function setUp(): void
    {
        parent::setUp();
        $this->fakePush();
        $this->travelTo(Carbon::parse('2026-12-07T06:00:00Z'));
        $this->profileModel = $this->profile();
        $this->follower = $this->linkedFollower($this->profileModel);
        $this->parent = $this->parentDevice($this->profileModel);
    }

    private function item(string $medicineId, string $scheduledAt = '2026-12-07T05:00:00Z', string $takenAt = '2026-12-07T05:02:13Z'): array
    {
        return ['medicine_id' => $medicineId, 'scheduled_at' => $scheduledAt, 'taken_at' => $takenAt];
    }

    private function confirm(array $body, ?Device $device = null)
    {
        return $this->asDevice($device ?? $this->parent)->postJson(self::URL, $body);
    }

    private function event(string $medicineId, string $scheduledAt = '2026-12-07T05:00:00Z'): ?DoseEvent
    {
        return DoseEvent::query()->where('medicine_id', $medicineId)
            ->where('scheduled_at', Carbon::parse($scheduledAt)->format('Y-m-d H:i:s'))->first();
    }

    private function insertEvent(string $medicineId, string $status, ?string $takenAt = null, string $scheduledAt = '2026-12-07T05:00:00Z'): void
    {
        DB::table('dose_events')->insert([
            'id' => (string) Str::ulid(),
            'parent_profile_id' => $this->profileModel->id,
            'medicine_id' => $medicineId,
            'scheduled_at' => Carbon::parse($scheduledAt)->format('Y-m-d H:i:s'),
            'status' => $status,
            'taken_at' => $takenAt === null ? null : Carbon::parse($takenAt)->format('Y-m-d H:i:s'),
            'created_at' => now(),
            'updated_at' => now(),
        ]);
    }

    private function confirmedCount(): int
    {
        return DoseEvent::query()->where('status', '!=', DoseEvent::STATUS_PENDING)->count();
    }

    public function test_new_events_are_created_taken_with_the_sent_time(): void
    {
        $a = $this->createMedicine($this->follower, $this->profileModel);
        $b = $this->createMedicine($this->follower, $this->profileModel);
        $version = ParentProfile::find($this->profileModel->id)->sync_version;
        $this->sent = [];

        $this->confirm(['confirmations' => [$this->item($a), $this->item($b, takenAt: '2026-12-07T08:02:13+03:00')]])
            ->assertOk()
            ->assertExactJson([
                'accepted' => [
                    ['medicine_id' => $a, 'scheduled_at' => '2026-12-07T05:00:00Z'],
                    ['medicine_id' => $b, 'scheduled_at' => '2026-12-07T05:00:00Z'],
                ],
                'ignored' => [],
            ]);

        $this->assertSame(2, $this->confirmedCount());
        foreach ([$a, $b] as $id) {
            $event = $this->event($id);
            $this->assertSame(DoseEvent::STATUS_TAKEN, $event->status);
            $this->assertSame('2026-12-07T05:02:13Z', $event->taken_at->toIso8601ZuluString());
            $this->assertSame($this->profileModel->id, $event->parent_profile_id);
            $this->assertSame(strtolower($event->id), $event->id);
            $this->assertSame(26, strlen($event->id));
        }

        $this->assertSame($version, ParentProfile::find($this->profileModel->id)->sync_version);
        $this->assertSame([], $this->sent);
    }

    public function test_existing_pending_missed_and_taken_rows(): void
    {
        $pending = $this->createMedicine($this->follower, $this->profileModel);
        $missed = $this->createMedicine($this->follower, $this->profileModel);
        $taken = $this->createMedicine($this->follower, $this->profileModel);
        $this->insertEvent($pending, DoseEvent::STATUS_PENDING);
        $this->insertEvent($missed, DoseEvent::STATUS_MISSED);
        $this->insertEvent($taken, DoseEvent::STATUS_TAKEN, '2026-12-07T05:01:00Z');

        $this->confirm(['confirmations' => [$this->item($pending), $this->item($missed, takenAt: '2026-12-07T05:40:00Z'), $this->item($taken)]])
            ->assertOk()->assertJsonCount(3, 'accepted')->assertJsonCount(0, 'ignored');

        $this->assertSame(DoseEvent::STATUS_TAKEN, $this->event($pending)->status);
        $this->assertSame('2026-12-07T05:02:13Z', $this->event($pending)->taken_at->toIso8601ZuluString());
        $this->assertSame(DoseEvent::STATUS_TAKEN_LATE, $this->event($missed)->status);
        $this->assertSame('2026-12-07T05:40:00Z', $this->event($missed)->taken_at->toIso8601ZuluString());
        $this->assertSame(DoseEvent::STATUS_TAKEN, $this->event($taken)->status);
        $this->assertSame('2026-12-07T05:01:00Z', $this->event($taken)->taken_at->toIso8601ZuluString());
        $this->assertSame(3, $this->confirmedCount());
    }

    public function test_taken_late_stays_unchanged(): void
    {
        $id = $this->createMedicine($this->follower, $this->profileModel);
        $this->insertEvent($id, DoseEvent::STATUS_TAKEN_LATE, '2026-12-07T05:45:00Z');

        $this->confirm(['confirmations' => [$this->item($id)]])->assertOk()->assertJsonCount(1, 'accepted');

        $this->assertSame(DoseEvent::STATUS_TAKEN_LATE, $this->event($id)->status);
        $this->assertSame('2026-12-07T05:45:00Z', $this->event($id)->taken_at->toIso8601ZuluString());
    }

    public function test_a_future_taken_at_is_clamped_to_server_time(): void
    {
        $id = $this->createMedicine($this->follower, $this->profileModel);

        $this->confirm(['confirmations' => [$this->item($id, takenAt: '2026-12-07T07:00:00Z')]])->assertOk();

        $this->assertSame('2026-12-07T06:00:00Z', $this->event($id)->taken_at->toIso8601ZuluString());
    }

    public function test_ownership_foreign_and_unknown_are_ignored_paused_and_deleted_accepted(): void
    {
        $otherProfile = $this->profile();
        $foreign = $this->createMedicine($this->linkedFollower($otherProfile), $otherProfile);
        $unknown = (string) Str::ulid();
        $paused = $this->createMedicine($this->follower, $this->profileModel);
        $deleted = $this->createMedicine($this->follower, $this->profileModel);
        $this->asDevice($this->follower)->postJson("/api/v1/medicines/{$paused}/pause")->assertOk();
        $this->asDevice($this->follower)->deleteJson("/api/v1/medicines/{$deleted}")->assertSuccessful();
        $this->assertNotNull(Medicine::withTrashed()->find($deleted)->deleted_at);

        $this->confirm(['confirmations' => [$this->item($foreign), $this->item($unknown), $this->item($paused), $this->item($deleted)]])
            ->assertOk()
            ->assertExactJson([
                'accepted' => [
                    ['medicine_id' => $paused, 'scheduled_at' => '2026-12-07T05:00:00Z'],
                    ['medicine_id' => $deleted, 'scheduled_at' => '2026-12-07T05:00:00Z'],
                ],
                'ignored' => [
                    ['medicine_id' => $foreign, 'scheduled_at' => '2026-12-07T05:00:00Z'],
                    ['medicine_id' => $unknown, 'scheduled_at' => '2026-12-07T05:00:00Z'],
                ],
            ]);

        $this->assertNull($this->event($foreign));
        $this->assertNotNull($this->event($paused));
        $this->assertNotNull($this->event($deleted));
        $this->assertSame(2, $this->confirmedCount());
    }

    public function test_validation_rejects_malformed_bodies(): void
    {
        $id = $this->createMedicine($this->follower, $this->profileModel);
        $many = array_map(fn (int $i) => $this->item($id, sprintf('2026-12-07T%02d:%02d:00Z', intdiv($i, 60), $i % 60)), range(0, 100));
        $missingTaken = $this->item($id);
        unset($missingTaken['taken_at']);

        $cases = [
            [['confirmations' => []], 'confirmations'],
            [['confirmations' => $many], 'confirmations'],
            [['confirmations' => [$this->item($id, '2026-12-07T05:00:30Z')]], 'confirmations.0.scheduled_at'],
            [['confirmations' => [$this->item($id, '2026-12-07T08:00:00+03:00')]], 'confirmations.0.scheduled_at'],
            [['confirmations' => [$missingTaken]], 'confirmations.0.taken_at'],
            [[], 'confirmations'],
        ];

        foreach ($cases as [$body, $field]) {
            $this->confirm($body)
                ->assertUnprocessable()
                ->assertJsonPath('error.code', 'validation_failed')
                ->assertJsonValidationErrors([$field], 'error.fields');
        }

        $this->assertSame(0, $this->confirmedCount());
    }

    public function test_one_hundred_items_are_accepted(): void
    {
        $id = $this->createMedicine($this->follower, $this->profileModel);
        $items = array_map(fn (int $i) => $this->item($id, sprintf('2026-12-06T%02d:%02d:00Z', intdiv($i, 60), $i % 60)), range(0, 99));

        $this->confirm(['confirmations' => $items])->assertOk()->assertJsonCount(100, 'accepted');

        $this->assertSame(100, $this->confirmedCount());
    }

    public function test_access_follower_403_unpaired_404_no_token_401(): void
    {
        $id = $this->createMedicine($this->follower, $this->profileModel);
        $body = ['confirmations' => [$this->item($id)]];

        $this->confirm($body, $this->follower)->assertForbidden()->assertJsonPath('error.code', 'forbidden');
        $this->confirm($body, $this->parentDevice())->assertNotFound()->assertJsonPath('error.code', 'not_found');
        $this->app['auth']->forgetGuards();
        $this->withoutToken()->postJson(self::URL, $body)->assertUnauthorized();

        $this->assertSame(0, $this->confirmedCount());
    }

    public function test_a_batch_is_atomic(): void
    {
        $a = $this->createMedicine($this->follower, $this->profileModel);
        $b = $this->createMedicine($this->follower, $this->profileModel);
        DB::statement("CREATE TRIGGER abort_second BEFORE INSERT ON dose_events WHEN NEW.medicine_id = '{$b}' BEGIN SELECT RAISE(ABORT, 'boom'); END");

        $this->confirm(['confirmations' => [$this->item($a), $this->item($b)]])
            ->assertServerError()->assertJsonPath('error.code', 'server_error');

        $this->assertSame(0, $this->confirmedCount());
    }

    public function test_the_same_batch_twice_keeps_one_row_per_key(): void
    {
        $a = $this->createMedicine($this->follower, $this->profileModel);
        $b = $this->createMedicine($this->follower, $this->profileModel);
        $body = ['confirmations' => [$this->item($a), $this->item($b)]];

        $this->confirm($body)->assertOk();
        $this->travel(10)->minutes();
        $this->confirm(['confirmations' => [$this->item($a, takenAt: '2026-12-07T06:05:00Z'), $this->item($b)]])
            ->assertOk()->assertJsonCount(2, 'accepted');

        $this->assertSame(2, $this->confirmedCount());
        $this->assertSame('2026-12-07T05:02:13Z', $this->event($a)->taken_at->toIso8601ZuluString());

        $this->expectException(UniqueConstraintViolationException::class);
        $this->insertEvent($a, DoseEvent::STATUS_PENDING);
    }

    public function test_a_repeated_key_inside_one_batch_keeps_the_first_time(): void
    {
        $id = $this->createMedicine($this->follower, $this->profileModel);

        $this->confirm(['confirmations' => [$this->item($id), $this->item($id, takenAt: '2026-12-07T05:30:00Z')]])
            ->assertOk()->assertJsonCount(2, 'accepted');

        $this->assertSame(1, $this->confirmedCount());
        $this->assertSame('2026-12-07T05:02:13Z', $this->event($id)->taken_at->toIso8601ZuluString());
    }
}
