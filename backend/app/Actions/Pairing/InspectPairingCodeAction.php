<?php

namespace App\Actions\Pairing;

use App\Exceptions\ApiException;
use App\Models\PairingCode;

class InspectPairingCodeAction
{
    public function execute(string $code): array
    {
        $pairingCode = PairingCode::query()
            ->matchingCode($code)
            ->with('device')
            ->first();

        if ($pairingCode === null || ! $pairingCode->isUsable() || $pairingCode->device === null) {
            throw ApiException::pairingCodeInvalid();
        }

        return ['attached' => $pairingCode->device->parent_profile_id !== null];
    }
}
