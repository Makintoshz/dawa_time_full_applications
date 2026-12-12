<?php

namespace App\Support\Install;

class InstallResult
{
    public function __construct(
        public readonly string $cronLine,
        public readonly bool $storageLinked,
    ) {}
}
