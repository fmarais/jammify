// Android WebView does not connect navigator.mediaSession to the system, so this
// replaces it and forwards the site's metadata, state and position to the app.
(() => {
  if (window.__jammifyMedia) return;
  const handlers = {};
  const send = (type, data) =>
    window.JammifyMedia.postMessage(JSON.stringify({ type, data }));

  let metadata = null;
  let playbackState = 'none';
  let last = null; // Last position sent, used to skip redundant updates.

  class Metadata {
    constructor(init = {}) {
      this.title = init.title || '';
      this.artist = init.artist || '';
      this.album = init.album || '';
      this.artwork = (init.artwork || []).map((a) => ({
        ...a,
        src: new URL(a.src, location.href).href,
      }));
    }
  }

  const session = {
    get metadata() { return metadata; },
    set metadata(value) {
      metadata = value;
      last = null;
      if (value) {
        send('metadata', {
          title: value.title,
          artist: value.artist,
          album: value.album,
          artwork: value.artwork.length ? value.artwork[value.artwork.length - 1].src : null,
        });
      }
    },
    get playbackState() { return playbackState; },
    set playbackState(value) {
      if (value === playbackState) return;
      playbackState = value;
      last = null;
      send('state', value);
    },
    setActionHandler(action, handler) { handlers[action] = handler; },
    setPositionState(state) {
      if (!state || !Number.isFinite(state.duration)) return;
      const now = performance.now();
      const position = state.position || 0;
      const rate = state.playbackRate || 1;
      if (last && last.duration === state.duration && last.rate === rate) {
        const elapsed = playbackState === 'playing' ? ((now - last.at) / 1000) * rate : 0;
        if (Math.abs(last.position + elapsed - position) < 1.5) return;
      }
      last = { duration: state.duration, position, rate, at: now };
      send('position', { duration: state.duration, position, rate });
    },
    setMicrophoneActive() {},
    setCameraActive() {},
  };

  Object.defineProperty(navigator, 'mediaSession', { value: session, configurable: true });
  window.MediaMetadata = Metadata;
  window.__jammifyMedia = (action, details = {}) => {
    const handler = handlers[action];
    if (handler) handler({ action, ...details });
  };

  // The site plays through a heavy Web Audio effects chain that defaults to the
  // smallest buffer. Android slows background apps, so that buffer runs dry and
  // the sound turns scratchy. Ask for a large one; 0.2s of latency is harmless.
  const NativeAudioContext = window.AudioContext;
  window.AudioContext = class AudioContext extends NativeAudioContext {
    constructor(options = {}) {
      super({ latencyHint: 0.2, ...options });
    }
  };
})();
