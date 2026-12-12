<?php

namespace App\Actions\Pairing;

use App\Models\Device;
use App\Models\PairingCode;
use Illuminate\Support\Facades\DB;

class IssuePairingCodeAction
{
    public function execute(Device $device): array
    {
        $code = self::generateCode();

        [$pairingCode, $shortCode] = DB::transaction(function () use ($device, $code) {
            PairingCode::query()
                ->where('device_id', $device->id)
                ->usable()
                ->update(['expires_at' => now()]);

            do {
                $shortCode = self::generateShortCode();
            } while (PairingCode::query()->matchingCode($shortCode)->exists());

            $pairingCode = PairingCode::create([
                'device_id' => $device->id,
                'code_hash' => PairingCode::hashCode($code),
                'short_code_hash' => PairingCode::hashCode($shortCode),
                'expires_at' => now()->addMinutes(PairingCode::TTL_MINUTES),
            ]);

            return [$pairingCode, $shortCode];
        });

        return ['pairing_code' => $pairingCode, 'code' => $code, 'short_code' => $shortCode];
    }

    public static function generateShortCode(): string
    {
        return str_pad((string) random_int(0, 10 ** PairingCode::SHORT_CODE_DIGITS - 1), PairingCode::SHORT_CODE_DIGITS, '0', STR_PAD_LEFT);
    }

    public static function generateCode(): string
    {
        return rtrim(strtr(base64_encode(random_bytes(32)), '+/', '-_'), '=');
    }
}
