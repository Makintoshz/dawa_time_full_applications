<?php

namespace App\Support\Install;

use RuntimeException;

class InstallException extends RuntimeException
{
    public function __construct(public readonly string $field, string $message)
    {
        parent::__construct($message);
    }
}
