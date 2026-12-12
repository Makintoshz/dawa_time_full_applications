<?php

use App\Exceptions\ApiExceptionRenderer;
use App\Http\Middleware\EnsureDeviceRole;
use App\Http\Middleware\RequireHttps;
use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        api: __DIR__.'/../routes/api.php',
        commands: __DIR__.'/../routes/console.php',
        health: '/up',
        then: function () {
            Route::group([], base_path('routes/install.php'));
        },
    )
    ->withMiddleware(function (Middleware $middleware): void {
        $middleware->trimStrings(except: ['db_password']);

        $middleware->api(prepend: [RequireHttps::class]);

        $middleware->redirectGuestsTo(fn () => null);

        $middleware->alias(['role' => EnsureDeviceRole::class]);
    })
    ->withExceptions(function (Exceptions $exceptions): void {
        $exceptions->shouldRenderJsonWhen(
            fn (Request $request) => $request->is('api/*') || $request->expectsJson(),
        );
        $exceptions->render(
            fn (Throwable $e, Request $request) => (new ApiExceptionRenderer)($e, $request),
        );
    })->create();
