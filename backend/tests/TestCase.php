<?php

namespace Tests;

use App\Models\Device;
use Illuminate\Foundation\Testing\TestCase as BaseTestCase;

abstract class TestCase extends BaseTestCase
{
    private array $deviceTokens = [];

    protected function asDevice(Device $device): static
    {
        $this->app['auth']->forgetGuards();
        $this->deviceTokens[$device->id] ??= $device->createToken('device')->plainTextToken;

        return $this->withToken($this->deviceTokens[$device->id]);
    }
}
