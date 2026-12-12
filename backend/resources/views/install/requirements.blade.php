@extends('install.layout', ['step' => 1])
@php($lang = app()->getLocale() === 'ar' ? '?lang=ar' : '')
@section('content')
<p class="lead">{{ __('install.requirements_intro') }}</p>
@foreach (['php', 'extension', 'folder'] as $group)
  <section class="card">
    <h2>{{ __('install.group_'.$group) }}</h2>
    @foreach ($checks as $check)
      @if ($check['group'] === $group)
        <div class="row" data-check="{{ $check['label'] }}" data-ok="{{ $check['ok'] ? '1' : '0' }}">
          <span>{{ $check['label'] }}</span>
          <span class="{{ $check['ok'] ? 'ok' : 'bad' }}">{{ $check['ok'] ? '✓' : '✗' }} {{ $check['detail'] }}</span>
        </div>
      @endif
    @endforeach
  </section>
@endforeach
@if ($passes)
  <a class="btn" href="{{ url('/install/settings') }}{{ $lang }}" id="next">{{ __('install.next') }}</a>
@else
  <div class="error" id="blocked">{{ __('install.blocked') }} {{ implode(__('install.list_separator'), $failures) }}</div>
  <a class="btn ghost" href="{{ url('/install') }}{{ $lang }}">{{ __('install.recheck') }}</a>
@endif
@endsection
