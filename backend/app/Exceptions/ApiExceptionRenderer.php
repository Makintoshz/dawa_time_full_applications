<?php

namespace App\Exceptions;

use Illuminate\Auth\AuthenticationException;
use Illuminate\Http\Exceptions\HttpResponseException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpKernel\Exception\HttpExceptionInterface;
use Throwable;

class ApiExceptionRenderer
{
    public function __invoke(Throwable $e, Request $request): ?JsonResponse
    {
        if (! $request->is('api/*') || $e instanceof HttpResponseException) {
            return null;
        }

        if ($e instanceof ApiException) {
            return self::envelope($e->errorCode, $e->getMessage(), $e->status);
        }

        if ($e instanceof ValidationException) {
            return self::envelope('validation_failed', 'The given data was invalid.', $e->status, [
                'fields' => $e->errors(),
            ]);
        }

        if ($e instanceof AuthenticationException) {
            return self::envelope('unauthenticated', 'Unauthenticated.', 401);
        }

        if ($e instanceof HttpExceptionInterface) {
            $status = $e->getStatusCode();
            [$code, $message] = match ($status) {
                403 => ['forbidden', 'Forbidden.'],
                404 => ['not_found', 'Not found.'],
                405 => ['method_not_allowed', 'Method not allowed.'],
                429 => ['too_many_requests', 'Too many requests.'],
                default => $status >= 500
                    ? ['server_error', 'Server error.']
                    : ['http_error', 'Request failed.'],
            };

            return self::envelope($code, $message, $status, headers: $e->getHeaders());
        }

        return self::envelope('server_error', 'Server error.', 500);
    }

    public static function envelope(string $code, string $message, int $status, array $extra = [], array $headers = []): JsonResponse
    {
        return response()->json(['error' => ['code' => $code, 'message' => $message] + $extra], $status, $headers);
    }
}
