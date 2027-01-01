package com.resurrect.grove

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterFragmentActivity() {

    private val CHANNEL = "com.grove.app/widgets"
    private val CRYPTO_CHANNEL = "com.grove.app/crypto"

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Sobriety data on screen: block screenshots, screen recording
        // and the recents-screen preview.
        window.setFlags(
            WindowManager.LayoutParams.FLAG_SECURE,
            WindowManager.LayoutParams.FLAG_SECURE
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        .setMethodCallHandler { call, result ->
            when (call.method) {

                "getFilesDir" -> {
                    result.success(filesDir.absolutePath)
                }

                "saveTreeImage" -> {
                    try {
                        val habitId = call.argument<String>("habitId")
                        ?: return@setMethodCallHandler result.error(
                            "MISSING_ARG", "habitId is required", null)
                        val bytes = call.argument<ByteArray>("bytes")
                        ?: return@setMethodCallHandler result.error(
                            "MISSING_ARG", "bytes is required", null)

                        val dir = File(filesDir, "grove_trees")
                        if (!dir.exists()) dir.mkdirs()

                            val file = File(dir, "$habitId.png")
                            FileOutputStream(file).use { it.write(bytes) }

                            result.success(null)
                    } catch (e: Exception) {
                        result.error("SAVE_FAILED", e.message, null)
                    }
                }

                "updateWidgets" -> {
                    refreshAllWidgets()
                    result.success(null)
                }

                "startPanicLock" -> {
                    // Pin the app to the screen: blocks Home, Recents,
                    // notification shade and quick settings until the
                    // timer ends. Without device-owner provisioning the
                    // user can still unpin with the system gesture.
                    try {
                        window.addFlags(
                            WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                        )
                        startLockTask()
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }

                "stopPanicLock" -> {
                    try {
                        stopLockTask()
                    } catch (_: Exception) {
                    }
                    window.clearFlags(
                        WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                    )
                    result.success(null)
                }

                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CRYPTO_CHANNEL)
        .setMethodCallHandler { call, result ->
            val text = call.argument<String>("text")
            if (text == null) {
                result.error("MISSING_ARG", "text is required", null)
                return@setMethodCallHandler
            }
            try {
                when (call.method) {
                    "encrypt" -> result.success(GroveCrypto.encrypt(text))
                    "decrypt" -> result.success(GroveCrypto.decrypt(text))
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("CRYPTO_FAILED", e.message, null)
            }
        }
    }

    private fun refreshAllWidgets() {
        val mgr = AppWidgetManager.getInstance(this)
        listOf(
            CalendarWidgetProvider::class.java,
            TreeWidgetProvider::class.java,
            CheckInWidgetProvider::class.java
        ).forEach { cls ->
            val ids = mgr.getAppWidgetIds(ComponentName(this, cls))
            if (ids.isNotEmpty()) {
                sendBroadcast(Intent(AppWidgetManager.ACTION_APPWIDGET_UPDATE).apply {
                    component = ComponentName(this@MainActivity, cls)
                    putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
                })
            }
        }
    }
}
