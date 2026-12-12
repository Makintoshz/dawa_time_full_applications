<?php

use App\Http\Controllers\Api\V1\DeviceController;
use App\Http\Controllers\Api\V1\DoseConfirmationController;
use App\Http\Controllers\Api\V1\MedicineController;
use App\Http\Controllers\Api\V1\MedicinePhotoController;
use App\Http\Controllers\Api\V1\PairingController;
use App\Http\Controllers\Api\V1\ParentProfileController;
use App\Http\Controllers\Api\V1\ParentSyncController;
use App\Http\Middleware\TouchDeviceLastSeen;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function () {
    Route::post('devices', [DeviceController::class, 'store'])->middleware('throttle:register');

    Route::middleware(['auth:sanctum', TouchDeviceLastSeen::class])->group(function () {
        Route::get('devices/me', [DeviceController::class, 'me']);
        Route::put('devices/me/push-token', [DeviceController::class, 'updatePushToken']);
        Route::delete('devices/me', [DeviceController::class, 'destroy']);

        Route::middleware('role:parent')->group(function () {
            Route::post('pairing/codes', [PairingController::class, 'store'])->middleware('throttle:pairing');
            Route::get('pairing/codes/{pairingCode}', [PairingController::class, 'show']);

            Route::get('parent/snapshot', [ParentSyncController::class, 'snapshot']);
            Route::post('parent/sync-ack', [ParentSyncController::class, 'ack']);

            Route::post('parent/doses/confirm', [DoseConfirmationController::class, 'store']);
        });

        Route::middleware('role:follower')->group(function () {
            Route::post('pairing/inspect', [PairingController::class, 'inspect'])->middleware('throttle:pairing');
            Route::post('pairing/claim', [PairingController::class, 'claim'])->middleware('throttle:pairing');
            Route::get('parent-profiles', [ParentProfileController::class, 'index']);
            Route::delete('parent-profiles/{parentProfile}/follow', [ParentProfileController::class, 'unfollow']);

            Route::post('parent-profiles/{parentProfile}/medicines', [MedicineController::class, 'store']);
            Route::put('medicines/{medicine}', [MedicineController::class, 'update']);
            Route::post('medicines/{medicine}/pause', [MedicineController::class, 'pause']);
            Route::post('medicines/{medicine}/resume', [MedicineController::class, 'resume']);
            Route::delete('medicines/{medicine}', [MedicineController::class, 'destroy']);
            Route::post('medicines/{medicine}/photo', [MedicinePhotoController::class, 'store'])->middleware('throttle:upload');
        });

        Route::get('parent-profiles/{parentProfile}', [ParentProfileController::class, 'show']);
        Route::get('parent-profiles/{parentProfile}/board', [ParentProfileController::class, 'board']);
        Route::get('parent-profiles/{parentProfile}/medicines', [MedicineController::class, 'index']);
        Route::get('medicines/{medicine}', [MedicineController::class, 'show']);
        Route::get('medicines/{medicine}/photo', [MedicinePhotoController::class, 'show']);
    });
});
