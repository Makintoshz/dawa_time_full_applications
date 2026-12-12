<?php

use App\Http\Controllers\Install\InstallController;
use App\Http\Middleware\EnsureNotInstalled;
use App\Support\Install\InstallPaths;
use Illuminate\Support\Facades\Route;

Route::middleware(EnsureNotInstalled::class)->prefix('install')->group(function () {
    Route::get('/', [InstallController::class, 'requirements'])->name('install.requirements');
    Route::get('/settings', [InstallController::class, 'settings'])->name('install.settings');
    Route::post('/', [InstallController::class, 'install'])->name('install.run');
});

Route::get('/', function (InstallPaths $paths) {
    return $paths->isInstalled()
        ? response()->json(['name' => 'Dawa Time API', 'status' => 'ok'])
        : redirect('/install');
});
