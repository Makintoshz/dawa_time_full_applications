<?php

namespace Tests\Feature;

use App\Actions\Doses\MaterializeDoseEventsAction;
use App\Actions\Medicines\DeleteMedicineAction;
use App\Actions\Medicines\RaiseSyncVersionAction;
use App\Actions\Medicines\UpdateMedicineAction;
use App\Models\DoseTime;
use App\Models\Medicine;
use App\Models\ParentProfile;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Storage;
use RuntimeException;
use Tests\TestCase;

class MedicineDeleteTest extends TestCase
{
    use MedicineFixtures, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->fakePush();
        Storage::fake('local');
    }

    public function test_delete_keeps_the_rows_removes_the_photo_and_hides_the_medicine(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $parent = $this->parentDevice($profile);
        $id = $this->createMedicine($follower, $profile);
        $kept = $this->createMedicine($follower, $profile, ['name' => 'ب']);
        $photoId = $this->uploadPhoto($follower, $id, $this->pngUpload())->assertOk()->json('data.photo_id');
        $profile->forceFill(['sync_version' => 7])->save();
        $this->sent = [];

        $this->asDevice($follower)->deleteJson("/api/v1/medicines/{$id}")->assertNoContent();

        $row = Medicine::withTrashed()->find($id);
        $this->assertNotNull($row->deleted_at);
        $this->assertNull($row->photo_id);
        $this->assertSame(2, DoseTime::where('medicine_id', $id)->count());
        $this->assertFalse(Storage::disk('local')->exists("photos/{$profile->id}/{$photoId}.jpg"));
        $this->assertSame([], Storage::disk('local')->allFiles());

        $this->assertSame(8, $profile->fresh()->sync_version);
        $this->assertCount(1, $this->sent);
        $this->assertSame($parent->id, $this->sent[0]['device']->id);
        $this->assertSame(['type' => 'sync', 'profile_id' => $profile->id, 'v' => '8'], $this->sent[0]['signal']->toData());

        $this->asDevice($follower)->getJson("/api/v1/parent-profiles/{$profile->id}/medicines")
            ->assertOk()->assertJsonCount(1, 'data')->assertJsonPath('data.0.id', $kept);
        $this->asDevice($parent)->getJson('/api/v1/parent/snapshot')
            ->assertOk()->assertJsonCount(1, 'medicines')->assertJsonPath('medicines.0.id', $kept);

        $this->asDevice($follower)->getJson("/api/v1/medicines/{$id}")->assertNotFound();
        $this->asDevice($follower)->getJson("/api/v1/medicines/{$id}/photo")->assertNotFound();
        $this->asDevice($parent)->getJson("/api/v1/medicines/{$id}/photo")->assertNotFound();
        $this->asDevice($follower)->putJson("/api/v1/medicines/{$id}", $this->medicineBody())->assertNotFound();
        $this->asDevice($follower)->postJson("/api/v1/medicines/{$id}/pause")->assertNotFound();
        $this->asDevice($follower)->postJson("/api/v1/medicines/{$id}/resume")->assertNotFound();
        $this->uploadPhoto($follower, $id, $this->pngUpload())->assertNotFound();
        $this->asDevice($follower)->deleteJson("/api/v1/medicines/{$id}")->assertNotFound();

        $this->assertSame(8, $profile->fresh()->sync_version);
        $this->assertCount(1, $this->sent);
        $this->assertSame([], Storage::disk('local')->allFiles());
    }

    public function test_a_db_failure_keeps_the_photo_the_row_and_the_version(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $id = $this->createMedicine($follower, $profile);
        $photoId = $this->uploadPhoto($follower, $id, $this->pngUpload())->assertOk()->json('data.photo_id');
        $version = $profile->fresh()->sync_version;

        $this->app->instance(RaiseSyncVersionAction::class, new class extends RaiseSyncVersionAction
        {
            public function __construct() {}

            public function execute(ParentProfile $profile): int
            {
                throw new RuntimeException('db down');
            }
        });

        $this->asDevice($follower)->deleteJson("/api/v1/medicines/{$id}")->assertServerError();

        $medicine = Medicine::find($id);
        $this->assertNotNull($medicine);
        $this->assertSame($photoId, $medicine->photo_id);
        $this->assertSame(["photos/{$profile->id}/{$photoId}.jpg"], Storage::disk('local')->allFiles());
        $this->assertSame($version, $profile->fresh()->sync_version);
    }

    public function test_parent_device_gets_403_and_unlinked_follower_404(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $id = $this->createMedicine($follower, $profile);
        $version = $profile->fresh()->sync_version;

        $this->asDevice($this->parentDevice($profile))->deleteJson("/api/v1/medicines/{$id}")
            ->assertForbidden()->assertJsonPath('error.code', 'forbidden');
        $this->asDevice($this->linkedFollower())->deleteJson("/api/v1/medicines/{$id}")
            ->assertNotFound()->assertJsonPath('error.code', 'not_found');

        $this->assertNull(Medicine::find($id)->deleted_at);
        $this->assertSame($version, $profile->fresh()->sync_version);
    }

    public function test_an_edit_bound_before_a_concurrent_delete_answers_404_and_writes_nothing(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $id = $this->createMedicine($follower, $profile);
        $this->app->bind(UpdateMedicineAction::class, fn ($app) => new class($app->make(RaiseSyncVersionAction::class), $app->make(MaterializeDoseEventsAction::class)) extends UpdateMedicineAction
        {
            public function execute(Medicine $medicine, array $data): Medicine
            {
                app(DeleteMedicineAction::class)->execute($medicine);

                return parent::execute($medicine, $data);
            }
        });
        $version = $profile->fresh()->sync_version;

        $this->asDevice($follower)->putJson("/api/v1/medicines/{$id}", $this->medicineBody(['dose' => 'حبتين']))
            ->assertNotFound()->assertJsonPath('error.code', 'not_found');

        $row = Medicine::withTrashed()->find($id);
        $this->assertNotNull($row->deleted_at);
        $this->assertNotSame('حبتين', $row->dose);
        $this->assertSame(2, DoseTime::where('medicine_id', $id)->count());
        $this->assertSame($version + 1, $profile->fresh()->sync_version);
    }
}
