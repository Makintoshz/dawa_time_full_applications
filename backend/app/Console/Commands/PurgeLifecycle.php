<?php

namespace App\Console\Commands;

use App\Actions\Lifecycle\PurgeInactiveDataAction;
use Illuminate\Console\Command;
use Illuminate\Support\Str;

class PurgeLifecycle extends Command
{
    protected $signature = 'lifecycle:purge {--dry-run : Report what would be purged without deleting anything}';

    protected $description = 'Purge parent profiles, followers and parent devices inactive for more than 30 days';

    public function handle(PurgeInactiveDataAction $purge): int
    {
        $dryRun = (bool) $this->option('dry-run');
        $result = $purge->execute($dryRun);

        $counts = sprintf(
            '%d %s, %d %s, %d %s.',
            $result['profiles'], Str::plural('profile', $result['profiles']),
            $result['followers'], Str::plural('follower', $result['followers']),
            $result['devices'], Str::plural('device', $result['devices']),
        );
        $this->line(($dryRun ? 'Dry run: would purge ' : 'Purged ').$counts);

        if ($result['failed'] > 0) {
            $this->error("{$result['failed']} item(s) failed; see the log.");

            return self::FAILURE;
        }

        return self::SUCCESS;
    }
}
