<?php

namespace Tests\Feature;

use App\Models\Device;
use App\Support\Install\DatabaseConnector;
use App\Support\Install\InstallPaths;
use App\Support\Install\RequirementsChecker;
use Dotenv\Dotenv;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\File;
use Illuminate\Support\Facades\Schema;
use RuntimeException;
use Tests\TestCase;

class InstallTest extends TestCase
{
    private string $dir;

    private InstallPaths $paths;

    protected function setUp(): void
    {
        parent::setUp();

        $this->dir = sys_get_temp_dir().'/dawa-install-'.uniqid();
        File::ensureDirectoryExists($this->dir.'/private');
        $this->paths = new InstallPaths(
            envFile: $this->dir.'/.env',
            lockFile: $this->dir.'/installed.lock',
            fcmFile: $this->dir.'/private/fcm.json',
            publicStorageLink: $this->dir.'/public-storage',
            publicStorageTarget: $this->dir.'/storage-public',
        );
        $this->app->instance(InstallPaths::class, $this->paths);
        $this->app->instance(DatabaseConnector::class, new class implements DatabaseConnector
        {
            public function test(array $db): void
            {
                if ($db['password'] === 'wrong') {
                    throw new RuntimeException('Access denied for user');
                }
            }

            public function activate(array $db): void
            {
                if ($db['database'] === 'broken') {
                    config([
                        'database.connections.broken' => ['driver' => 'sqlite', 'database' => '/nonexistent/dir/db.sqlite', 'prefix' => ''],
                        'database.default' => 'broken',
                    ]);
                }
            }
        });
    }

    protected function tearDown(): void
    {
        File::deleteDirectory($this->dir);
        parent::tearDown();
    }

    private function failExtension(string $extension): void
    {
        $this->app->instance(RequirementsChecker::class, new class($extension) extends RequirementsChecker
        {
            public function __construct(private string $missing) {}

            protected function extensionLoaded(string $extension): bool
            {
                return $extension !== $this->missing;
            }

            protected function writablePaths(): array
            {
                return ['storage' => sys_get_temp_dir()];
            }
        });
    }

    private function passRequirements(): void
    {
        $this->failExtension('__none__');
    }

    private function fcmFile(array $overrides = []): UploadedFile
    {
        $json = json_encode(array_merge([
            'type' => 'service_account',
            'project_id' => 'dawa-test',
            'client_email' => 'push@dawa-test.iam.gserviceaccount.com',
            'private_key' => "-----BEGIN PRIVATE KEY-----\nabc\n-----END PRIVATE KEY-----\n",
        ], $overrides));

        return UploadedFile::fake()->createWithContent('fcm.json', $json);
    }

    private function validInput(array $overrides = []): array
    {
        return array_merge([
            'app_url' => 'https://dawa.example.com',
            'db_host' => 'localhost',
            'db_port' => '3306',
            'db_database' => 'dawa',
            'db_username' => 'dawa_user',
            'db_password' => "p'a\$s\"s",
            'fcm_file' => $this->fcmFile(),
        ], $overrides);
    }

    public function test_requirements_page_lists_each_check_with_its_mark(): void
    {
        $this->passRequirements();

        $this->get('/install')
            ->assertOk()
            ->assertSee('data-check="pdo_mysql" data-ok="1"', false)
            ->assertSee('PHP &gt;= 8.3.0', false)
            ->assertSee('id="next"', false);
    }

    public function test_failing_requirement_blocks_the_settings_step(): void
    {
        $this->failExtension('gd');

        $this->get('/install')
            ->assertOk()
            ->assertSee('data-check="gd" data-ok="0"', false)
            ->assertSee('id="blocked"', false)
            ->assertDontSee('id="next"', false);

        $this->get('/install/settings')->assertStatus(422)->assertSee('id="blocked"', false);
        $this->post('/install', $this->validInput())->assertStatus(422)->assertSee('id="blocked"', false);
        $this->assertFileDoesNotExist($this->paths->envFile);
    }

    public function test_bad_database_credentials_keep_values_except_password(): void
    {
        $this->passRequirements();

        $this->post('/install', $this->validInput(['db_password' => 'wrong']))
            ->assertStatus(422)
            ->assertSee('id="error-database"', false)
            ->assertSee('Access denied for user')
            ->assertSee('value="dawa_user"', false)
            ->assertSee('value="localhost"', false)
            ->assertDontSee('value="wrong"', false);

        $this->assertFileDoesNotExist($this->paths->envFile);
        $this->assertFileDoesNotExist($this->paths->fcmFile);
    }

    public function test_invalid_fcm_file_is_rejected(): void
    {
        $this->passRequirements();

        $this->post('/install', $this->validInput(['fcm_file' => $this->fcmFile(['private_key' => null])]))
            ->assertStatus(422)
            ->assertSee('id="error-fcm_file"', false);

        $this->post('/install', $this->validInput(['fcm_file' => UploadedFile::fake()->createWithContent('x.json', 'not json')]))
            ->assertStatus(422)
            ->assertSee('id="error-fcm_file"', false);

        $this->assertFileDoesNotExist($this->paths->envFile);
        $this->assertFileDoesNotExist($this->paths->fcmFile);
    }

    public function test_valid_settings_install_and_show_the_cron_line(): void
    {
        $this->passRequirements();

        $response = $this->post('/install', $this->validInput())->assertOk();

        $env = file_get_contents($this->paths->envFile);
        $this->assertMatchesRegularExpression("/^APP_KEY='base64:[A-Za-z0-9+\\/=]{44}'$/m", $env);
        $this->assertStringContainsString("APP_ENV='production'", $env);
        $this->assertStringContainsString('APP_DEBUG=false', $env);
        $this->assertStringContainsString("APP_URL='https://dawa.example.com'", $env);
        $this->assertStringContainsString("DB_USERNAME='dawa_user'", $env);
        $this->assertStringContainsString("FCM_CREDENTIALS='".$this->paths->fcmFile."'", $env);

        $parsed = Dotenv::parse($env);
        $this->assertSame("p'a\$s\"s", $parsed['DB_PASSWORD']);

        $this->assertSame('0600', substr(sprintf('%o', fileperms($this->paths->fcmFile)), -4));
        $this->assertSame('dawa-test', json_decode(file_get_contents($this->paths->fcmFile), true)['project_id']);

        foreach (['devices', 'followers', 'parent_profiles', 'follower_parent_profile', 'personal_access_tokens'] as $table) {
            $this->assertTrue(Schema::hasTable($table), "missing table {$table}");
        }

        $this->assertFileExists($this->paths->lockFile);
        $this->assertTrue(is_link($this->paths->publicStorageLink));

        $response->assertSee('schedule:run &gt;&gt; /dev/null 2&gt;&amp;1', false)
            ->assertSee(base_path('artisan'));
    }

    public function test_the_installer_is_english_by_default_and_arabic_with_lang_ar(): void
    {
        $this->get('/install')->assertOk()->assertSee('<html lang="en" dir="ltr">', false)->assertSee('Install Dawa Time');
        $this->get('/install?lang=ar')->assertOk()->assertSee('<html lang="ar" dir="rtl">', false)->assertSee('تثبيت وقت الدواء');
    }

    public function test_every_install_route_is_404_once_locked(): void
    {
        $this->passRequirements();
        file_put_contents($this->paths->lockFile, 'locked');

        $this->get('/install')->assertNotFound();
        $this->get('/install/settings')->assertNotFound();
        $this->post('/install', $this->validInput())->assertNotFound();
    }

    public function test_home_redirects_to_installer_until_installed(): void
    {
        $this->get('/')->assertRedirect('/install');

        file_put_contents($this->paths->lockFile, 'locked');
        $this->get('/')->assertOk()->assertJson(['name' => 'Dawa Time API']);
    }

    public function test_migration_failure_shows_the_message_and_leaves_the_installer_open(): void
    {
        $this->passRequirements();

        $this->post('/install', $this->validInput(['db_database' => 'broken']))
            ->assertStatus(422)
            ->assertSee('id="error-migrate"', false);

        $this->assertFileDoesNotExist($this->paths->lockFile);
    }

    public function test_failed_storage_link_shows_a_note(): void
    {
        $this->passRequirements();
        $this->app->instance(InstallPaths::class, $paths = new InstallPaths(
            envFile: $this->paths->envFile,
            lockFile: $this->paths->lockFile,
            fcmFile: $this->paths->fcmFile,
            publicStorageLink: $this->dir.'/missing-parent/storage',
            publicStorageTarget: $this->dir.'/storage-public',
        ));

        $this->post('/install', $this->validInput())->assertOk()->assertSee('id="storage-note"', false);
        $this->assertFileExists($paths->lockFile);
    }

    public function test_existing_env_keys_the_installer_does_not_set_are_kept(): void
    {
        $this->passRequirements();
        file_put_contents($this->paths->envFile, "MAIL_MAILER=smtp\nDB_USERNAME=old\n");

        $this->post('/install', $this->validInput())->assertOk();

        $env = Dotenv::parse(file_get_contents($this->paths->envFile));
        $this->assertSame('smtp', $env['MAIL_MAILER']);
        $this->assertSame('dawa_user', $env['DB_USERNAME']);
    }

    public function test_password_with_surrounding_spaces_is_kept_exactly(): void
    {
        $this->passRequirements();

        $this->post('/install', $this->validInput(['db_password' => ' spaced pw ']))->assertOk();

        $env = Dotenv::parse(file_get_contents($this->paths->envFile));
        $this->assertSame(' spaced pw ', $env['DB_PASSWORD']);
    }

    public function test_values_env_would_rewrite_are_refused(): void
    {
        $this->passRequirements();

        foreach (['true', 'NULL', '"quoted"', "'quoted'"] as $password) {
            $this->post('/install', $this->validInput(['db_password' => $password, 'fcm_file' => $this->fcmFile()]))
                ->assertStatus(422)
                ->assertSee('id="error-database"', false);
        }
        $this->assertFileDoesNotExist($this->paths->envFile);
    }

    public function test_device_tokens_use_ulid_ids(): void
    {
        $this->artisan('migrate');
        $device = Device::create(['role' => 'follower', 'platform' => 'android']);

        [$id] = explode('|', $device->createToken('device')->plainTextToken, 2);

        $this->assertMatchesRegularExpression('/^[0-9a-z]{26}$/i', $id);
    }
}
