<?php

namespace Tests\Feature;

use App\Models\DoseTime;
use App\Models\Medicine;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class MedicineCrudTest extends TestCase
{
    use MedicineFixtures, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->fakePush();
    }

    public function test_follower_creates_then_edits_a_medicine(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);

        $created = $this->asDevice($follower)
            ->postJson("/api/v1/parent-profiles/{$profile->id}/medicines", $this->medicineBody())
            ->assertCreated()
            ->assertJsonPath('data.parent_profile_id', $profile->id)
            ->assertJsonPath('data.name', 'دواء الضغط')
            ->assertJsonPath('data.dose', 'حبة واحدة')
            ->assertJsonPath('data.food_relation', 'any')
            ->assertJsonPath('data.start_date', '2026-12-06')
            ->assertJsonPath('data.end_date', null)
            ->assertJsonPath('data.dose_times', ['08:00', '20:00'])
            ->json('data');
        $this->assertSame(
            ['id', 'parent_profile_id', 'name', 'dose', 'food_relation', 'start_date', 'end_date', 'dose_times', 'photo_id', 'paused', 'updated_at'],
            array_keys($created),
        );

        $this->asDevice($follower)
            ->putJson("/api/v1/medicines/{$created['id']}", $this->medicineBody([
                'dose_times' => ['21:00', '08:00'],
                'end_date' => '2026-12-31',
                'food_relation' => 'after',
            ]))
            ->assertOk()
            ->assertJsonPath('data.dose_times', ['08:00', '21:00'])
            ->assertJsonPath('data.end_date', '2026-12-31')
            ->assertJsonPath('data.food_relation', 'after');

        $this->assertSame(
            ['08:00', '21:00'],
            DoseTime::where('medicine_id', $created['id'])->orderBy('time')->pluck('time')->all(),
        );
        $this->assertSame($profile->id, Medicine::sole()->parent_profile_id);
    }

    public function test_show_and_list_in_creation_order(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $first = $this->createMedicine($follower, $profile, ['name' => 'أ']);
        $this->travel(1)->seconds();
        $second = $this->createMedicine($follower, $profile, ['name' => 'ب', 'dose_times' => ['22:00', '06:30']]);

        $this->asDevice($follower)->getJson("/api/v1/parent-profiles/{$profile->id}/medicines")
            ->assertOk()
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('data.0.id', $first)
            ->assertJsonPath('data.1.id', $second)
            ->assertJsonPath('data.1.dose_times', ['06:30', '22:00']);

        $this->asDevice($follower)->getJson("/api/v1/medicines/{$second}")
            ->assertOk()
            ->assertJsonPath('data.id', $second)
            ->assertJsonPath('data.name', 'ب');
    }

    public function test_two_followers_share_one_medicine_and_last_save_wins(): void
    {
        $profile = $this->profile();
        $a = $this->linkedFollower($profile);
        $b = $this->linkedFollower($profile);

        $id = $this->createMedicine($a, $profile);
        $this->asDevice($b)->putJson("/api/v1/medicines/{$id}", $this->medicineBody(['dose' => 'حبتين']))->assertOk();
        $this->asDevice($a)->putJson("/api/v1/medicines/{$id}", $this->medicineBody(['dose' => 'نص حبة']))->assertOk();

        foreach ([$a, $b] as $follower) {
            $this->asDevice($follower)->getJson("/api/v1/parent-profiles/{$profile->id}/medicines")
                ->assertOk()
                ->assertJsonCount(1, 'data')
                ->assertJsonPath('data.0.dose', 'نص حبة');
        }
    }

    public function test_validation_rules(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $url = "/api/v1/parent-profiles/{$profile->id}/medicines";

        $cases = [
            'name' => ['name' => ''],
            'dose' => ['dose' => str_repeat('ب', 101)],
            'food_relation' => ['food_relation' => 'x'],
            'end_date' => ['start_date' => '2026-12-10', 'end_date' => '2026-12-09'],
        ];
        foreach ($cases as $field => $override) {
            $this->asDevice($follower)->postJson($url, $this->medicineBody($override))
                ->assertUnprocessable()
                ->assertJsonPath('error.code', 'validation_failed')
                ->assertJsonValidationErrors([$field], 'error.fields');
        }

        $this->asDevice($follower)->postJson($url, $this->medicineBody(['dose_times' => []]))
            ->assertUnprocessable()->assertJsonValidationErrors(['dose_times'], 'error.fields');

        $thirteen = array_map(fn (int $h) => sprintf('%02d:00', $h), range(0, 12));
        $this->asDevice($follower)->postJson($url, $this->medicineBody(['dose_times' => $thirteen]))
            ->assertUnprocessable()->assertJsonValidationErrors(['dose_times'], 'error.fields');

        $this->asDevice($follower)->postJson($url, $this->medicineBody(['dose_times' => ['08:00', '08:00']]))
            ->assertUnprocessable()->assertJsonValidationErrors(['dose_times.0'], 'error.fields');

        $this->asDevice($follower)->postJson($url, $this->medicineBody(['dose_times' => ['8:0']]))
            ->assertUnprocessable()->assertJsonValidationErrors(['dose_times.0'], 'error.fields');

        $this->asDevice($follower)->postJson($url, $this->medicineBody(['dose' => str_repeat('ب', 100)]))->assertCreated();

        $twelve = array_slice($thirteen, 0, 12);
        $this->asDevice($follower)->postJson($url, $this->medicineBody(['dose_times' => $twelve]))->assertCreated();

        $this->assertSame(2, Medicine::count());
    }

    public function test_put_validation_keeps_the_row(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $id = $this->createMedicine($follower, $profile);

        $this->asDevice($follower)->putJson("/api/v1/medicines/{$id}", $this->medicineBody(['name' => '', 'dose_times' => []]))
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['name', 'dose_times'], 'error.fields');

        $this->assertSame('دواء الضغط', Medicine::sole()->name);
        $this->assertSame(2, DoseTime::count());
    }
}
