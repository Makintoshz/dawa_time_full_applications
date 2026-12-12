@php($rtl = app()->getLocale() === 'ar')
<!DOCTYPE html>
<html lang="{{ app()->getLocale() }}" dir="{{ $rtl ? 'rtl' : 'ltr' }}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>{{ __('install.title') }}</title>
<style>
:root{--surface:#F7F5F0;--raised:#FFFFFF;--ink:#13231F;--ink2:#4A5A55;--line:#E2DED5;--primary:#0B6B50;--soft:#E3F3EC;--danger:#B42318;--danger-bg:#FDE8E6}
*{box-sizing:border-box}
body{margin:0;background:var(--surface);color:var(--ink);font:17px/1.5 "IBM Plex Sans Arabic",Tahoma,system-ui,sans-serif}
main{max-width:640px;margin:0 auto;padding:24px 16px}
h1{font-size:28px;margin:0 0 4px}
.lead{color:var(--ink2);margin:0 0 24px}
.steps{display:flex;gap:8px;margin:0 0 24px;padding:0;list-style:none}
.steps li{flex:1;padding:8px;border-radius:9999px;background:var(--raised);border:1px solid var(--line);text-align:center;font-size:15px;color:var(--ink2)}
.steps li.on{background:var(--primary);border-color:var(--primary);color:#fff;font-weight:600}
.card{background:var(--raised);border:1px solid var(--line);border-radius:14px;padding:16px;margin:0 0 16px}
.card h2{font-size:17px;margin:0 0 8px}
.row{display:flex;justify-content:space-between;gap:12px;padding:6px 0;border-top:1px solid var(--line)}
.row:first-of-type{border-top:0}
.ok{color:var(--primary);font-weight:600}.bad{color:var(--ink);font-weight:700}
label{display:block;font-weight:600;font-size:15px;margin:12px 0 4px}
input{width:100%;padding:12px;border:1px solid var(--line);border-radius:8px;font:inherit;background:#fff}
.grid{display:grid;grid-template-columns:2fr 1fr;gap:12px}
.hint{color:var(--ink2);font-size:15px;margin:4px 0 0}
.error{background:var(--soft);color:var(--ink);border-inline-start:4px solid var(--ink2);border-radius:8px;padding:10px 12px;margin:8px 0 0;font-size:15px}
.btn{display:block;width:100%;min-height:48px;margin:16px 0 0;padding:12px;border:0;border-radius:14px;background:var(--primary);color:#fff;font:inherit;font-weight:700;text-align:center;text-decoration:none;cursor:pointer}
.btn.ghost{background:var(--soft);color:var(--primary)}
pre{direction:ltr;text-align:start;white-space:pre-wrap;word-break:break-all;background:var(--soft);padding:12px;border-radius:8px;margin:8px 0 0;font-size:15px}
.lang{float:inline-end;display:inline-flex;align-items:center;min-height:48px;padding:0 12px;font-size:15px;color:var(--primary)}
</style>
</head>
<body>
<main>
<a class="lang" href="?lang={{ $rtl ? 'en' : 'ar' }}">{{ __('install.language') }}</a>
<h1>{{ __('install.title') }}</h1>
<ol class="steps">
  <li class="{{ $step === 1 ? 'on' : '' }}">1 · {{ __('install.step_requirements') }}</li>
  <li class="{{ $step === 2 ? 'on' : '' }}">2 · {{ __('install.step_settings') }}</li>
  <li class="{{ $step === 3 ? 'on' : '' }}">3 · {{ __('install.step_done') }}</li>
</ol>
@yield('content')
</main>
</body>
</html>
