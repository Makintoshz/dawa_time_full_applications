<?php

namespace App\Actions\Medicines;

use App\Actions\Doses\MaterializeDoseEventsAction;
use App\Models\Medicine;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;

class DeleteMedicineAction
{
    public function __construct(
        private readonly RaiseSyncVersionAction $raise,
        private readonly MaterializeDoseEventsAction $materialize,
    ) {}

    public function execute(Medicine $medicine): void
    {
        $photoPath = DB::transaction(function () use ($medicine) {
            $locked = Medicine::query()->whereKey($medicine->id)->lockForUpdate()->firstOrFail();
            $photoPath = $locked->photoPath();
            $locked->forceFill(['photo_id' => null])->save();
            $locked->delete();
            $this->materialize->forMedicine($locked);
            $this->raise->execute($medicine->parentProfile);

            return $photoPath;
        });

        if ($photoPath !== null) {
            Storage::disk('local')->delete($photoPath);
        }
    }
}
