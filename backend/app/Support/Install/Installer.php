<?php

namespace App\Support\Install;

use Illuminate\Support\Facades\Artisan;
use Throwable;

class Installer
{
    public function __construct(
        private readonly InstallPaths $paths,
        private readonly DatabaseConnector $database,
        private readonly EnvWriter $envWriter,
    ) {}

    public function install(array $input, string $fcmJson): InstallResult
    {
        $db = [
            'host' => $input['db_host'],
            'port' => $input['db_port'],
            'database' => $input['db_database'],
            'username' => $input['db_username'],
            'password' => $input['db_password'],
        ];

        foreach (['host', 'database', 'username', 'password'] as $key) {
            $this->assertEnvSafe($db[$key]);
        }

        try {
            $this->database->test($db);
        } catch (Throwable $e) {
            throw new InstallException('database', $e->getMessage());
        }

        $this->validateFcm($fcmJson);

        try {
            return $this->apply($input, $db, $fcmJson);
        } catch (InstallException $e) {
            throw $e;
        } catch (Throwable $e) {
            throw new InstallException('install', $e->getMessage());
        }
    }

    private function apply(array $input, array $db, string $fcmJson): InstallResult
    {
        $this->ensureDirectory(dirname($this->paths->fcmFile));
        file_put_contents($this->paths->fcmFile, $fcmJson, LOCK_EX);
        @chmod($this->paths->fcmFile, 0600);

        $appKey = 'base64:'.base64_encode(random_bytes(32));
        $this->envWriter->write($this->paths->envFile, [
            'APP_NAME' => 'Dawa Time',
            'APP_ENV' => 'production',
            'APP_KEY' => $appKey,
            'APP_DEBUG' => false,
            'APP_URL' => rtrim($input['app_url'], '/'),
            'APP_LOCALE' => 'ar',
            'APP_FALLBACK_LOCALE' => 'en',
            'LOG_CHANNEL' => 'daily',
            'LOG_LEVEL' => 'warning',
            'DB_CONNECTION' => 'mysql',
            'DB_HOST' => $db['host'],
            'DB_PORT' => $db['port'],
            'DB_DATABASE' => $db['database'],
            'DB_USERNAME' => $db['username'],
            'DB_PASSWORD' => $db['password'],
            'SESSION_DRIVER' => 'file',
            'CACHE_STORE' => 'file',
            'QUEUE_CONNECTION' => 'sync',
            'FILESYSTEM_DISK' => 'local',
            'FCM_CREDENTIALS' => $this->paths->fcmFile,
        ]);

        config(['app.key' => $appKey]);
        $this->database->activate($db);

        try {
            $exitCode = Artisan::call('migrate', ['--force' => true]);
        } catch (Throwable $e) {
            throw new InstallException('migrate', $e->getMessage());
        }
        if ($exitCode !== 0) {
            throw new InstallException('migrate', trim(Artisan::output()));
        }

        $linked = $this->linkStorage();

        file_put_contents($this->paths->lockFile, date(DATE_ATOM)."\n", LOCK_EX);

        return new InstallResult($this->cronLine(), $linked);
    }

    public function assertEnvSafe(string $value): void
    {
        $special = ['true', '(true)', 'false', '(false)', 'empty', '(empty)', 'null', '(null)'];
        if (in_array(strtolower($value), $special, true) || preg_match('/\A([\'"]).*\1\z/s', $value) === 1) {
            throw new InstallException('database', __('install.value_unsupported'));
        }
    }

    public function validateFcm(string $json): void
    {
        $data = json_decode($json, true);
        $valid = is_array($data)
            && ($data['type'] ?? null) === 'service_account'
            && ! empty($data['project_id'])
            && ! empty($data['client_email'])
            && is_string($data['private_key'] ?? null)
            && str_contains($data['private_key'], 'PRIVATE KEY');

        if (! $valid) {
            throw new InstallException('fcm_file', __('install.fcm_invalid'));
        }
    }

    public function cronLine(): string
    {
        return sprintf('* * * * * %s %s schedule:run >> /dev/null 2>&1', $this->phpCliPath(), base_path('artisan'));
    }

    public function phpCliPath(): string
    {
        $binary = PHP_BINARY;
        $name = basename($binary);
        if ($binary !== '' && preg_match('/^php(\d[\d.]*)?$/', $name) === 1) {
            return $binary;
        }

        return PHP_BINDIR.'/php';
    }

    private function linkStorage(): bool
    {
        $link = $this->paths->publicStorageLink;
        if (file_exists($link)) {
            return true;
        }
        $this->ensureDirectory($this->paths->publicStorageTarget);

        return function_exists('symlink') && @symlink($this->paths->publicStorageTarget, $link);
    }

    private function ensureDirectory(string $path): void
    {
        if (! is_dir($path)) {
            mkdir($path, 0755, true);
        }
    }
}
