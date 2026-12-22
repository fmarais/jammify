import 'dart:io';

import 'package:audio_service/audio_service.dart';

/// Mirrors the web player's state into the Android media notification and lock
/// screen, and sends button presses back to the page.
class WebMediaHandler extends BaseAudioHandler {
  /// Runs a media session action in the page. Set once the web view exists.
  Future<void> Function(String action, [Map<String, Object?> details])?
  sendAction;

  void onWebMessage(Map<String, dynamic> message) {
    final data = message['data'];
    switch (message['type']) {
      case 'metadata':
        final artwork = data['artwork'] as String?;
        mediaItem.add(
          MediaItem(
            id: '${data['title']}|${data['artist']}|${data['album']}',
            title: data['title'] as String,
            artist: data['artist'] as String,
            album: data['album'] as String,
            artUri: artwork == null ? null : Uri.tryParse(artwork),
          ),
        );
      case 'state':
        _update(playing: data == 'playing');
      case 'position':
        final item = mediaItem.value;
        final duration = _seconds(data['duration'] as num);
        if (item != null && item.duration != duration) {
          mediaItem.add(item.copyWith(duration: duration));
        }
        _update(
          position: _seconds(data['position'] as num),
          speed: (data['rate'] as num).toDouble(),
        );
    }
  }

  void _update({bool? playing, Duration? position, double? speed}) {
    final current = playbackState.value;
    final isPlaying = playing ?? current.playing;
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          isPlaying ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
        ],
        androidCompactActionIndices: const [0, 1, 2],
        systemActions: const {MediaAction.seek},
        processingState: AudioProcessingState.ready,
        playing: isPlaying,
        updatePosition: position ?? current.position,
        speed: speed ?? current.speed,
      ),
    );
  }

  static Duration _seconds(num value) =>
      Duration(milliseconds: (value * 1000).round());

  @override
  Future<void> play() async => sendAction?.call('play');

  @override
  Future<void> pause() async => sendAction?.call('pause');

  @override
  Future<void> skipToNext() async => sendAction?.call('nexttrack');

  @override
  Future<void> skipToPrevious() async => sendAction?.call('previoustrack');

  @override
  Future<void> seek(Duration position) async =>
      sendAction?.call('seekto', {'seekTime': position.inMilliseconds / 1000});

  @override
  Future<void> stop() async {
    await pause();
    playbackState.add(PlaybackState());
    await super.stop();
  }

  /// Swiping the app away from recents stops playback. The process has to end
  /// too, otherwise the old page stays in memory with its audio engine open.
  @override
  Future<void> onTaskRemoved() async {
    await stop();
    exit(0);
  }
}
