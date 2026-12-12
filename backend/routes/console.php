<?php

use App\Models\PairingCode;
use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Schedule;

Artisan::command('inspire', function () {
    $this->comment(Inspiring::quote());
})->purpose('Display an inspiring quote');

Schedule::command('model:prune', ['--model' => [PairingCode::class]])->hourly();

Schedule::command('doses:materialize')->everyMinute()->withoutOverlapping(5);
Schedule::command('doses:mark-missed')->everyMinute()->withoutOverlapping(5);

Schedule::command('lifecycle:purge')->daily()->withoutOverlapping(60);
