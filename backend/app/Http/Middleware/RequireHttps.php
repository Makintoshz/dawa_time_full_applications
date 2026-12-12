<?php

namespace App\Http\Middleware;

use App\Exceptions\ApiExceptionRenderer;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class RequireHttps
{
    public function handle(Request $request, Closure $next): Response
    {
        if (! $request->isSecure() && app()->environment('production')) {
            return ApiExceptionRenderer::envelope('https_required', 'HTTPS is required.', 403);
        }

        return $next($request);
    }
}
