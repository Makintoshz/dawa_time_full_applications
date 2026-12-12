<?php

namespace Tests\Feature;

use App\Actions\Medicines\RaiseSyncVersionAction;
use App\Models\Medicine;
use App\Models\ParentProfile;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Storage;
use RuntimeException;
use Tests\TestCase;

class MedicinePhotoUploadTest extends TestCase
{
    use MedicineFixtures, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->fakePush();
        Storage::fake('local');
        Storage::fake('public');
    }

    public function test_upload_stores_an_exif_free_jpeg_and_replace_deletes_the_old_file(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $id = $this->createMedicine($follower, $profile);
        $this->assertStringContainsString("Exif\0\0", $this->jpegWithExif());

        $first = $this->uploadPhoto($follower, $id, $this->exifJpegUpload())
            ->assertOk()
            ->assertJsonPath('data.id', $id)
            ->assertJsonPath('data.name', 'دواء الضغط')
            ->json('data.photo_id');

        $this->assertIsString($first);
        $this->assertMatchesRegularExpression('/^[0-9a-z]{26}$/', $first);
        $disk = Storage::disk('local');
        $this->assertSame(["photos/{$profile->id}/{$first}.jpg"], $disk->allFiles());
        $stored = $disk->get("photos/{$profile->id}/{$first}.jpg");
        $this->assertSame(IMAGETYPE_JPEG, getimagesizefromstring($stored)[2]);
        $this->assertStringNotContainsString("Exif\0\0", $stored);

        $second = $this->uploadPhoto($follower, $id, $this->pngUpload())
            ->assertOk()
            ->json('data.photo_id');

        $this->assertNotSame($first, $second);
        $this->assertSame(["photos/{$profile->id}/{$second}.jpg"], $disk->allFiles());
        $this->assertSame(IMAGETYPE_JPEG, getimagesizefromstring($disk->get("photos/{$profile->id}/{$second}.jpg"))[2]);
        $this->assertSame($second, Medicine::find($id)->photo_id);
        $this->assertSame([], Storage::disk('public')->allFiles());
    }

    public function test_upload_raises_the_version_once_and_pushes_one_sync(): void
    {
        $profile = $this->profile(version: 4);
        $follower = $this->linkedFollower($profile);
        $parent = $this->parentDevice($profile);
        $id = $this->createMedicine($follower, $profile);
        $this->assertSame(5, $profile->fresh()->sync_version);
        $this->sent = [];

        $this->travelTo(Carbon::parse('2026-12-06T10:00:00Z'));
        $this->uploadPhoto($follower, $id, $this->exifJpegUpload())->assertOk();

        $fresh = $profile->fresh();
        $this->assertSame(6, $fresh->sync_version);
        $this->assertSame('2026-12-06T10:00:00Z', $fresh->sync_version_changed_at->toIso8601ZuluString());
        $this->assertCount(1, $this->sent);
        $this->assertSame($parent->id, $this->sent[0]['device']->id);
        $this->assertSame(['type' => 'sync', 'profile_id' => $profile->id, 'v' => '6'], $this->sent[0]['signal']->toData());
    }

    public function test_too_big_wrong_type_or_missing_photo_is_rejected_and_keeps_the_old_one(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $id = $this->createMedicine($follower, $profile);
        $photoId = $this->uploadPhoto($follower, $id, $this->exifJpegUpload())->assertOk()->json('data.photo_id');
        $version = $profile->fresh()->sync_version;
        $files = Storage::disk('local')->allFiles();

        foreach ([
            UploadedFile::fake()->create('big.jpg', 6144, 'image/jpeg'),
            UploadedFile::fake()->image('a.gif'),
            null,
        ] as $file) {
            $this->uploadPhoto($follower, $id, $file)
                ->assertUnprocessable()
                ->assertJsonPath('error.code', 'validation_failed')
                ->assertJsonValidationErrors(['photo'], 'error.fields');
        }

        $this->assertSame($photoId, Medicine::find($id)->photo_id);
        $this->assertSame($files, Storage::disk('local')->allFiles());
        $this->assertSame($version, $profile->fresh()->sync_version);
    }

    public function test_an_undecodable_heic_answers_photo_unreadable_and_stores_nothing(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $id = $this->createMedicine($follower, $profile);
        $version = $profile->fresh()->sync_version;

        $heic = UploadedFile::fake()->createWithContent('box.heic', "\0\0\0\x18ftypheic\0\0\0\0mif1heic");

        $this->uploadPhoto($follower, $id, $heic)
            ->assertUnprocessable()
            ->assertJsonPath('error.code', 'photo_unreadable');

        $this->assertNull(Medicine::find($id)->photo_id);
        $this->assertSame([], Storage::disk('local')->allFiles());
        $this->assertSame($version, $profile->fresh()->sync_version);
    }

    public function test_a_small_file_with_huge_dimensions_answers_photo_unreadable_without_decoding(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $id = $this->createMedicine($follower, $profile);
        $version = $profile->fresh()->sync_version;

        foreach ([
            $this->grayPng(20000, 20000, withData: false),
            $this->grayPng(8001, 1),
            $this->grayPng(6400, 6300),
        ] as $png) {
            $this->uploadPhoto($follower, $id, UploadedFile::fake()->createWithContent('huge.png', $png))
                ->assertUnprocessable()
                ->assertJsonPath('error.code', 'photo_unreadable');
        }

        $this->assertNull(Medicine::find($id)->photo_id);
        $this->assertSame([], Storage::disk('local')->allFiles());
        $this->assertSame($version, $profile->fresh()->sync_version);
    }

    private function grayPng(int $width, int $height, bool $withData = true): string
    {
        $chunk = fn (string $type, string $data): string => pack('N', strlen($data)).$type.$data.pack('N', crc32($type.$data));
        $png = "\x89PNG\r\n\x1a\n".$chunk('IHDR', pack('NNCCCCC', $width, $height, 8, 0, 0, 0, 0));
        if ($withData) {
            $png .= $chunk('IDAT', gzcompress(str_repeat("\0", $height * ($width + 1)), 9));
        }

        return $png.$chunk('IEND', '');
    }

    public function test_a_db_failure_deletes_the_new_file_and_keeps_the_old_one(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $id = $this->createMedicine($follower, $profile);
        $photoId = $this->uploadPhoto($follower, $id, $this->exifJpegUpload())->assertOk()->json('data.photo_id');

        $this->app->instance(RaiseSyncVersionAction::class, new class extends RaiseSyncVersionAction
        {
            public function __construct() {}

            public function execute(ParentProfile $profile): int
            {
                throw new RuntimeException('db down');
            }
        });

        $this->uploadPhoto($follower, $id, $this->pngUpload())->assertServerError();

        $this->assertSame($photoId, Medicine::find($id)->photo_id);
        $this->assertSame(["photos/{$profile->id}/{$photoId}.jpg"], Storage::disk('local')->allFiles());
    }

    public function test_the_31st_upload_in_an_hour_from_one_device_is_limited(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $id = $this->createMedicine($follower, $profile);

        for ($i = 0; $i < 30; $i++) {
            $this->uploadPhoto($follower, $id, $this->pngUpload())->assertOk();
        }
        $this->uploadPhoto($follower, $id, $this->pngUpload())
            ->assertStatus(429)
            ->assertJsonPath('error.code', 'too_many_requests');

        $this->uploadPhoto($this->linkedFollower($profile), $id, $this->pngUpload())->assertOk();
        $this->assertCount(1, Storage::disk('local')->allFiles());
    }

    public function test_parent_device_gets_403_and_unlinked_follower_404(): void
    {
        $profile = $this->profile();
        $follower = $this->linkedFollower($profile);
        $id = $this->createMedicine($follower, $profile);

        $this->uploadPhoto($this->parentDevice($profile), $id, $this->pngUpload())
            ->assertForbidden()->assertJsonPath('error.code', 'forbidden');
        $this->uploadPhoto($this->linkedFollower(), $id, $this->pngUpload())
            ->assertNotFound()->assertJsonPath('error.code', 'not_found');
        $this->uploadPhoto($this->linkedFollower(), $id, null)->assertNotFound();
        $this->uploadPhoto($follower, '01jzzzzzzzzzzzzzzzzzzzzzzz', $this->pngUpload())->assertNotFound();

        $this->assertNull(Medicine::find($id)->photo_id);
        $this->assertSame([], Storage::disk('local')->allFiles());
    }
}
