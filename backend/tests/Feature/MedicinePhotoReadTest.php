<?php

namespace Tests\Feature;

use App\Models\Medicine;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class MedicinePhotoReadTest extends TestCase
{
    use MedicineFixtures, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->fakePush();
        Storage::fake('local');
        Storage::fake('public');
    }

    public function test_linked_follower_and_the_parent_device_read_the_stored_jpeg(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $parent = $this->parentDevice($profile);
        $id = $this->createMedicine($follower, $profile);
        $photoId = $this->uploadPhoto($follower, $id, $this->exifJpegUpload())->assertOk()->json('data.photo_id');
        $stored = Storage::disk('local')->get("photos/{$profile->id}/{$photoId}.jpg");

        foreach ([$follower, $parent] as $device) {
            $response = $this->asDevice($device)->get("/api/v1/medicines/{$id}/photo")->assertOk();
            $this->assertSame('image/jpeg', $response->headers->get('Content-Type'));
            $this->assertStringContainsString('no-store', (string) $response->headers->get('Cache-Control'));
            $this->assertSame($stored, $response->streamedContent());
        }
    }

    public function test_unlinked_no_photo_unknown_or_missing_file_answer_404(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $withPhoto = $this->createMedicine($follower, $profile);
        $withoutPhoto = $this->createMedicine($follower, $profile, ['name' => 'ب']);
        $photoId = $this->uploadPhoto($follower, $withPhoto, $this->pngUpload())->assertOk()->json('data.photo_id');

        $this->asDevice($this->linkedFollower())->getJson("/api/v1/medicines/{$withPhoto}/photo")
            ->assertNotFound()->assertJsonPath('error.code', 'not_found');
        $this->asDevice($this->parentDevice($this->profile()))->getJson("/api/v1/medicines/{$withPhoto}/photo")
            ->assertNotFound();
        $this->asDevice($follower)->getJson("/api/v1/medicines/{$withoutPhoto}/photo")->assertNotFound();
        $this->asDevice($follower)->getJson('/api/v1/medicines/01jzzzzzzzzzzzzzzzzzzzzzzz/photo')->assertNotFound();

        Storage::disk('local')->delete("photos/{$profile->id}/{$photoId}.jpg");
        $this->asDevice($follower)->getJson("/api/v1/medicines/{$withPhoto}/photo")->assertNotFound();
        $this->assertSame($photoId, Medicine::find($withPhoto)->photo_id);
    }

    public function test_responses_never_carry_a_photo_path_or_url(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $parent = $this->parentDevice($profile);
        $id = $this->createMedicine($follower, $profile);
        $this->uploadPhoto($follower, $id, $this->pngUpload())->assertOk();

        foreach ([
            $this->asDevice($follower)->getJson("/api/v1/medicines/{$id}")->getContent(),
            $this->asDevice($follower)->getJson("/api/v1/parent-profiles/{$profile->id}/medicines")->getContent(),
            $this->asDevice($parent)->getJson('/api/v1/parent/snapshot')->getContent(),
        ] as $body) {
            $this->assertStringNotContainsString('photos/', (string) $body);
            $this->assertStringNotContainsString('.jpg', (string) $body);
            $this->assertStringNotContainsString('http', (string) $body);
        }
    }
}
