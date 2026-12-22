// Adds a "Streaming quality" option to the site's settings page. The site always
// plays 320 kbps, so lower choices are swapped in on the audio element. The site
// still sees the original URL, because it compares it with what it has loaded.
(() => {
  if (window.__jammifyQuality || location.hostname !== 'jammify-music.vercel.app') return;
  window.__jammifyQuality = true;

  const KEY = 'jammify_app_streaming_quality';
  const ROW_ID = 'jammify-app-quality';
  const OPTIONS = { 320: 'High (320k)', 160: 'Medium (160k)', 96: 'Low (96k)' };

  const quality = () => {
    const saved = localStorage.getItem(KEY);
    return saved in OPTIONS ? saved : '320';
  };
  const pickUrl = (url) =>
    /^https:\/\/[^/]*\.saavncdn\.com\//.test(url)
      ? url.replace(/_320\.mp4(?=$|\?)/, `_${quality()}.mp4`)
      : url;

  const originals = new WeakMap(); // Audio element -> URL the site asked for.
  const swaps = new WeakMap(); // Audio element -> { time, resume } while changing quality.
  const media = HTMLMediaElement.prototype;
  const nativeSrc = Object.getOwnPropertyDescriptor(media, 'src');
  const nativeGetAttribute = Element.prototype.getAttribute;

  Object.defineProperty(media, 'src', {
    ...nativeSrc,
    get() { return originals.get(this) ?? nativeSrc.get.call(this); },
    set(value) {
      swaps.delete(this);
      const url = String(value);
      const picked = pickUrl(url);
      if (picked === url) originals.delete(this);
      else originals.set(this, url);
      nativeSrc.set.call(this, picked);
    },
  });
  media.getAttribute = function (name) {
    const value = nativeGetAttribute.call(this, name);
    return value !== null && name === 'src' ? originals.get(this) ?? value : value;
  };

  // Loads another version of the same song and carries on from the same spot.
  function swap(audio, url) {
    const state = swaps.get(audio) ?? { time: audio.currentTime, resume: !audio.paused };
    swaps.set(audio, state);
    nativeSrc.set.call(audio, url);
    audio.load();
    audio.currentTime = state.time;
    if (state.resume) audio.play().catch(() => {});
  }

  // Hide the reload from the site, or its player would jump back to the start.
  const HIDDEN = ['abort', 'emptied', 'loadstart', 'durationchange', 'loadedmetadata',
    'loadeddata', 'timeupdate', 'seeking', 'seeked', 'waiting', 'stalled', 'suspend',
    'progress', 'play', 'canplay'];
  for (const type of HIDDEN) {
    document.addEventListener(type, (event) => {
      if (!swaps.has(event.target)) return;
      event.stopImmediatePropagation();
      if (type === 'canplay') swaps.delete(event.target);
    }, true);
  }

  // If a song doesn't exist in the chosen quality, play the original instead.
  document.addEventListener('error', (event) => {
    const audio = event.target;
    const original = originals.get(audio);
    if (!original || audio.error?.code !== MediaError.MEDIA_ERR_SRC_NOT_SUPPORTED) return;
    event.stopImmediatePropagation();
    originals.delete(audio);
    swap(audio, original);
  }, true);

  function onChange(event) {
    localStorage.setItem(KEY, event.target.value);
    for (const audio of document.querySelectorAll('audio')) {
      const url = audio.getAttribute('src');
      const picked = url && pickUrl(url);
      if (!picked || picked === nativeSrc.get.call(audio)) continue;
      if (picked === url) originals.delete(audio);
      else originals.set(audio, url);
      swap(audio, picked);
    }
  }

  function addOption() {
    if (location.pathname !== '/music/settings' || document.getElementById(ROW_ID)) return;
    const heading = [...document.querySelectorAll('main p, p')].find(
      (p) => p.textContent.trim().toLowerCase() === 'audio settings',
    );
    const card = heading?.nextElementSibling;
    // Wait for React to take over the page, or it would discard the new row.
    if (!card || !Object.keys(card).some((key) => key.startsWith('__reactProps'))) return;

    const row = document.createElement('div');
    row.id = ROW_ID;
    row.className = 'flex items-center gap-4 px-4 py-3.5 transition-colors';
    row.innerHTML = `
      <div class="w-8 h-8 rounded-lg flex items-center justify-center shrink-0 bg-muted">
        <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"
          stroke-linecap="round" stroke-linejoin="round" class="w-4 h-4" aria-hidden="true">
          <path d="M2 10v3M6 6v11M10 3v18M14 8v7M18 5v13M22 10v3"/>
        </svg>
      </div>
      <div class="flex-1 min-w-0">
        <p class="text-sm font-medium leading-tight">Streaming quality</p>
        <p class="text-xs text-muted-foreground mt-0.5 leading-tight">Lower uses less data</p>
      </div>
      <select aria-label="Streaming quality" class="rounded-md border border-border text-sm shrink-0"
        style="width:140px;height:36px;padding:0 8px;background:#1a1a1a;color:inherit"></select>`;
    const select = row.querySelector('select');
    // Integer keys iterate in ascending order; list the best quality first.
    for (const [value, label] of Object.entries(OPTIONS).reverse()) {
      select.add(new Option(label, value));
    }
    select.value = quality();
    select.addEventListener('change', onChange);
    card.prepend(row);
  }

  new MutationObserver(addOption).observe(document, { childList: true, subtree: true });
  // Taking over the page doesn't change the DOM, so also check on a timer.
  setInterval(addOption, 1000);
})();
