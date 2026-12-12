<?php

namespace App\Services\Push;

use Illuminate\Support\Facades\Http;
use Psr\Http\Message\RequestInterface;
use Psr\Http\Message\ResponseInterface;

class LaravelHttpHandler
{
    public function __invoke(RequestInterface $request, array $options = []): ResponseInterface
    {
        $headers = [];
        foreach ($request->getHeaders() as $name => $values) {
            $headers[$name] = implode(', ', $values);
        }

        return Http::withHeaders($headers)
            ->withBody((string) $request->getBody(), $request->getHeaderLine('Content-Type') ?: 'application/x-www-form-urlencoded')
            ->send($request->getMethod(), (string) $request->getUri())
            ->toPsrResponse();
    }
}
