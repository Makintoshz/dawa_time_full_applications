<?php

namespace App\Support\Install;

interface DatabaseConnector
{
    public function test(array $db): void;

    public function activate(array $db): void;
}
