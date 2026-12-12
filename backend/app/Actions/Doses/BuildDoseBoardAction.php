<?php

namespace App\Actions\Doses;

use App\Models\DoseEvent;
use App\Models\Medicine;
use App\Models\ParentProfile;
use Carbon\CarbonImmutable;
use Carbon\CarbonInterface;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;

class BuildDoseBoardAction
{
    public const WORST_RANK = [
        DoseEvent::STATUS_MISSED,
        DoseEvent::STATUS_PENDING,
        DoseEvent::STATUS_TAKEN_LATE,
        DoseEvent::STATUS_TAKEN,
    ];

    public function execute(ParentProfile $profile, CarbonInterface $now): array
    {
        [$local, $from, $to] = $this->window($profile, $now);

        $events = DoseEvent::with('medicine')
            ->where('parent_profile_id', $profile->id)
            ->where('scheduled_at', '>=', $from)
            ->where('scheduled_at', '<', $to)
            ->orderBy('scheduled_at')
            ->get();

        $rows = $events->map(fn (DoseEvent $event) => $this->row($event, $profile->timezone))->all();
        usort($rows, fn (array $a, array $b) => strcmp($a['scheduled_at'], $b['scheduled_at'])
            ?: strcmp($a['name'], $b['name']));

        return [
            'date' => $local->format('Y-m-d'),
            'timezone' => $profile->timezone,
            'doses' => array_values($rows),
        ];
    }

    public function todaySummaries(Collection $profiles, CarbonInterface $now): array
    {
        $summaries = [];
        foreach ($profiles as $profile) {
            [, $from, $to] = $this->window($profile, $now);

            $counts = DB::table('dose_events')
                ->where('parent_profile_id', $profile->id)
                ->where('scheduled_at', '>=', $from)
                ->where('scheduled_at', '<', $to)
                ->groupBy('status')
                ->select('status', DB::raw('count(*) as aggregate'))
                ->pluck('aggregate', 'status')
                ->map(fn ($count) => (int) $count)
                ->all();

            $worst = null;
            foreach (self::WORST_RANK as $status) {
                if (($counts[$status] ?? 0) > 0) {
                    $worst = $status;
                    break;
                }
            }

            $summaries[$profile->id] = [
                'taken' => ($counts[DoseEvent::STATUS_TAKEN] ?? 0) + ($counts[DoseEvent::STATUS_TAKEN_LATE] ?? 0),
                'total' => array_sum($counts),
                'worst' => $worst,
            ];
        }

        return $summaries;
    }

    private function window(ParentProfile $profile, CarbonInterface $now): array
    {
        $local = CarbonImmutable::instance($now)->setTimezone($profile->timezone);
        $from = $local->startOfDay()->utc()->format('Y-m-d H:i:s');
        $to = $local->addDay()->startOfDay()->utc()->format('Y-m-d H:i:s');

        return [$local, $from, $to];
    }

    private function row(DoseEvent $event, string $timezone): array
    {
        $medicine = $event->medicine;
        $scheduled = CarbonImmutable::instance($event->scheduled_at)->utc();

        return [
            'event_id' => $event->id,
            'medicine_id' => $event->medicine_id,
            'name' => $medicine->name,
            'dose' => $medicine->dose,
            'has_photo' => $medicine->photo_id !== null && ! $medicine->trashed(),
            'time' => $scheduled->setTimezone($timezone)->format('H:i'),
            'scheduled_at' => $scheduled->toIso8601ZuluString(),
            'status' => $event->status,
            'taken_at' => $event->taken_at === null ? null : CarbonImmutable::instance($event->taken_at)->utc()->toIso8601ZuluString(),
        ];
    }
}
