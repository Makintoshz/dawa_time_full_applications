<?php

namespace App\Console\Commands;

use App\Actions\Doses\MarkMissedDosesAction;
use Illuminate\Console\Command;

class MarkMissedDoses extends Command
{
    protected $signature = 'doses:mark-missed';

    protected $description = 'Mark doses still pending 30 minutes after their time as missed and notify followers';

    public function handle(MarkMissedDosesAction $markMissed): int
    {
        $result = $markMissed->execute();
        $this->line("Marked {$result['marked']} dose events missed; sent {$result['pushed']} pushes.");

        return self::SUCCESS;
    }
}
