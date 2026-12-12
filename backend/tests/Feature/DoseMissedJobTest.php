<?php

namespace Tests\Feature;

use App\Actions\Doses\MarkMissedDosesAction;
use App\Models\Device;
use App\Models\DoseEvent;
use App\Models\Follower;
use App\Models\Medicine;
use App\Models\ParentProfile;
use App\Services\Push\PushSignalType;
use Illuminate\Console\Scheduling\Event;
use Illuminate\Console\Scheduling\Schedule;
use Illuminate\Database\Events\QueryExecuted;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use RuntimeException;
use Tests\TestCase;

class DoseMissedJobTest extends TestCase
{
    use MedicineFixtures, RefreshDatabase;

    private ParentProfile $profileModel;

    private Device $android;

    protected function setUp(): void
    {
        parent::setUp();
        $this->fakePush();
        $this->travelTo(Carbon::parse('2026-12-07T04:00:00Z'));
        $this->profileModel = $this->profile('Asia/Riyadh');
        $this->android = $this->follower('android', 'android-token', $this->profileModel);
    }

    private function follower(string $platform, ?string $token, ?ParentProfile $profile): Device
    {
        $device = Device::create(['role' => 'follower', 'platform' => $platform, 'push_token' => $token, 'follower_id' => Follower::create()->id]);
        if ($profile !== null) {
            $device->follower->parentProfiles()->attach($profile->id);
        }

        return $device;
    }

    private function medicine(?ParentProfile $profile = null): Medicine
    {
        $medicine = new Medicine(['name' => 'دواء الضغط', 'dose' => 'حبة واحدة', 'food_relation' => 'any', 'start_date' => '2026-12-01']);
        $medicine->parent_profile_id = ($profile ?? $this->profileModel)->id;
        $medicine->save();

        return $medicine;
    }

    private function pendingEvent(Medicine $medicine, string $scheduledAt = '2026-12-07T05:00:00Z', ?string $id = null): string
    {
        $id ??= strtolower((string) Str::ulid());
        DB::table('dose_events')->insert([
            'id' => $id,
            'parent_profile_id' => $medicine->parent_profile_id,
            'medicine_id' => $medicine->id,
            'scheduled_at' => Carbon::parse($scheduledAt)->format('Y-m-d H:i:s'),
            'status' => DoseEvent::STATUS_PENDING,
            'taken_at' => null,
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        return $id;
    }

    private function runJob(): void
    {
        $this->artisan('doses:mark-missed')->assertSuccessful();
    }

    private function pushedDevices(): array
    {
        return array_map(fn (array $s) => $s['device']->id, $this->sent);
    }

    public function test_marks_missed_at_t_plus_30_and_not_before(): void
    {
        $id = $this->pendingEvent($this->medicine());

        $this->travelTo(Carbon::parse('2026-12-07T05:29:59Z'));
        $this->runJob();
        $this->assertSame(DoseEvent::STATUS_PENDING, DoseEvent::find($id)->status);
        $this->assertSame([], $this->sent);

        $this->travelTo(Carbon::parse('2026-12-07T05:30:00Z'));
        $this->runJob();
        $event = DoseEvent::find($id);
        $this->assertSame(DoseEvent::STATUS_MISSED, $event->status);
        $this->assertSame('2026-12-07T05:30:00Z', $event->missed_notified_at->toIso8601ZuluString());
        $this->assertNull($event->taken_at);
        $this->assertSame([$this->android->id], $this->pushedDevices());
    }

    public function test_a_stale_event_is_marked_without_push(): void
    {
        $id = $this->pendingEvent($this->medicine(), '2026-12-06T21:00:00Z');

        $this->runJob();

        $event = DoseEvent::find($id);
        $this->assertSame(DoseEvent::STATUS_MISSED, $event->status);
        $this->assertNull($event->missed_notified_at);
        $this->assertSame([], $this->sent);
    }

    public function test_exactly_six_hours_is_still_notified(): void
    {
        $id = $this->pendingEvent($this->medicine(), '2026-12-06T22:00:00Z');

        $this->runJob();

        $this->assertNotNull(DoseEvent::find($id)->missed_notified_at);
        $this->assertCount(1, $this->sent);
    }

    public function test_one_push_per_slot_to_each_linked_follower_device_with_a_token(): void
    {
        $this->travelTo(Carbon::parse('2026-12-07T05:30:00Z'));
        $a = $this->medicine();
        $b = $this->medicine();
        [$first, $second] = strcmp($a->id, $b->id) < 0 ? [$a, $b] : [$b, $a];
        $secondEvent = $this->pendingEvent($second, id: '00000000000000000000000001');
        $firstEvent = $this->pendingEvent($first, id: '00000000000000000000000002');

        $ios = $this->follower('ios', 'ios-token', $this->profileModel);
        $this->follower('ios', null, $this->profileModel);
        $this->follower('android', '', $this->profileModel);
        $this->follower('android', 'unlinked-token', $this->profile());
        $parent = $this->parentDevice($this->profileModel);
        $parent->forceFill(['push_token' => 'parent-token'])->save();

        $this->runJob();

        $this->assertEqualsCanonicalizing([$this->android->id, $ios->id], $this->pushedDevices());
        foreach ($this->sent as $sent) {
            $this->assertSame(PushSignalType::DoseMissed, $sent['signal']->type);
            $this->assertSame([
                'type' => 'dose_missed',
                'profile_id' => $this->profileModel->id,
                'event_id' => $firstEvent,
            ], $sent['signal']->toData());
        }
        $this->assertSame(DoseEvent::STATUS_MISSED, DoseEvent::find($secondEvent)->status);
        $this->assertSame(DoseEvent::STATUS_MISSED, DoseEvent::find($firstEvent)->status);
    }

    public function test_separate_slots_and_profiles_push_separately(): void
    {
        $this->travelTo(Carbon::parse('2026-12-07T06:30:00Z'));
        $other = $this->profile();
        $otherFollower = $this->follower('android', 'other-token', $other);
        $this->pendingEvent($this->medicine(), '2026-12-07T05:00:00Z');
        $this->pendingEvent($this->medicine(), '2026-12-07T06:00:00Z');
        $this->pendingEvent($this->medicine($other), '2026-12-07T06:00:00Z');

        $this->runJob();

        $this->assertSame([$this->android->id, $this->android->id, $otherFollower->id], $this->pushedDevices());
    }

    public function test_a_second_run_sends_nothing(): void
    {
        $this->travelTo(Carbon::parse('2026-12-07T05:31:00Z'));
        $this->pendingEvent($this->medicine());
        $this->pendingEvent($this->medicine());

        $this->runJob();
        $this->runJob();

        $this->assertSame([$this->android->id], $this->pushedDevices());
    }

    public function test_a_run_started_while_another_is_sending_sends_nothing_more(): void
    {
        $this->travelTo(Carbon::parse('2026-12-07T05:31:00Z'));
        $this->pendingEvent($this->medicine());
        $this->pendingEvent($this->medicine(), '2026-12-07T05:01:00Z');
        $nested = false;
        DB::listen(function (QueryExecuted $query) use (&$nested) {
            if (! $nested && str_starts_with($query->sql, 'update') && str_contains($query->sql, 'dose_events')) {
                $nested = true;
                DB::afterCommit(fn () => app(MarkMissedDosesAction::class)->execute());
            }
        });

        $this->runJob();

        $this->assertTrue($nested);
        $this->assertSame([$this->android->id, $this->android->id], $this->pushedDevices());
        $this->assertSame(2, DoseEvent::query()->where('status', DoseEvent::STATUS_MISSED)->count());
    }

    public function test_a_confirmation_stored_first_is_left_unchanged(): void
    {
        $this->travelTo(Carbon::parse('2026-12-07T05:31:00Z'));
        $medicine = $this->medicine();
        $id = $this->pendingEvent($medicine);
        $confirmed = false;
        DB::listen(function (QueryExecuted $query) use (&$confirmed, $id) {
            if (! $confirmed && str_contains($query->sql, 'distinct')) {
                $confirmed = true;
                DB::table('dose_events')->where('id', $id)->update(['status' => DoseEvent::STATUS_TAKEN, 'taken_at' => '2026-12-07 05:20:00']);
            }
        });

        $this->runJob();

        $this->assertTrue($confirmed);
        $event = DoseEvent::find($id);
        $this->assertSame(DoseEvent::STATUS_TAKEN, $event->status);
        $this->assertNull($event->missed_notified_at);
        $this->assertSame([], $this->sent);
    }

    public function test_a_late_confirmation_turns_taken_late_with_no_second_push(): void
    {
        $this->travelTo(Carbon::parse('2026-12-07T05:30:00Z'));
        $medicine = $this->medicine();
        $id = $this->pendingEvent($medicine);
        $parent = $this->parentDevice($this->profileModel);
        $this->runJob();
        $this->assertCount(1, $this->sent);

        $this->asDevice($parent)->postJson('/api/v1/parent/doses/confirm', ['confirmations' => [
            ['medicine_id' => $medicine->id, 'scheduled_at' => '2026-12-07T05:00:00Z', 'taken_at' => '2026-12-07T05:29:00Z'],
        ]])->assertOk();
        $this->travel(1)->minutes();
        $this->runJob();

        $event = DoseEvent::find($id);
        $this->assertSame(DoseEvent::STATUS_TAKEN_LATE, $event->status);
        $this->assertSame('2026-12-07T05:30:00Z', $event->missed_notified_at->toIso8601ZuluString());
        $this->assertCount(1, $this->sent);
    }

    public function test_a_failed_send_keeps_the_event_missed_and_is_not_retried(): void
    {
        $this->travelTo(Carbon::parse('2026-12-07T05:30:00Z'));
        $id = $this->pendingEvent($this->medicine());
        $this->pushThrows = new RuntimeException('fcm down');

        $this->runJob();

        $this->assertSame(DoseEvent::STATUS_MISSED, DoseEvent::find($id)->status);
        $this->assertNotNull(DoseEvent::find($id)->missed_notified_at);

        $this->pushThrows = null;
        $this->travel(1)->minutes();
        $this->runJob();
        $this->assertSame([], $this->sent);
    }

    public function test_a_rolled_back_marking_sends_nothing_and_a_later_run_recovers(): void
    {
        $this->travelTo(Carbon::parse('2026-12-07T05:30:00Z'));
        $id = $this->pendingEvent($this->medicine());
        DB::statement("CREATE TRIGGER abort_missed BEFORE UPDATE ON dose_events WHEN NEW.status = 'missed' BEGIN SELECT RAISE(ABORT, 'boom'); END");

        $this->runJob();

        $this->assertSame(DoseEvent::STATUS_PENDING, DoseEvent::find($id)->status);
        $this->assertNull(DoseEvent::find($id)->missed_notified_at);
        $this->assertSame([], $this->sent);

        DB::statement('DROP TRIGGER abort_missed');
        $this->travel(1)->minutes();
        $this->runJob();
        $this->assertSame(DoseEvent::STATUS_MISSED, DoseEvent::find($id)->status);
        $this->assertCount(1, $this->sent);
    }

    public function test_both_tasks_are_scheduled_each_minute_without_overlap(): void
    {
        $events = collect(app(Schedule::class)->events());

        foreach (['doses:materialize', 'doses:mark-missed'] as $command) {
            $event = $events->first(fn (Event $e) => str_contains((string) $e->command, $command));
            $this->assertNotNull($event, $command);
            $this->assertSame('* * * * *', $event->expression);
            $this->assertTrue($event->withoutOverlapping);
            $this->assertSame(5, $event->expiresAt);
        }

        $this->artisan('schedule:list')->expectsOutputToContain('doses:materialize')->expectsOutputToContain('doses:mark-missed')->assertSuccessful();
    }
}
