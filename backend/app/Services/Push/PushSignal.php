<?php

namespace App\Services\Push;

final class PushSignal
{
    public function __construct(
        public readonly PushSignalType $type,
        public readonly ?string $profileId = null,
        public readonly ?int $version = null,
        public readonly ?string $eventId = null,
    ) {}

    public function toData(): array
    {
        return array_filter([
            'type' => $this->type->value,
            'profile_id' => $this->profileId,
            'v' => $this->version === null ? null : (string) $this->version,
            'event_id' => $this->eventId,
        ], fn (?string $value) => $value !== null);
    }
}
