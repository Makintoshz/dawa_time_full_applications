<?php

namespace App\Console\Commands;

use App\Actions\Doses\MaterializeDoseEventsAction;
use Illuminate\Console\Command;

class MaterializeDoses extends Command
{
    protected $signature = 'doses:materialize';

    protected $description = 'Create pending dose events for the next 48 hours';

    public function handle(MaterializeDoseEventsAction $materialize): int
    {
        $inserted = $materialize->forAll();
        $this->line("Materialized {$inserted} dose events.");

        return self::SUCCESS;
    }
}
