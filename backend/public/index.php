<?php

use Illuminate\Foundation\Application;
use Illuminate\Http\Request;

define('LARAVEL_START', microtime(true));

if (file_exists($maintenance = __DIR__.'/../storage/framework/maintenance.php')) {
    require $maintenance;
}

require __DIR__.'/../vendor/autoload.php';

require_once __DIR__.'/../bootstrap/subfolder.php';
$_SERVER = dawa_fix_subfolder_script_name($_SERVER);

$app = require_once __DIR__.'/../bootstrap/app.php';

$app->handleRequest(Request::capture());
