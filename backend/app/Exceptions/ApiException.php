<?php

namespace App\Exceptions;

use RuntimeException;

class ApiException extends RuntimeException
{
    public function __construct(
        public readonly int $status,
        public readonly string $errorCode,
        string $message,
    ) {
        parent::__construct($message);
    }

    public static function pairingCodeInvalid(): self
    {
        return new self(410, 'pairing_code_invalid', 'The pairing code is invalid, expired or already used.');
    }

    public static function pairingIntentMismatch(): self
    {
        return new self(409, 'pairing_intent_mismatch', 'The claim intent does not match the parent device.');
    }

    public static function photoUnreadable(): self
    {
        return new self(422, 'photo_unreadable', 'The photo could not be read.');
    }
}
