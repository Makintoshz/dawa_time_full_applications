<?php

namespace App\Http\Middleware;

use App\Support\Install\InstallPaths;
use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\App;
use Symfony\Component\HttpFoundation\Response;

class EnsureNotInstalled
{
    public function __construct(private readonly InstallPaths $paths) {}

    public function handle(Request $request, Closure $next): Response
    {
        if ($this->paths->isInstalled()) {
            abort(404);
        }

        App::setLocale($request->query('lang') === 'ar' ? 'ar' : 'en');

        return $next($request);
    }
}
