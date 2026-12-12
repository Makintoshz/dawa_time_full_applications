<?php

namespace App\Actions\Devices;

use App\Models\Device;
use App\Models\Follower;
use Illuminate\Support\Facades\DB;

class RegisterDeviceAction
{
    public function execute(array $data): array
    {
        return DB::transaction(function () use ($data) {
            $device = new Device([
                'role' => $data['role'],
                'platform' => $data['platform'],
                'locale' => $data['locale'] ?? null,
                'timezone' => $data['timezone'] ?? null,
            ]);

            if ($device->isFollower()) {
                $follower = Follower::create();
                $device->follower_id = $follower->id;
            }

            $device->save();

            return [
                'device' => $device,
                'token' => $device->createToken('device')->plainTextToken,
            ];
        });
    }
}
