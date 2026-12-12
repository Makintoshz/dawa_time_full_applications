@extends('install.layout', ['step' => 2])
@section('content')
<p class="lead">{{ __('install.settings_intro') }}</p>
<form method="post" action="{{ url('/install') }}{{ app()->getLocale() === 'ar' ? '?lang=ar' : '' }}" enctype="multipart/form-data" onsubmit="var b=this.querySelector('button[type=submit]');b.disabled=true;b.textContent='{{ __('install.installing') }}';">
  @foreach (['database' => 'database_error', 'migrate' => 'migrate_error', 'install' => 'install_error'] as $key => $label)
    @if (!empty($errors[$key]))
      <div class="error" id="error-{{ $key }}">{{ __('install.'.$label) }} {{ $errors[$key][0] }}</div>
    @endif
  @endforeach
  <section class="card">
    <label for="app_url">{{ __('install.app_url') }}</label>
    <input id="app_url" name="app_url" type="url" dir="ltr" required value="{{ $old['app_url'] ?? '' }}">
    @if (!empty($errors['app_url']))<div class="error">{{ $errors['app_url'][0] }}</div>@endif
  </section>
  <section class="card">
    <div class="grid">
      <div>
        <label for="db_host">{{ __('install.db_host') }}</label>
        <input id="db_host" name="db_host" dir="ltr" required value="{{ $old['db_host'] ?? '' }}">
      </div>
      <div>
        <label for="db_port">{{ __('install.db_port') }}</label>
        <input id="db_port" name="db_port" dir="ltr" inputmode="numeric" required value="{{ $old['db_port'] ?? '' }}">
      </div>
    </div>
    @foreach (['db_host', 'db_port'] as $f)
      @if (!empty($errors[$f]))<div class="error">{{ $errors[$f][0] }}</div>@endif
    @endforeach
    @foreach (['db_database' => 'text', 'db_username' => 'text', 'db_password' => 'password'] as $f => $type)
      <label for="{{ $f }}">{{ __('install.'.$f) }}</label>
      <input id="{{ $f }}" name="{{ $f }}" type="{{ $type }}" dir="ltr" @if ($f !== 'db_password') required value="{{ $old[$f] ?? '' }}" @endif autocomplete="off">
      @if (!empty($errors[$f]))<div class="error">{{ $errors[$f][0] }}</div>@endif
    @endforeach
  </section>
  <section class="card">
    <label for="fcm_file">{{ __('install.fcm_file') }}</label>
    <input id="fcm_file" name="fcm_file" type="file" accept="application/json,.json" required>
    <p class="hint">{{ __('install.fcm_hint') }}</p>
    @if (!empty($errors['fcm_file']))<div class="error" id="error-fcm_file">{{ $errors['fcm_file'][0] }}</div>@endif
  </section>
  <button class="btn" type="submit">{{ __('install.install') }}</button>
</form>
@endsection
