<?php

namespace App\Actions\Medicines;

use App\Actions\Doses\MaterializeDoseEventsAction;
use App\Models\Medicine;
use Illuminate\Support\Facades\DB;

class UpdateMedicineAction
{
    public function __construct(
        private readonly RaiseSyncVersionAction $raise,
        private readonly MaterializeDoseEventsAction $materialize,
    ) {}

    public function execute(Medicine $medicine, array $data): Medicine
    {
        return DB::transaction(function () use ($medicine, $data) {
            $medicine = Medicine::query()->whereKey($medicine->id)->lockForUpdate()->firstOrFail();
            $medicine->fill([
                'name' => $data['name'],
                'dose' => $data['dose'],
                'food_relation' => $data['food_relation'],
                'start_date' => $data['start_date'],
                'end_date' => $data['end_date'] ?? null,
            ]);
            $medicine->updated_at = now();
            $medicine->save();

            ReplaceDoseTimes::apply($medicine, $data['dose_times']);
            $this->materialize->forMedicine($medicine);
            $this->raise->execute($medicine->parentProfile);

            return $medicine->load('doseTimes');
        });
    }
}
