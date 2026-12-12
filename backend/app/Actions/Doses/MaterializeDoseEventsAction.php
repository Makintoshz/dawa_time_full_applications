<?php

namespace App\Actions\Doses;

use App\Models\DoseEvent;
use App\Models\Medicine;
use App\Models\ParentProfile;
use Carbon\CarbonImmutable;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;
use Throwable;

class MaterializeDoseEventsAction
{
    public const WINDOW_HOURS = 48;

    public function forAll(?CarbonImmutable $now = null): int
    {
        $now = $this->normalize($now);
        $inserted = 0;

        Medicine::query()
            ->whereNull('paused_at')
            ->with(['doseTimes', 'parentProfile'])
            ->chunkById(200, function (Collection $medicines) use ($now, &$inserted) {
                foreach ($medicines as $medicine) {
                    try {
                        $inserted += $this->fill($medicine, (string) $medicine->parentProfile?->timezone, $now);
                    } catch (Throwable $e) {
                        Log::warning('dose materialize failed', ['medicine_id' => $medicine->id, 'exception' => $e::class]);
                    }
                }
            });

        return $inserted;
    }

    public function forMedicine(Medicine $medicine, ?CarbonImmutable $now = null): void
    {
        $now = $this->normalize($now);
        $this->clearMedicine($medicine, $now);

        if ($this->isActive($medicine)) {
            $medicine->load('doseTimes');
            $profile = ParentProfile::query()->findOrFail($medicine->parent_profile_id);
            $this->fill($medicine, $profile->timezone, $now);
        }
    }

    public function forProfile(ParentProfile $profile, ?CarbonImmutable $now = null, ?string $previousTimezone = null): void
    {
        $now = $this->normalize($now);
        $done = $previousTimezone === null || $previousTimezone === '' ? [] : $this->settledSlots($profile, $previousTimezone, $now);

        DoseEvent::query()
            ->where('parent_profile_id', $profile->id)
            ->where('status', DoseEvent::STATUS_PENDING)
            ->where('scheduled_at', '>', $now->format('Y-m-d H:i:s'))
            ->delete();

        $medicines = Medicine::query()
            ->where('parent_profile_id', $profile->id)
            ->whereNull('paused_at')
            ->with('doseTimes')
            ->get();

        foreach ($medicines as $medicine) {
            $this->fill($medicine, $profile->timezone, $now, $done[$medicine->id] ?? []);
        }
    }

    private function settledSlots(ParentProfile $profile, string $previousTimezone, CarbonImmutable $now): array
    {
        $slots = [];
        DoseEvent::query()
            ->where('parent_profile_id', $profile->id)
            ->where('status', '!=', DoseEvent::STATUS_PENDING)
            ->where('scheduled_at', '>', $now->subDays(2)->format('Y-m-d H:i:s'))
            ->get(['medicine_id', 'scheduled_at'])
            ->each(function (DoseEvent $event) use (&$slots, $previousTimezone) {
                $local = CarbonImmutable::instance($event->scheduled_at)->setTimezone($previousTimezone)->format('Y-m-d H:i');
                $slots[$event->medicine_id][$local] = true;
            });

        return $slots;
    }

    public function clearMedicine(Medicine $medicine, ?CarbonImmutable $now = null): void
    {
        $now = $this->normalize($now);

        DoseEvent::query()
            ->where('medicine_id', $medicine->id)
            ->where('status', DoseEvent::STATUS_PENDING)
            ->where('scheduled_at', '>', $now->format('Y-m-d H:i:s'))
            ->delete();
    }

    private function isActive(Medicine $medicine): bool
    {
        return $medicine->paused_at === null && ! $medicine->trashed();
    }

    private function fill(Medicine $medicine, string $timezone, CarbonImmutable $now, array $skip = []): int
    {
        if (! $this->isActive($medicine) || $timezone === '') {
            return 0;
        }

        $times = $medicine->doseTimes->pluck('time')->map(fn ($time) => substr((string) $time, 0, 5))->all();
        if ($times === []) {
            return 0;
        }

        $windowEnd = $now->addHours(self::WINDOW_HOURS);
        $start = $medicine->start_date?->toDateString();
        $end = $medicine->end_date?->toDateString();
        $today = $now->setTimezone($timezone)->startOfDay();
        $stamp = $now->format('Y-m-d H:i:s');

        $rows = [];
        for ($offset = -1; $offset <= 2; $offset++) {
            $date = $today->addDays($offset)->toDateString();
            if (($start !== null && $date < $start) || ($end !== null && $date > $end)) {
                continue;
            }

            foreach ($times as $time) {
                if (isset($skip["{$date} {$time}"])) {
                    continue;
                }
                $at = CarbonImmutable::createFromFormat('Y-m-d H:i', "{$date} {$time}", $timezone)->utc();
                if ($at->lessThanOrEqualTo($now) || $at->greaterThan($windowEnd)) {
                    continue;
                }

                $rows[] = [
                    'id' => strtolower((string) Str::ulid()),
                    'parent_profile_id' => $medicine->parent_profile_id,
                    'medicine_id' => $medicine->id,
                    'scheduled_at' => $at->format('Y-m-d H:i:s'),
                    'status' => DoseEvent::STATUS_PENDING,
                    'taken_at' => null,
                    'created_at' => $stamp,
                    'updated_at' => $stamp,
                ];
            }
        }

        return $rows === [] ? 0 : DoseEvent::query()->insertOrIgnore($rows);
    }

    private function normalize(?CarbonImmutable $now): CarbonImmutable
    {
        return ($now ?? CarbonImmutable::now())->utc()->startOfMinute();
    }
}
