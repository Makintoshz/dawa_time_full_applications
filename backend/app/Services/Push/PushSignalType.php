<?php

namespace App\Services\Push;

enum PushSignalType: string
{
    case Paired = 'paired';
    case Sync = 'sync';
    case DoseMissed = 'dose_missed';
    case ProfileDeleted = 'profile_deleted';
}
