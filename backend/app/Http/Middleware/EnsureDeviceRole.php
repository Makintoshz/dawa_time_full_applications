<?php

namespace App\Http\Middleware;

use App\Models\Device;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class EnsureDeviceRole
{
    public function handle(Request $request, Closure $next, string $role): Response
    {
        $device = $request->user();

        if (! $device instanceof Device || $device->role !== $role) {
            abort(403);
        }

        return $next($request);
    }
}
