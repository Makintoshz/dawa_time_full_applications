<?php

namespace App\Actions\Medicines;

use App\Actions\Doses\MaterializeDoseEventsAction;
use App\Models\Medicine;
use Illuminate\Support\Facades\DB;

class SetMedicinePausedAction
{
    public function __construct(
        private readonly RaiseSyncVersionAction $raise,
        private readonly MaterializeDoseEventsAction $materialize,
    ) {}

    public function execute(Medicine $medicine, bool $paused): Medicine
    {
        return DB::transaction(function () use ($medicine, $paused) {
            $locked = Medicine::query()->whereKey($medicine->id)->lockForUpdate()->firstOrFail();

            if (($locked->paused_at !== null) !== $paused) {
                $locked->forceFill(['paused_at' => $paused ? now() : null])->save();
                $this->materialize->forMedicine($locked);
                $this->raise->execute($medicine->parentProfile);
            }

            return $locked->load('doseTimes');
        });
    }
}
