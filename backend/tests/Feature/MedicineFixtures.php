<?php

namespace Tests\Feature;

use App\Models\Device;
use App\Models\Follower;
use App\Models\ParentProfile;
use App\Services\Push\FcmClient;
use App\Services\Push\FcmResult;
use App\Services\Push\PushSignal;
use Illuminate\Http\UploadedFile;
use Illuminate\Testing\TestResponse;
use Throwable;

trait MedicineFixtures
{
    protected array $sent = [];

    protected ?Throwable $pushThrows = null;

    protected function fakePush(): void
    {
        $this->withoutDefer();
        $sent = &$this->sent;
        $throws = &$this->pushThrows;
        $this->app->instance(FcmClient::class, new class($sent, $throws) extends FcmClient
        {
            public function __construct(private array &$sent, private ?Throwable &$throws) {}

            public function send(Device $device, PushSignal $signal): FcmResult
            {
                if ($this->throws !== null) {
                    throw $this->throws;
                }
                $this->sent[] = ['device' => $device, 'signal' => $signal];

                return FcmResult::Sent;
            }
        });
    }

    protected function profile(string $timezone = 'Asia/Riyadh', int $version = 0): ParentProfile
    {
        return ParentProfile::create(['display_name' => 'الوالدة', 'timezone' => $timezone, 'sync_version' => $version]);
    }

    protected function linkedFollower(?ParentProfile $profile = null): Device
    {
        $device = Device::create(['role' => 'follower', 'platform' => 'ios', 'follower_id' => Follower::create()->id]);
        if ($profile !== null) {
            $device->follower->parentProfiles()->attach($profile->id);
        }

        return $device;
    }

    protected function parentDevice(?ParentProfile $profile = null): Device
    {
        return Device::create([
            'role' => 'parent',
            'platform' => 'android',
            'parent_profile_id' => $profile?->id,
            'timezone' => $profile?->timezone,
        ]);
    }

    protected function medicineBody(array $overrides = []): array
    {
        return array_merge([
            'name' => 'دواء الضغط',
            'dose' => 'حبة واحدة',
            'food_relation' => 'any',
            'start_date' => '2026-12-06',
            'end_date' => null,
            'dose_times' => ['08:00', '20:00'],
        ], $overrides);
    }

    protected function createMedicine(Device $follower, ParentProfile $profile, array $overrides = []): string
    {
        return $this->asDevice($follower)
            ->postJson("/api/v1/parent-profiles/{$profile->id}/medicines", $this->medicineBody($overrides))
            ->assertCreated()
            ->json('data.id');
    }

    protected function jpegWithExif(int $width = 40, int $height = 30): string
    {
        $image = imagecreatetruecolor($width, $height);
        imagefill($image, 0, 0, (int) imagecolorallocate($image, 200, 40, 40));
        ob_start();
        imagejpeg($image, null, 90);
        $jpeg = (string) ob_get_clean();

        $tiff = "MM\0*\0\0\0\x08".pack('n', 1).pack('nnNN', 0x8825, 4, 1, 26).pack('N', 0).pack('n', 0).pack('N', 0);
        $exif = "Exif\0\0".$tiff;

        return substr($jpeg, 0, 2)."\xFF\xE1".pack('n', strlen($exif) + 2).$exif.substr($jpeg, 2);
    }

    protected function exifJpegUpload(): UploadedFile
    {
        return UploadedFile::fake()->createWithContent('box.jpg', $this->jpegWithExif());
    }

    protected function pngUpload(): UploadedFile
    {
        return UploadedFile::fake()->image('box.png', 30, 20);
    }

    protected function uploadPhoto(Device $device, string $medicineId, ?UploadedFile $file): TestResponse
    {
        return $this->asDevice($device)->post(
            "/api/v1/medicines/{$medicineId}/photo",
            $file === null ? [] : ['photo' => $file],
            ['Accept' => 'application/json'],
        );
    }
}
