<?php

namespace App\Support\Install;

use Dotenv\Dotenv;
use RuntimeException;

class EnvWriter
{
    public function write(string $path, array $values): void
    {
        $values = array_merge($this->existing($path), $values);
        $lines = [];
        foreach ($values as $key => $value) {
            $lines[] = $key.'='.$this->format($value);
        }

        if (file_put_contents($path, implode("\n", $lines)."\n", LOCK_EX) === false) {
            throw new RuntimeException("Cannot write {$path}");
        }
        @chmod($path, 0600);
    }

    private function existing(string $path): array
    {
        if (! is_file($path)) {
            return [];
        }

        return Dotenv::parse((string) file_get_contents($path));
    }

    public function format(string|int|bool|null $value): string
    {
        if ($value === null) {
            return 'null';
        }
        if (is_bool($value)) {
            return $value ? 'true' : 'false';
        }

        $value = (string) $value;
        if ($value === '') {
            return '""';
        }
        if (str_contains($value, "\n") || str_contains($value, "\r")) {
            throw new RuntimeException('Environment values cannot contain line breaks.');
        }
        if (! str_contains($value, "'")) {
            return "'".$value."'";
        }

        return '"'.str_replace(['\\', '"', '$'], ['\\\\', '\\"', '\\$'], $value).'"';
    }
}
