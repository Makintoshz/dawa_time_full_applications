<?php

namespace App\Providers;

use App\Models\PersonalAccessToken;
use App\Support\Install\DatabaseConnector;
use App\Support\Install\InstallPaths;
use App\Support\Install\MysqlDatabaseConnector;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;
use Laravel\Sanctum\Sanctum;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        $this->app->singleton(InstallPaths::class, fn () => InstallPaths::defaults());
        $this->app->bind(DatabaseConnector::class, MysqlDatabaseConnector::class);
    }

    public function boot(): void
    {
        Sanctum::usePersonalAccessTokenModel(PersonalAccessToken::class);

        RateLimiter::for('register', fn (Request $request) => Limit::perHour(10)->by($request->ip()));

        RateLimiter::for('pairing', fn (Request $request) => Limit::perMinute(20)
            ->by('device:'.($request->user()?->getAuthIdentifier() ?? $request->ip())));

        RateLimiter::for('upload', fn (Request $request) => Limit::perHour(30)
            ->by('device:'.($request->user()?->getAuthIdentifier() ?? $request->ip())));
    }
}
