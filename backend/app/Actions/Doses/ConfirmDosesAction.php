<?php

namespace App\Actions\Doses;

use App\Models\Device;
use App\Models\DoseEvent;
use App\Models\Medicine;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Str;

class ConfirmDosesAction
{
    public function execute(Device $device, array $items): array
    {
        $profile = $device->parent_profile_id === null ? null : $device->parentProfile;
        abort_if($profile === null, 404);
        abort_unless(Gate::forUser($device)->allows('access', $profile), 404);

        return DB::transaction(function () use ($profile, $items): array {
            $ids = array_values(array_unique(array_map(fn (array $item) => (string) $item['medicine_id'], $items)));
            $own = array_flip(
                Medicine::withTrashed()
                    ->where('parent_profile_id', $profile->id)
                    ->whereIn('id', $ids)
                    ->pluck('id')
                    ->all()
            );

            $accepted = [];
            $ignored = [];
            $now = CarbonImmutable::now('UTC');

            foreach ($items as $item) {
                $medicineId = (string) $item['medicine_id'];
                $scheduled = CarbonImmutable::parse($item['scheduled_at'])->utc();
                $key = ['medicine_id' => $medicineId, 'scheduled_at' => $scheduled->toIso8601ZuluString()];

                if (! isset($own[$medicineId])) {
                    $ignored[] = $key;

                    continue;
                }

                $taken = CarbonImmutable::parse($item['taken_at'])->utc();
                if ($taken->greaterThan($now)) {
                    $taken = $now;
                }

                $inserted = DoseEvent::query()->insertOrIgnore([
                    'id' => strtolower((string) Str::ulid()),
                    'parent_profile_id' => $profile->id,
                    'medicine_id' => $medicineId,
                    'scheduled_at' => $scheduled->format('Y-m-d H:i:s'),
                    'status' => DoseEvent::STATUS_TAKEN,
                    'taken_at' => $taken->format('Y-m-d H:i:s'),
                    'created_at' => $now->format('Y-m-d H:i:s'),
                    'updated_at' => $now->format('Y-m-d H:i:s'),
                ]);

                if ($inserted === 0) {
                    $this->confirmExisting($medicineId, $scheduled, $taken);
                }

                $accepted[] = $key;
            }

            return ['accepted' => $accepted, 'ignored' => $ignored];
        });
    }

    private function confirmExisting(string $medicineId, CarbonImmutable $scheduled, CarbonImmutable $taken): void
    {
        $event = DoseEvent::query()
            ->where('medicine_id', $medicineId)
            ->where('scheduled_at', $scheduled->format('Y-m-d H:i:s'))
            ->lockForUpdate()
            ->first();

        if ($event === null) {
            return;
        }

        $status = match ($event->status) {
            DoseEvent::STATUS_PENDING => DoseEvent::STATUS_TAKEN,
            DoseEvent::STATUS_MISSED => DoseEvent::STATUS_TAKEN_LATE,
            default => null,
        };

        if ($status !== null) {
            $event->forceFill(['status' => $status, 'taken_at' => $taken])->save();
        }
    }
}
