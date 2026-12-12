<?php

namespace Tests\Unit;

use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\TestCase;
use Symfony\Component\HttpFoundation\Request;

class SubfolderTest extends TestCase
{
    public static function cases(): array
    {
        return [
            'uploaded into public_html/backend' => ['/backend/install?lang=en', '/backend/public/index.php', '/backend', '/install'],
            'uploaded straight into public_html' => ['/install', '/public/index.php', '', '/install'],
            'document root points at public' => ['/install', '/index.php', '', '/install'],
            'nested folder' => ['/apps/dawa/api/v1/devices', '/apps/dawa/public/index.php', '/apps/dawa', '/api/v1/devices'],
        ];
    }

    #[DataProvider('cases')]
    public function test_laravel_sees_paths_relative_to_the_upload_folder(string $uri, string $script, string $base, string $path): void
    {
        require_once __DIR__.'/../../bootstrap/subfolder.php';

        $server = dawa_fix_subfolder_script_name([
            'REQUEST_URI' => $uri,
            'SCRIPT_NAME' => $script,
            'PHP_SELF' => $script,
            'SCRIPT_FILENAME' => '/home/u/public_html'.$script,
            'HTTP_HOST' => 'site.com',
        ]);
        $request = new Request([], [], [], [], [], $server);

        $this->assertSame($base, $request->getBaseUrl());
        $this->assertSame($path, $request->getPathInfo());
    }
}
