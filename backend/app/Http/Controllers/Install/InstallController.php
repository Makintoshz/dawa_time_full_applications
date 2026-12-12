<?php

namespace App\Http\Controllers\Install;

use App\Support\Install\Installer;
use App\Support\Install\InstallException;
use App\Support\Install\RequirementsChecker;
use Illuminate\Contracts\View\View;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Validator;

class InstallController
{
    public function __construct(
        private readonly RequirementsChecker $checker,
        private readonly Installer $installer,
    ) {}

    public function requirements(): View
    {
        $checks = $this->checker->check();

        return view('install.requirements', [
            'checks' => $checks,
            'passes' => $this->checker->passes($checks),
            'failures' => $this->checker->failures($checks),
        ]);
    }

    public function settings(Request $request): View|Response
    {
        if ($blocked = $this->blockedResponse()) {
            return $blocked;
        }

        return view('install.settings', [
            'old' => ['app_url' => $request->root(), 'db_host' => 'localhost', 'db_port' => '3306'],
            'errors' => [],
        ]);
    }

    public function install(Request $request): View|Response
    {
        if ($blocked = $this->blockedResponse()) {
            return $blocked;
        }

        $old = $request->only(['app_url', 'db_host', 'db_port', 'db_database', 'db_username']);

        $validator = Validator::make($request->all(), [
            'app_url' => ['required', 'url'],
            'db_host' => ['required', 'string', 'max:255'],
            'db_port' => ['required', 'integer', 'between:1,65535'],
            'db_database' => ['required', 'string', 'max:64'],
            'db_username' => ['required', 'string', 'max:64'],
            'db_password' => ['nullable', 'string', 'max:255'],
            'fcm_file' => ['required', 'file', 'max:64'],
        ], [], [
            'app_url' => __('install.app_url'),
            'db_host' => __('install.db_host'),
            'db_port' => __('install.db_port'),
            'db_database' => __('install.db_database'),
            'db_username' => __('install.db_username'),
            'db_password' => __('install.db_password'),
            'fcm_file' => __('install.fcm_file'),
        ]);

        if ($validator->fails()) {
            return $this->settingsWithErrors($old, $validator->errors()->toArray());
        }

        $input = $validator->validated();
        $input['db_port'] = (string) $input['db_port'];
        $input['db_password'] = (string) ($input['db_password'] ?? '');

        try {
            $result = $this->installer->install($input, (string) file_get_contents($request->file('fcm_file')->getRealPath()));
        } catch (InstallException $e) {
            return $this->settingsWithErrors($old, [$e->field => [$e->getMessage()]]);
        }

        return view('install.result', ['result' => $result]);
    }

    private function blockedResponse(): ?Response
    {
        $checks = $this->checker->check();
        if ($this->checker->passes($checks)) {
            return null;
        }

        return response()->view('install.requirements', [
            'checks' => $checks,
            'passes' => false,
            'failures' => $this->checker->failures($checks),
        ], 422);
    }

    private function settingsWithErrors(array $old, array $errors): Response
    {
        return response()->view('install.settings', ['old' => $old, 'errors' => $errors], 422);
    }
}
