import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jammify/media_handler.dart';

void main() {
  late WebMediaHandler handler;
  setUp(() => handler = WebMediaHandler());

  test('page messages update the media item and playback state', () {
    handler.onWebMessage({
      'type': 'metadata',
      'data': {'title': 'Song', 'artist': 'A', 'album': 'B', 'artwork': null},
    });
    handler.onWebMessage({'type': 'state', 'data': 'playing'});
    handler.onWebMessage({
      'type': 'position',
      'data': {'duration': 200, 'position': 12.5, 'rate': 1},
    });

    expect(handler.mediaItem.value?.title, 'Song');
    expect(handler.mediaItem.value?.duration, const Duration(seconds: 200));
    expect(handler.playbackState.value.playing, isTrue);
    expect(
      handler.playbackState.value.updatePosition,
      const Duration(milliseconds: 12500),
    );
    expect(handler.playbackState.value.controls, contains(MediaControl.pause));
  });

  test('system controls are forwarded to the page', () async {
    final sent = <String>[];
    handler.sendAction = (action, [details = const {}]) async =>
        sent.add('$action$details');

    await handler.play();
    await handler.skipToNext();
    await handler.seek(const Duration(milliseconds: 1500));

    expect(sent, ['play{}', 'nexttrack{}', 'seekto{seekTime: 1.5}']);
  });
}
