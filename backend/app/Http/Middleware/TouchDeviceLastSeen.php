<?php

namespace App\Http\Middleware;

use App\Models\Device;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class TouchDeviceLastSeen
{
    public function handle(Request $request, Closure $next): Response
    {
        $device = $request->user();

        if ($device instanceof Device
            && ($device->last_seen_at === null || $device->last_seen_at->lt(now()->subHour()))) {
            $now = now();
            Device::query()->whereKey($device->getKey())->toBase()->update(['last_seen_at' => $now]);
            $device->setAttribute('last_seen_at', $now);
            $device->syncOriginalAttribute('last_seen_at');
        }

        return $next($request);
    }
}
