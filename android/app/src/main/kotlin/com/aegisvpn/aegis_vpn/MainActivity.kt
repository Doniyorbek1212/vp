package com.aegisvpn.aegis_vpn

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import com.wireguard.android.backend.GoBackend
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val METHOD_CHANNEL = "com.aegisvpn/vpn"
        private const val STATE_EVENT_CHANNEL = "com.aegisvpn/vpn_state"
        private const val VPN_PERMISSION_REQUEST_CODE = 4201
    }

    private var pendingPrepareResult: MethodChannel.Result? = null
    private var stateEventSink: EventChannel.EventSink? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, STATE_EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    stateEventSink = events
                    WireGuardManager.stateListener = { state ->
                        mainHandler.post { stateEventSink?.success(state) }
                    }
                    events?.success(WireGuardManager.currentState)
                }

                override fun onCancel(arguments: Any?) {
                    stateEventSink = null
                    WireGuardManager.stateListener = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "prepare" -> {
                        val intent = GoBackend.VpnService.prepare(this)
                        if (intent != null) {
                            pendingPrepareResult = result
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, VPN_PERMISSION_REQUEST_CODE)
                        } else {
                            result.success(true)
                        }
                    }
                    "connect" -> {
                        val wgQuick = call.argument<String>("wgQuickConfig") ?: ""
                        val bypassed = call.argument<List<String>>("bypassedApps") ?: emptyList()
                        WireGuardManager.connect(this, wgQuick, bypassed) { ok ->
                            mainHandler.post { result.success(ok) }
                        }
                    }
                    "disconnect" -> {
                        WireGuardManager.disconnect(this) {
                            mainHandler.post { result.success(null) }
                        }
                    }
                    "openVpnSettings" -> {
                        try {
                            startActivity(Intent(Settings.ACTION_VPN_SETTINGS))
                            result.success(true)
                        } catch (e: ActivityNotFoundException) {
                            result.success(false)
                        }
                    }
                    "getStats" -> {
                        result.success(WireGuardManager.getSessionStats(this))
                    }
                    "getInstalledApps" -> {
                        val pm = packageManager
                        val mainIntent = Intent(Intent.ACTION_MAIN, null).apply {
                            addCategory(Intent.CATEGORY_LAUNCHER)
                        }
                        val apps = pm.queryIntentActivities(mainIntent, 0)
                            .mapNotNull { info ->
                                val pkg = info.activityInfo?.packageName ?: return@mapNotNull null
                                if (pkg == packageName) return@mapNotNull null
                                val label = info.loadLabel(pm)?.toString()?.trim().orEmpty()
                                if (label.isEmpty()) return@mapNotNull null
                                mapOf("name" to label, "packageId" to pkg)
                            }
                            .distinctBy { it["packageId"] }
                            .sortedBy { (it["name"] ?: "").lowercase() }
                        result.success(apps)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == VPN_PERMISSION_REQUEST_CODE) {
            pendingPrepareResult?.success(resultCode == Activity.RESULT_OK)
            pendingPrepareResult = null
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }
}
