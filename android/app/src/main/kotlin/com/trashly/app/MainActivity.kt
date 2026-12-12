package com.trashly.app

import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val oauthChannelName = "com.trashly.app/oauth"
    private var oauthChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        oauthChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            oauthChannelName,
        ).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "openBrowser" -> {
                        val url = call.argument<String>("url")
                        if (url.isNullOrBlank()) {
                            result.error("INVALID_URL", "Missing OAuth URL", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                                addCategory(Intent.CATEGORY_BROWSABLE)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("LAUNCH_FAILED", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        val uri = intent.data
        if (uri != null && uri.scheme == "trashly") {
            oauthChannel?.invokeMethod("onDeepLink", uri.toString())
            // Strip the custom-scheme URI before forwarding to FlutterActivity so
            // GoRouter does not treat /callback?session_id=... as an app route.
            val sanitized = Intent(intent).apply { data = null }
            super.onNewIntent(sanitized)
            setIntent(sanitized)
            return
        }
        super.onNewIntent(intent)
        setIntent(intent)
    }
}
