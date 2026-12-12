<?php

namespace Tests\Unit;

use App\Models\Device;
use App\Services\Push\FcmClient;
use App\Services\Push\FcmResult;
use App\Services\Push\PushSignal;
use App\Services\Push\PushSignalType;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Tests\TestCase;

class FcmClientTest extends TestCase
{
    use RefreshDatabase;

    private string $credentialsPath;

    protected function setUp(): void
    {
        parent::setUp();

        $key = openssl_pkey_new(['private_key_bits' => 2048, 'private_key_type' => OPENSSL_KEYTYPE_RSA]);
        openssl_pkey_export($key, $privateKey);

        $this->credentialsPath = sys_get_temp_dir().'/dawa-fcm-'.uniqid().'.json';
        file_put_contents($this->credentialsPath, json_encode([
            'type' => 'service_account',
            'project_id' => 'dawa-test',
            'private_key_id' => 'kid',
            'private_key' => $privateKey,
            'client_email' => 'fcm@dawa-test.iam.gserviceaccount.com',
            'client_id' => '1',
            'token_uri' => 'https://oauth2.googleapis.com/token',
        ]));
        config(['services.fcm.credentials' => $this->credentialsPath]);
    }

    protected function tearDown(): void
    {
        @unlink($this->credentialsPath);
        parent::tearDown();
    }

    private function device(?string $pushToken = 'push-token-1'): Device
    {
        return Device::create(['role' => 'parent', 'platform' => 'android', 'push_token' => $pushToken]);
    }

    private function signal(): PushSignal
    {
        return new PushSignal(PushSignalType::Sync, profileId: '01JPROFILE', version: 7);
    }

    private function fakeFcm(mixed $send = null): void
    {
        Http::fake([
            'oauth2.googleapis.com/*' => Http::response(['access_token' => 'ya29.test', 'expires_in' => 3600, 'token_type' => 'Bearer']),
            'fcm.googleapis.com/*' => $send ?? Http::response(['name' => 'projects/dawa-test/messages/1']),
        ]);
    }

    public function test_sends_a_data_only_message_and_caches_the_oauth_token(): void
    {
        $this->fakeFcm();
        $client = new FcmClient;
        $device = $this->device();

        $this->assertSame(FcmResult::Sent, $client->send($device, $this->signal()));
        $this->assertSame(FcmResult::Sent, $client->send($device, $this->signal()));

        Http::assertSentCount(3);
        $this->assertCount(1, Http::recorded(fn (Request $r) => str_contains($r->url(), 'oauth2.googleapis.com')));

        Http::assertSent(function (Request $request) {
            if ($request->url() !== 'https://fcm.googleapis.com/v1/projects/dawa-test/messages:send') {
                return false;
            }
            $message = $request['message'];

            return $request->hasHeader('Authorization', 'Bearer ya29.test')
                && $message['token'] === 'push-token-1'
                && $message['data'] === ['type' => 'sync', 'profile_id' => '01JPROFILE', 'v' => '7']
                && $message['android'] === ['priority' => 'high']
                && $message['apns']['headers']['apns-priority'] === '5'
                && $message['apns']['payload']['aps']['content-available'] === 1
                && ! array_key_exists('notification', $message);
        });
    }

    private function sentMessage(Device $device, PushSignal $signal): array
    {
        $this->fakeFcm();
        $this->assertSame(FcmResult::Sent, (new FcmClient)->send($device, $signal));
        $request = Http::recorded(fn (Request $r) => str_contains($r->url(), 'fcm.googleapis.com'))->last()[0];

        return $request['message'];
    }

    public function test_ios_follower_dose_missed_is_a_loc_key_alert(): void
    {
        $device = Device::create(['role' => 'follower', 'platform' => 'ios', 'push_token' => 'ios-token']);

        $message = $this->sentMessage($device, new PushSignal(PushSignalType::DoseMissed, '01PROFILE', eventId: '01EVENT'));

        $this->assertSame('ios-token', $message['token']);
        $this->assertSame(['type' => 'dose_missed', 'profile_id' => '01PROFILE', 'event_id' => '01EVENT'], $message['data']);
        $this->assertSame(['apns-priority' => '10', 'apns-push-type' => 'alert'], $message['apns']['headers']);
        $this->assertSame([
            'alert' => ['loc-key' => 'DOSE_MISSED_BODY'],
            'sound' => 'default',
            'mutable-content' => 1,
        ], $message['apns']['payload']['aps']);
        $this->assertArrayNotHasKey('notification', $message);
        $this->assertArrayNotHasKey('content-available', $message['apns']['payload']['aps']);
    }

    public function test_android_follower_dose_missed_is_data_only_high_priority(): void
    {
        $device = Device::create(['role' => 'follower', 'platform' => 'android', 'push_token' => 'android-token']);

        $message = $this->sentMessage($device, new PushSignal(PushSignalType::DoseMissed, '01PROFILE', eventId: '01EVENT'));

        $this->assertSame(['type' => 'dose_missed', 'profile_id' => '01PROFILE', 'event_id' => '01EVENT'], $message['data']);
        $this->assertSame(['priority' => 'high'], $message['android']);
        $this->assertArrayNotHasKey('notification', $message);
        $this->assertArrayNotHasKey('notification', $message['android']);
    }

    public function test_other_ios_signals_keep_the_background_shape(): void
    {
        $device = Device::create(['role' => 'parent', 'platform' => 'ios', 'push_token' => 'ios-parent']);

        $message = $this->sentMessage($device, $this->signal());

        $this->assertSame(['apns-priority' => '5', 'apns-push-type' => 'background'], $message['apns']['headers']);
        $this->assertSame(['aps' => ['content-available' => 1]], $message['apns']['payload']);
    }

    public function test_a_dose_missed_message_carries_no_names(): void
    {
        $device = Device::create(['role' => 'follower', 'platform' => 'ios', 'push_token' => 'ios-token']);

        $json = json_encode($this->sentMessage($device, new PushSignal(PushSignalType::DoseMissed, '01PROFILE', eventId: '01EVENT')), JSON_UNESCAPED_UNICODE);

        foreach (['name', 'dose', 'display_name', 'medicine', 'body', 'title'] as $key) {
            $this->assertStringNotContainsString('"'.$key.'"', (string) $json);
        }
    }

    public function test_data_values_are_strings_and_only_catalog_keys(): void
    {
        $data = (new PushSignal(PushSignalType::DoseMissed, '01P', 3, '01E'))->toData();

        $this->assertSame(['type', 'profile_id', 'v', 'event_id'], array_keys($data));
        foreach ($data as $value) {
            $this->assertIsString($value);
        }
        $this->assertSame(['type' => 'paired'], (new PushSignal(PushSignalType::Paired))->toData());
    }

    public function test_unregistered_token_is_cleared(): void
    {
        $this->fakeFcm(Http::response(['error' => [
            'code' => 404,
            'status' => 'NOT_FOUND',
            'details' => [['@type' => 'type.googleapis.com/google.firebase.fcm.v1.FcmError', 'errorCode' => 'UNREGISTERED']],
        ]], 404));
        $device = $this->device();

        $this->assertSame(FcmResult::Unregistered, (new FcmClient)->send($device, $this->signal()));
        $this->assertNull($device->fresh()->push_token);
    }

    public function test_other_errors_fail_and_keep_the_token(): void
    {
        $this->fakeFcm(Http::response(['error' => ['code' => 500, 'status' => 'INTERNAL']], 500));
        $device = $this->device();

        $this->assertSame(FcmResult::Failed, (new FcmClient)->send($device, $this->signal()));
        $this->assertSame('push-token-1', $device->fresh()->push_token);
    }

    public function test_401_forgets_the_cached_access_token(): void
    {
        $this->fakeFcm(Http::sequence()
            ->push(['error' => ['code' => 401, 'status' => 'UNAUTHENTICATED']], 401)
            ->push(['name' => 'ok']));
        $client = new FcmClient;
        $device = $this->device();

        $this->assertSame(FcmResult::Failed, $client->send($device, $this->signal()));
        $this->assertSame(FcmResult::Sent, $client->send($device, $this->signal()));

        $this->assertCount(2, Http::recorded(fn (Request $r) => str_contains($r->url(), 'oauth2.googleapis.com')));
    }

    public function test_missing_credentials_skip_without_http(): void
    {
        Http::fake();
        Log::spy();
        config(['services.fcm.credentials' => sys_get_temp_dir().'/does-not-exist.json']);

        $this->assertSame(FcmResult::Skipped, (new FcmClient)->send($this->device(), $this->signal()));

        Http::assertNothingSent();
        Log::shouldHaveReceived('warning')->withArgs(
            fn (string $message, array $context = []) => ! str_contains($message.json_encode($context), 'push-token-1'),
        );
    }

    public function test_invalid_credentials_skip_without_http(): void
    {
        Http::fake();
        file_put_contents($this->credentialsPath, '{"project_id": "x"}');

        $this->assertSame(FcmResult::Skipped, (new FcmClient)->send($this->device(), $this->signal()));
        Http::assertNothingSent();
    }

    public function test_device_without_push_token_is_skipped_without_http(): void
    {
        Http::fake();

        $this->assertSame(FcmResult::Skipped, (new FcmClient)->send($this->device(null), $this->signal()));
        Http::assertNothingSent();
    }
}
