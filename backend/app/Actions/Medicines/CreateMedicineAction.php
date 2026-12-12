<?php

namespace App\Actions\Medicines;

use App\Actions\Doses\MaterializeDoseEventsAction;
use App\Models\Medicine;
use App\Models\ParentProfile;
use Illuminate\Support\Facades\DB;

class CreateMedicineAction
{
    public function __construct(
        private readonly RaiseSyncVersionAction $raise,
        private readonly MaterializeDoseEventsAction $materialize,
    ) {}

    public function execute(ParentProfile $profile, array $data): Medicine
    {
        return DB::transaction(function () use ($profile, $data) {
            $medicine = new Medicine([
                'name' => $data['name'],
                'dose' => $data['dose'],
                'food_relation' => $data['food_relation'],
                'start_date' => $data['start_date'],
                'end_date' => $data['end_date'] ?? null,
            ]);
            $medicine->parent_profile_id = $profile->id;
            $medicine->save();

            ReplaceDoseTimes::apply($medicine, $data['dose_times']);
            $this->materialize->forMedicine($medicine);
            $this->raise->execute($profile);

            return $medicine->load('doseTimes');
        });
    }
}
