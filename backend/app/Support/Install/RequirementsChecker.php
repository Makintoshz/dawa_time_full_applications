<?php

namespace App\Support\Install;

class RequirementsChecker
{
    public const MIN_PHP = '8.3.0';

    public const EXTENSIONS = [
        'pdo_mysql', 'mbstring', 'openssl', 'tokenizer', 'xml', 'ctype',
        'json', 'bcmath', 'fileinfo', 'gd', 'curl',
    ];

    public function check(): array
    {
        $checks = [[
            'group' => 'php',
            'label' => 'PHP >= '.self::MIN_PHP,
            'ok' => version_compare(PHP_VERSION, self::MIN_PHP, '>='),
            'detail' => PHP_VERSION,
        ]];

        foreach (self::EXTENSIONS as $extension) {
            $loaded = $this->extensionLoaded($extension);
            $checks[] = [
                'group' => 'extension',
                'label' => $extension,
                'ok' => $loaded,
                'detail' => __($loaded ? 'install.loaded' : 'install.missing'),
            ];
        }

        foreach ($this->writablePaths() as $label => $path) {
            $writable = is_dir($path) && is_writable($path);
            $checks[] = [
                'group' => 'folder',
                'label' => $label,
                'ok' => $writable,
                'detail' => __($writable ? 'install.writable' : 'install.not_writable'),
            ];
        }

        return $checks;
    }

    public function passes(array $checks): bool
    {
        foreach ($checks as $check) {
            if (! $check['ok']) {
                return false;
            }
        }

        return true;
    }

    public function failures(array $checks): array
    {
        $failed = [];
        foreach ($checks as $check) {
            if (! $check['ok']) {
                $failed[] = $check['label'];
            }
        }

        return $failed;
    }

    protected function extensionLoaded(string $extension): bool
    {
        return extension_loaded($extension);
    }

    protected function writablePaths(): array
    {
        return [
            __('install.project_folder') => base_path(),
            'storage' => storage_path(),
            'storage/app' => storage_path('app'),
            'storage/framework' => storage_path('framework'),
            'storage/logs' => storage_path('logs'),
            'bootstrap/cache' => base_path('bootstrap/cache'),
        ];
    }
}
