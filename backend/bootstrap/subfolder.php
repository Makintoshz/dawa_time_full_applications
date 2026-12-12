<?php

function dawa_fix_subfolder_script_name(array $server): array
{
    $script = $server['SCRIPT_NAME'] ?? '';
    $suffix = '/public/index.php';
    if (! str_ends_with($script, $suffix)) {
        return $server;
    }

    $root = substr($script, 0, -strlen($suffix));
    $uri = $server['REQUEST_URI'] ?? '/';
    if (str_starts_with($uri, $root.'/public/') || $uri === $root.'/public') {
        return $server;
    }

    $server['SCRIPT_NAME'] = $root.'/index.php';
    $server['PHP_SELF'] = $root.'/index.php';

    return $server;
}
