<?php

namespace App\Services\Push;

use App\Models\Device;
use Google\Auth\Credentials\ServiceAccountCredentials;
use Illuminate\Http\Client\Response;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Throwable;

class FcmClient
{
    public const SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';

    public function send(Device $device, PushSignal $signal): FcmResult
    {
        if (blank($device->push_token)) {
            Log::info('push skipped: device has no push token', ['device_id' => $device->id]);

            return FcmResult::Skipped;
        }

        $credentials = $this->credentials();
        if ($credentials === null) {
            return FcmResult::Skipped;
        }

        try {
            $accessToken = $this->accessToken($credentials);
            $response = Http::withToken($accessToken)
                ->acceptJson()
                ->post($this->sendUrl($credentials['project_id']), [
                    'message' => $this->message($device, $signal),
                ]);
        } catch (Throwable $e) {
            Log::warning('push failed: request error', ['device_id' => $device->id, 'exception' => $e::class]);

            return FcmResult::Failed;
        }

        return $this->interpret($device, $response, $credentials);
    }

    private function message(Device $device, PushSignal $signal): array
    {
        $apns = $signal->type === PushSignalType::DoseMissed && $device->platform === 'ios'
            ? [
                'headers' => ['apns-priority' => '10', 'apns-push-type' => 'alert'],
                'payload' => ['aps' => [
                    'alert' => ['loc-key' => 'DOSE_MISSED_BODY'],
                    'sound' => 'default',
                    'mutable-content' => 1,
                ]],
            ]
            : [
                'headers' => ['apns-priority' => '5', 'apns-push-type' => 'background'],
                'payload' => ['aps' => ['content-available' => 1]],
            ];

        return [
            'token' => (string) $device->push_token,
            'data' => $signal->toData(),
            'android' => ['priority' => 'high'],
            'apns' => $apns,
        ];
    }

    private function interpret(Device $device, Response $response, array $credentials): FcmResult
    {
        if ($response->successful()) {
            return FcmResult::Sent;
        }

        $details = $response->json('error.details');
        $unregistered = is_array($details) && collect($details)
            ->contains(fn ($detail) => is_array($detail) && ($detail['errorCode'] ?? null) === 'UNREGISTERED');

        if ($unregistered) {
            $device->forceFill(['push_token' => null])->saveQuietly();
            Log::info('push token unregistered; cleared', ['device_id' => $device->id]);

            return FcmResult::Unregistered;
        }

        if ($response->status() === 401) {
            Cache::forget($this->cacheKey($credentials));
        }

        Log::warning('push failed', ['device_id' => $device->id, 'status' => $response->status()]);

        return FcmResult::Failed;
    }

    private function credentials(): ?array
    {
        $path = (string) config('services.fcm.credentials');

        if ($path === '' || ! is_file($path) || ! is_readable($path)) {
            Log::warning('push skipped: FCM credentials file missing');

            return null;
        }

        $json = json_decode((string) file_get_contents($path), true);
        if (! is_array($json) || blank($json['project_id'] ?? null)
            || blank($json['client_email'] ?? null) || blank($json['private_key'] ?? null)) {
            Log::warning('push skipped: FCM credentials file invalid');

            return null;
        }

        return $json;
    }

    private function accessToken(array $credentials): string
    {
        $key = $this->cacheKey($credentials);
        $cached = Cache::get($key);
        if (is_string($cached) && $cached !== '') {
            return $cached;
        }

        $token = (new ServiceAccountCredentials(self::SCOPE, $credentials))
            ->fetchAuthToken(new LaravelHttpHandler);

        $accessToken = (string) ($token['access_token'] ?? '');
        if ($accessToken === '') {
            throw new \RuntimeException('FCM OAuth response had no access token.');
        }

        $ttl = max(60, (int) ($token['expires_in'] ?? 3600) - 60);
        Cache::put($key, $accessToken, $ttl);

        return $accessToken;
    }

    private function cacheKey(array $credentials): string
    {
        return 'fcm_access_token:'.sha1((string) $credentials['client_email']);
    }

    private function sendUrl(string $projectId): string
    {
        return 'https://fcm.googleapis.com/v1/projects/'.rawurlencode($projectId).'/messages:send';
    }
}
