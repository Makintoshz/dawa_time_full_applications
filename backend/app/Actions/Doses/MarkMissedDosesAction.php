<?php

namespace App\Actions\Doses;

use App\Models\Device;
use App\Models\DoseEvent;
use App\Services\Push\FcmClient;
use App\Services\Push\PushSignal;
use App\Services\Push\PushSignalType;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Throwable;

class MarkMissedDosesAction
{
    public const GRACE_MINUTES = 30;

    public const STALE_HOURS = 6;

    public function __construct(private readonly FcmClient $fcm) {}

    public function execute(?CarbonImmutable $now = null): array
    {
        $now = ($now ?? CarbonImmutable::now())->utc();
        $cutoff = $now->subMinutes(self::GRACE_MINUTES)->format('Y-m-d H:i:s');

        $slots = DB::table('dose_events')
            ->where('status', DoseEvent::STATUS_PENDING)
            ->where('scheduled_at', '<=', $cutoff)
            ->select(['parent_profile_id', 'scheduled_at'])
            ->distinct()
            ->orderBy('scheduled_at')
            ->orderBy('parent_profile_id')
            ->get();

        $marked = 0;
        $pushed = 0;

        foreach ($slots as $slot) {
            $profileId = (string) $slot->parent_profile_id;
            $scheduledAt = CarbonImmutable::parse((string) $slot->scheduled_at, 'UTC');
            $notify = $now->lessThanOrEqualTo($scheduledAt->addHours(self::STALE_HOURS));

            try {
                $events = $this->markSlot($profileId, $scheduledAt, $now, $notify);
            } catch (Throwable $e) {
                Log::error('dose missed marking failed', ['exception' => $e::class]);

                continue;
            }

            $marked += count($events);

            if ($notify && $events !== []) {
                $pushed += $this->send($profileId, $events[0]);
            }
        }

        return ['marked' => $marked, 'pushed' => $pushed];
    }

    private function markSlot(string $profileId, CarbonImmutable $scheduledAt, CarbonImmutable $now, bool $notify): array
    {
        return DB::transaction(function () use ($profileId, $scheduledAt, $now, $notify): array {
            $rows = DoseEvent::query()
                ->where('parent_profile_id', $profileId)
                ->where('scheduled_at', $scheduledAt->format('Y-m-d H:i:s'))
                ->where('status', DoseEvent::STATUS_PENDING)
                ->orderBy('medicine_id')
                ->lockForUpdate()
                ->get(['id', 'medicine_id']);

            $stamp = $now->format('Y-m-d H:i:s');
            $marked = [];
            foreach ($rows as $row) {
                $affected = DoseEvent::query()
                    ->whereKey($row->id)
                    ->where('status', DoseEvent::STATUS_PENDING)
                    ->update([
                        'status' => DoseEvent::STATUS_MISSED,
                        'missed_notified_at' => $notify ? $stamp : null,
                        'updated_at' => $stamp,
                    ]);

                if ($affected === 1) {
                    $marked[] = (string) $row->id;
                }
            }

            return $marked;
        });
    }

    private function send(string $profileId, string $eventId): int
    {
        $devices = Device::query()
            ->where('role', Device::ROLE_FOLLOWER)
            ->whereNotNull('push_token')
            ->where('push_token', '!=', '')
            ->whereIn('follower_id', DB::table('follower_parent_profile')
                ->where('parent_profile_id', $profileId)
                ->select('follower_id'))
            ->orderBy('id')
            ->get();

        $signal = new PushSignal(PushSignalType::DoseMissed, $profileId, eventId: $eventId);
        $sent = 0;
        foreach ($devices as $device) {
            try {
                $this->fcm->send($device, $signal);
                $sent++;
            } catch (Throwable $e) {
                Log::warning('push failed: dose_missed signal', ['device_id' => $device->id, 'exception' => $e::class]);
            }
        }

        return $sent;
    }
}
