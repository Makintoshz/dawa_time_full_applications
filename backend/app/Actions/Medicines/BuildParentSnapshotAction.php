<?php

namespace App\Actions\Medicines;

use App\Actions\Doses\MaterializeDoseEventsAction;
use App\Models\Device;
use App\Models\Medicine;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\DB;

class BuildParentSnapshotAction
{
    public function __construct(private readonly MaterializeDoseEventsAction $materialize) {}

    public function execute(Device $device, ?string $timezone): array
    {
        $profile = $device->parent_profile_id === null ? null : $device->parentProfile;
        abort_if($profile === null, 404);

        if ($timezone !== null && $timezone !== '') {
            if ($profile->timezone !== $timezone) {
                DB::transaction(function () use ($profile, $timezone) {
                    $previous = $profile->timezone;
                    $profile->forceFill(['timezone' => $timezone])->save();
                    $this->materialize->forProfile($profile, null, $previous);
                });
            }
            if ($device->timezone !== $timezone) {
                $device->forceFill(['timezone' => $timezone])->save();
            }
        }

        $today = CarbonImmutable::now($profile->timezone)->toDateString();

        $medicines = $profile->medicines()
            ->with('doseTimes')
            ->whereNull('paused_at')
            ->where(fn ($query) => $query->whereNull('end_date')->orWhere('end_date', '>=', $today))
            ->get();

        return [
            'id' => $profile->id,
            'display_name' => $profile->display_name,
            'timezone' => $profile->timezone,
            'sync_version' => $profile->sync_version,
            'medicines' => $medicines->map(fn (Medicine $medicine) => [
                'id' => $medicine->id,
                'name' => $medicine->name,
                'dose' => $medicine->dose,
                'food_relation' => $medicine->food_relation,
                'start_date' => $medicine->start_date->toDateString(),
                'end_date' => $medicine->end_date?->toDateString(),
                'dose_times' => $medicine->doseTimeStrings(),
                'photo_id' => $medicine->photo_id,
            ])->values()->all(),
        ];
    }
}
