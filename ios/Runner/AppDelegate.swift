import AVFoundation
import Flutter
import UIKit
import WebKit
import webview_flutter_wkwebview

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Playback category keeps audio going with the screen off or the mute switch on.
    try? AVAudioSession.sharedInstance().setCategory(.playback)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    // webview_flutter has no public document-start injection.
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "JammifyNative") else {
      return
    }
    FlutterMethodChannel(name: "jammify/native", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        guard call.method == "addDocumentStartScript",
          let args = call.arguments as? [String: Any],
          let id = args["webViewId"] as? NSNumber,
          let script = args["script"] as? String
        else {
          result(FlutterMethodNotImplemented)
          return
        }
        let webView = FWFWebViewFlutterWKWebViewExternalAPI.webView(
          forIdentifier: id.int64Value, withPluginRegistrar: registrar)
        webView?.configuration.userContentController.addUserScript(
          WKUserScript(source: script, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        result(webView != nil)
      }
  }
}
