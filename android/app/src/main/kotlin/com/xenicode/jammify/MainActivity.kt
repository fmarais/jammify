package com.xenicode.jammify

import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.webviewflutter.WebViewFlutterAndroidExternalApi

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "jammify/native")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // webview_flutter has no document-start injection on Android.
                    "addDocumentStartScript" -> {
                        val id = call.argument<Number>("webViewId")!!.toLong()
                        val webView = WebViewFlutterAndroidExternalApi.getWebView(flutterEngine, id)
                        val supported = webView != null &&
                            WebViewFeature.isFeatureSupported(WebViewFeature.DOCUMENT_START_SCRIPT)
                        if (supported) {
                            WebViewCompat.addDocumentStartJavaScript(
                                webView!!,
                                call.argument<String>("script")!!,
                                setOf(call.argument<String>("origin")!!),
                            )
                        }
                        result.success(supported)
                    }
                    "moveToBackground" -> result.success(moveTaskToBack(true))
                    else -> result.notImplemented()
                }
            }
    }
}
