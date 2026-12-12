<?php

namespace App\Http\Resources;

use App\Models\Medicine;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class MedicineResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'parent_profile_id' => $this->parent_profile_id,
            'name' => $this->name,
            'dose' => $this->dose,
            'food_relation' => $this->food_relation,
            'start_date' => $this->start_date->toDateString(),
            'end_date' => $this->end_date?->toDateString(),
            'dose_times' => $this->doseTimeStrings(),
            'photo_id' => $this->photo_id,
            'paused' => $this->paused_at !== null,
            'updated_at' => $this->updated_at?->toIso8601ZuluString(),
        ];
    }
}
