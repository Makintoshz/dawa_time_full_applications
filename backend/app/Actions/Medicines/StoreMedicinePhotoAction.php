<?php

namespace App\Actions\Medicines;

use App\Exceptions\ApiException;
use App\Models\Medicine;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Throwable;

class StoreMedicinePhotoAction
{
    public const MAX_SIDE = 8000;

    public const MAX_PIXELS = 40_000_000;

    public function __construct(private readonly RaiseSyncVersionAction $raise) {}

    public function execute(Medicine $medicine, UploadedFile $file): Medicine
    {
        $jpeg = $this->reencode((string) $file->get());

        $photoId = strtolower((string) Str::ulid());
        $disk = Storage::disk('local');
        $path = Medicine::photoPathFor($medicine->parent_profile_id, $photoId);
        $disk->put($path, $jpeg);

        try {
            $oldPath = DB::transaction(function () use ($medicine, $photoId) {
                $locked = Medicine::query()->whereKey($medicine->id)->lockForUpdate()->firstOrFail();
                $oldPath = $locked->photoPath();
                $locked->forceFill(['photo_id' => $photoId])->save();
                $this->raise->execute($medicine->parentProfile);

                return $oldPath;
            });
        } catch (Throwable $e) {
            $disk->delete($path);

            throw $e;
        }

        if ($oldPath !== null) {
            $disk->delete($oldPath);
        }

        return $medicine->refresh()->load('doseTimes');
    }

    private function reencode(string $bytes): string
    {
        $size = $bytes === '' ? false : @getimagesizefromstring($bytes);
        if ($size === false || $size[0] < 1 || $size[1] < 1
            || $size[0] > self::MAX_SIDE || $size[1] > self::MAX_SIDE
            || $size[0] * $size[1] > self::MAX_PIXELS) {
            throw ApiException::photoUnreadable();
        }

        $image = @imagecreatefromstring($bytes);
        if ($image === false) {
            throw ApiException::photoUnreadable();
        }

        imageinterlace($image, false);
        ob_start();
        imagejpeg($image, null, 85);
        $jpeg = (string) ob_get_clean();

        return $jpeg;
    }
}
