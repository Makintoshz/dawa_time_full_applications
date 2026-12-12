<?php

namespace App\Console\Commands;

use App\Actions\Doses\MarkMissedDosesAction;
use App\Models\DoseEvent;
use Carbon\CarbonImmutable;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;

class EscalationReport extends Command
{
    protected $signature = 'doses:escalation-report';

    protected $description = 'Print the 7-day missed-dose notification latency and false-alert count';

    public function handle(): int
    {
        $now = CarbonImmutable::now()->utc();
        $since = $now->subDays(7);
        $grace = MarkMissedDosesAction::GRACE_MINUTES * 60;

        $notified = DB::table('dose_events')
            ->whereNotNull('missed_notified_at')
            ->where('missed_notified_at', '>=', $since->format('Y-m-d H:i:s'))
            ->orderBy('missed_notified_at')
            ->orderBy('id')
            ->get(['id', 'scheduled_at', 'missed_notified_at']);

        $lines = [];
        $latencies = [];
        foreach ($notified as $row) {
            $scheduled = CarbonImmutable::parse((string) $row->scheduled_at, 'UTC');
            $latency = CarbonImmutable::parse((string) $row->missed_notified_at, 'UTC')->getTimestamp()
                - ($scheduled->getTimestamp() + $grace);
            $latencies[] = $latency;
            $lines[] = sprintf('  %s  scheduled %s  latency %d s', $row->id, $scheduled->toIso8601ZuluString(), $latency);
        }

        $falseAlerts = DB::table('dose_events')
            ->where('status', DoseEvent::STATUS_TAKEN_LATE)
            ->whereNotNull('taken_at')
            ->where('scheduled_at', '>=', $since->format('Y-m-d H:i:s'))
            ->where('scheduled_at', '<=', $now->format('Y-m-d H:i:s'))
            ->get(['scheduled_at', 'taken_at'])
            ->filter(fn ($row) => CarbonImmutable::parse((string) $row->taken_at, 'UTC')->getTimestamp()
                <= CarbonImmutable::parse((string) $row->scheduled_at, 'UTC')->getTimestamp() + $grace)
            ->count();

        sort($latencies);
        $count = count($latencies);
        $p95 = $count === 0 ? 'n/a' : $latencies[(int) ceil(0.95 * $count) - 1].' s';
        $max = $count === 0 ? 'n/a' : $latencies[$count - 1].' s';

        $this->line('Escalation report, last 7 days (since '.$since->toIso8601ZuluString().')');
        $this->line("Missed doses notified: {$count}");
        $this->line("Notification latency p95: {$p95}");
        $this->line("Notification latency max: {$max}");
        foreach ($lines as $line) {
            $this->line($line);
        }
        $this->line("False alerts (taken_late within 30 min): {$falseAlerts}");

        return self::SUCCESS;
    }
}
