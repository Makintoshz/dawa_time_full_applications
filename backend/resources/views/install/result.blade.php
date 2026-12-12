@extends('install.layout', ['step' => 3])
@section('content')
<section class="card">
  <h2>✓ {{ __('install.done_title') }}</h2>
  <p>{{ __('install.done_intro') }}</p>
  <pre id="cron">{{ $result->cronLine }}</pre>
  <button class="btn" type="button" id="copy">{{ __('install.copy') }}</button>
  <p class="hint">{{ __('install.php_path_note') }}</p>
</section>
@unless ($result->storageLinked)
  <section class="card"><p class="hint" id="storage-note">{{ __('install.storage_link_failed') }}</p></section>
@endunless
<p class="hint">{{ __('install.locked_note') }}</p>
<script>
document.getElementById('copy').addEventListener('click', function () {
  var btn = this, box = document.getElementById('cron'), text = box.textContent;
  var done = function () { btn.textContent = @json(__('install.copied')); };
  var fallback = function () {
    var range = document.createRange(); range.selectNodeContents(box);
    var sel = window.getSelection(); sel.removeAllRanges(); sel.addRange(range);
    try { if (document.execCommand('copy')) { done(); } } catch (e) {}
  };
  if (navigator.clipboard && window.isSecureContext) {
    navigator.clipboard.writeText(text).then(done, fallback);
  } else {
    fallback();
  }
});
</script>
@endsection
