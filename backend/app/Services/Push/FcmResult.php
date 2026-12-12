<?php

namespace App\Services\Push;

enum FcmResult: string
{
    case Sent = 'sent';
    case Skipped = 'skipped';
    case Unregistered = 'unregistered';
    case Failed = 'failed';
}
