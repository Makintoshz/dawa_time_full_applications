<?php

namespace Tests\Feature;

use App\Models\Device;
use App\Models\Medicine;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class ParentSnapshotTest extends TestCase
{
    use MedicineFixtures, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->fakePush();
    }

    public function test_paired_parent_gets_its_active_medicines(): void
    {
        $this->travelTo(Carbon::parse('2026-12-06T22:30:00Z'));
        $profile = $this->profile('Asia/Riyadh');
        $follower = $this->linkedFollower($profile);
        $parent = $this->parentDevice($profile);

        $current = $this->createMedicine($follower, $profile, ['dose_times' => ['20:00', '08:00']]);
        $this->travel(1)->seconds();
        $this->createMedicine($follower, $profile, ['name' => 'انتهى', 'start_date' => '2026-12-01', 'end_date' => '2026-12-06']);
        $this->travel(1)->seconds();
        $endsToday = $this->createMedicine($follower, $profile, ['name' => 'اليوم', 'start_date' => '2026-12-01', 'end_date' => '2026-12-07']);
        $this->travel(1)->seconds();
        $future = $this->createMedicine($follower, $profile, ['name' => 'بعدين', 'start_date' => '2027-01-01']);
        $this->travel(1)->seconds();
        $paused = $this->createMedicine($follower, $profile, ['name' => 'موقوف']);
        $this->travel(1)->seconds();
        $deleted = $this->createMedicine($follower, $profile, ['name' => 'محذوف']);
        Medicine::find($paused)->forceFill(['paused_at' => now()])->save();
        Medicine::find($deleted)->delete();
        $profile->forceFill(['sync_version' => 4])->save();

        $response = $this->asDevice($parent)->getJson('/api/v1/parent/snapshot')->assertOk();

        $response->assertExactJson([
            'id' => $profile->id,
            'display_name' => 'الوالدة',
            'timezone' => 'Asia/Riyadh',
            'sync_version' => 4,
            'medicines' => [
                [
                    'id' => $current, 'name' => 'دواء الضغط', 'dose' => 'حبة واحدة', 'food_relation' => 'any',
                    'start_date' => '2026-12-06', 'end_date' => null, 'dose_times' => ['08:00', '20:00'], 'photo_id' => null,
                ],
                [
                    'id' => $endsToday, 'name' => 'اليوم', 'dose' => 'حبة واحدة', 'food_relation' => 'any',
                    'start_date' => '2026-12-01', 'end_date' => '2026-12-07', 'dose_times' => ['08:00', '20:00'], 'photo_id' => null,
                ],
                [
                    'id' => $future, 'name' => 'بعدين', 'dose' => 'حبة واحدة', 'food_relation' => 'any',
                    'start_date' => '2027-01-01', 'end_date' => null, 'dose_times' => ['08:00', '20:00'], 'photo_id' => null,
                ],
            ],
        ]);
        $this->assertSame(5, Medicine::count());
        $this->assertSame(6, Medicine::withTrashed()->count());
    }

    public function test_reported_time_zone_is_stored_without_a_version_raise(): void
    {
        $profile = $this->profile('Asia/Riyadh', version: 3);
        $parent = $this->parentDevice($profile);

        $this->asDevice($parent)->getJson('/api/v1/parent/snapshot?timezone=Asia/Dubai')
            ->assertOk()
            ->assertJsonPath('timezone', 'Asia/Dubai')
            ->assertJsonPath('sync_version', 3)
            ->assertJsonPath('medicines', []);

        $fresh = $profile->fresh();
        $this->assertSame('Asia/Dubai', $fresh->timezone);
        $this->assertSame(3, $fresh->sync_version);
        $this->assertNull($fresh->sync_version_changed_at);
        $this->assertSame('Asia/Dubai', Device::find($parent->id)->timezone);
        $this->assertSame([], $this->sent);
    }

    public function test_invalid_time_zone_is_refused(): void
    {
        $profile = $this->profile('Asia/Riyadh');
        $parent = $this->parentDevice($profile);

        $this->asDevice($parent)->getJson('/api/v1/parent/snapshot?timezone=Mars/Olympus')
            ->assertUnprocessable()
            ->assertJsonPath('error.code', 'validation_failed')
            ->assertJsonValidationErrors(['timezone'], 'error.fields');

        $this->assertSame('Asia/Riyadh', $profile->fresh()->timezone);
    }

    public function test_unpaired_parent_gets_404_and_followers_403(): void
    {
        $profile = $this->profile();

        $this->asDevice($this->parentDevice())->getJson('/api/v1/parent/snapshot')
            ->assertNotFound()->assertJsonPath('error.code', 'not_found');
        $this->asDevice($this->linkedFollower($profile))->getJson('/api/v1/parent/snapshot')
            ->assertForbidden()->assertJsonPath('error.code', 'forbidden');
    }

    public function test_snapshot_carries_a_photo_id_that_changes_with_each_upload(): void
    {
        Storage::fake('local');
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $parent = $this->parentDevice($profile);
        $withPhoto = $this->createMedicine($follower, $profile);
        $this->travel(1)->seconds();
        $this->createMedicine($follower, $profile, ['name' => 'ب']);

        $old = $this->uploadPhoto($follower, $withPhoto, $this->pngUpload())->assertOk()->json('data.photo_id');
        $this->assertSame($old, $this->asDevice($parent)->getJson('/api/v1/parent/snapshot')->json('medicines.0.photo_id'));

        $new = $this->uploadPhoto($follower, $withPhoto, $this->exifJpegUpload())->assertOk()->json('data.photo_id');
        $snapshot = $this->asDevice($parent)->getJson('/api/v1/parent/snapshot')->assertOk()->json();

        $this->assertNotSame($old, $new);
        $this->assertSame($new, $snapshot['medicines'][0]['photo_id']);
        $this->assertNull($snapshot['medicines'][1]['photo_id']);
        $this->assertSame(4, $snapshot['sync_version']);
    }
}
