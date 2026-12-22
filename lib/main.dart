import 'dart:convert';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import 'media_handler.dart';

const _origin = 'https://jammify-music.vercel.app';
const _startUrl = '$_origin/music/settings';
const _background = Color(0xFF121212);
const _native = MethodChannel('jammify/native');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // iOS handles background audio and lock screen controls in WKWebView itself.
  WebMediaHandler? handler;
  if (Platform.isAndroid) {
    handler = await AudioService.init(
      builder: WebMediaHandler.new,
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.xenicode.jammify.playback',
        androidNotificationChannelName: 'Playback',
        androidNotificationIcon: 'drawable/ic_stat_music',
        // Android blocks restarting a foreground service from the background, so
        // keep it running through pauses and track changes.
        androidStopForegroundOnPause: false,
      ),
    );
    // Pause when headphones are unplugged.
    final session = await AudioSession.instance;
    session.becomingNoisyEventStream.listen((_) => handler?.pause());
  }

  runApp(JammifyApp(handler: handler));
}

class JammifyApp extends StatelessWidget {
  const JammifyApp({super.key, this.handler});

  final WebMediaHandler? handler;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Jammify',
    debugShowCheckedModeBanner: false,
    theme: ThemeData.dark().copyWith(scaffoldBackgroundColor: _background),
    home: PlayerPage(handler: handler),
  );
}

class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key, this.handler});

  final WebMediaHandler? handler;

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  late final WebViewController _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController.fromPlatformCreationParams(
      Platform.isIOS
          ? WebKitWebViewControllerCreationParams(
              allowsInlineMediaPlayback: true,
              mediaTypesRequiringUserAction: const {},
            )
          : const PlatformWebViewControllerCreationParams(),
    );
    _load();
  }

  Future<void> _load() async {
    await _controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    await _controller.setBackgroundColor(_background);
    await _controller.setNavigationDelegate(
      NavigationDelegate(
        onNavigationRequest: (request) =>
            const {
              'http',
              'https',
              'about',
              'blob',
              'data',
            }.contains(Uri.tryParse(request.url)?.scheme)
            ? NavigationDecision.navigate
            : NavigationDecision.prevent,
        onWebResourceError: _onError,
      ),
    );

    final platform = _controller.platform;
    if (platform is AndroidWebViewController) {
      await platform.setMediaPlaybackRequiresUserGesture(false);
      await _addStartScript(
        platform.webViewIdentifier,
        'assets/streaming_quality.js',
      );
      await _connectMediaControls(platform);
    } else if (platform is WebKitWebViewController) {
      await _addStartScript(
        platform.webViewIdentifier,
        'assets/streaming_quality.js',
      );
      await platform.setAllowsBackForwardNavigationGestures(true);
    }
    await _controller.loadRequest(Uri.parse(_startUrl));
  }

  /// Runs a script before the page's own code on every page load.
  Future<void> _addStartScript(int webViewId, String asset) async {
    await _native.invokeMethod<bool>('addDocumentStartScript', {
      'webViewId': webViewId,
      'origin': _origin,
      'script': await rootBundle.loadString(asset),
    });
  }

  Future<void> _connectMediaControls(AndroidWebViewController platform) async {
    final handler = widget.handler;
    if (handler == null) return;

    await _controller.addJavaScriptChannel(
      'JammifyMedia',
      onMessageReceived: (message) => handler.onWebMessage(
        jsonDecode(message.message) as Map<String, dynamic>,
      ),
    );
    await _addStartScript(
      platform.webViewIdentifier,
      'assets/media_session_bridge.js',
    );
    handler
        .sendAction = (action, [details = const {}]) => _controller.runJavaScript(
      'window.__jammifyMedia?.(${jsonEncode(action)}, ${jsonEncode(details)})',
    );
  }

  void _onError(WebResourceError error) {
    if (error.errorType == WebResourceErrorType.webContentProcessTerminated) {
      _controller.reload();
    } else if (error.isForMainFrame ?? false) {
      // -999 is iOS reporting a navigation replaced by a newer one.
      if (error.errorCode != -999) setState(() => _failed = true);
    }
  }

  void _retry() {
    setState(() => _failed = false);
    _controller.loadRequest(Uri.parse(_startUrl));
  }

  Future<void> _onBack() async {
    if (await _controller.canGoBack()) {
      await _controller.goBack();
    } else {
      // Closing the activity would stop the music, so go to the home screen.
      await _native.invokeMethod<bool>('moveToBackground');
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _onBack();
    },
    child: Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            WebViewWidget(controller: _controller),
            if (_failed)
              ColoredBox(
                color: _background,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text("Can't reach Jammify"),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _retry,
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
