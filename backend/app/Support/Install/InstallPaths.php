<?php

namespace App\Support\Install;

class InstallPaths
{
    public function __construct(
        public readonly string $envFile,
        public readonly string $lockFile,
        public readonly string $fcmFile,
        public readonly string $publicStorageLink,
        public readonly string $publicStorageTarget,
    ) {}

    public static function defaults(): self
    {
        return new self(
            envFile: base_path('.env'),
            lockFile: storage_path('app/installed.lock'),
            fcmFile: storage_path('app/private/fcm.json'),
            publicStorageLink: public_path('storage'),
            publicStorageTarget: storage_path('app/public'),
        );
    }

    public function isInstalled(): bool
    {
        return is_file($this->lockFile);
    }
}
