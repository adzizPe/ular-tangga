package com.games.ulartangga

import android.app.KeyguardManager
import android.content.Intent
import android.net.Uri
import com.google.android.play.core.appupdate.AppUpdateManagerFactory
import com.google.android.play.core.install.model.UpdateAvailability
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    private var micRequest: io.flutter.plugin.common.MethodChannel.Result? = null
    private var approval: io.flutter.plugin.common.MethodChannel.Result? = null

    // Kunci layar diverifikasi oleh Android. Aplikasi tidak menerima PIN atau pola.
    @Suppress("DEPRECATION")
    private fun approveVoice(result: io.flutter.plugin.common.MethodChannel.Result) {
        if (approval != null) return result.success(false)
        val device = getSystemService(KeyguardManager::class.java)
        val prompt = device.createConfirmDeviceCredentialIntent(
            "Izin orang tua", "Izinkan obrolan suara di Room Teman pada perangkat ini."
        ) ?: return result.error("NO_LOCK", "Kunci layar belum aktif", null)
        approval = result
        try {
            startActivityForResult(prompt, 8019)
        } catch (_: android.content.ActivityNotFoundException) {
            approval = null
            result.error("UNAVAILABLE", "Verifikasi tidak tersedia", null)
        }
    }
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == 8019) {
            val pending = approval
            approval = null
            pending?.success(resultCode == RESULT_OK)
        } else {
            super.onActivityResult(requestCode, resultCode, data)
        }
    }
    private val mic = android.Manifest.permission.RECORD_AUDIO
    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 8018) {
            micRequest?.success(checkSelfPermission(mic) == android.content.pm.PackageManager.PERMISSION_GRANTED)
            micRequest = null
        }
    }
    private val sound by lazy { GameAudio(this) }

    override fun configureFlutterEngine(engine: io.flutter.embedding.engine.FlutterEngine) {
        super.configureFlutterEngine(engine)
        @Suppress("DEPRECATION")
        val screen = if (android.os.Build.VERSION.SDK_INT >= 30) display else windowManager.defaultDisplay
        val mode = screen?.mode
        val hz = screen?.supportedModes
            ?.filter { mode != null && it.physicalWidth == mode.physicalWidth && it.physicalHeight == mode.physicalHeight && it.refreshRate <= 121f }
            ?.maxOfOrNull { it.refreshRate }
        if (mode != null && hz != null && hz > mode.refreshRate) {
            window.attributes = window.attributes.apply { preferredRefreshRate = hz }
        }
        io.flutter.plugin.common.MethodChannel(engine.dartExecutor.binaryMessenger, "com.games.ulartangga/play")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "check" -> AppUpdateManagerFactory.create(this).appUpdateInfo
                        .addOnSuccessListener { info ->
                            result.success(when (info.updateAvailability()) {
                                UpdateAvailability.UPDATE_AVAILABLE, UpdateAvailability.DEVELOPER_TRIGGERED_UPDATE_IN_PROGRESS -> info.availableVersionCode()
                                UpdateAvailability.UPDATE_NOT_AVAILABLE -> 0
                                else -> null
                            })
                        }
                        .addOnFailureListener { result.success(null) }
                    "store" -> {
                        val url = "https://play.google.com/store/apps/details?id=$packageName"
                        val opened = runCatching {
                            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)).setPackage("com.android.vending"))
                        }.recoverCatching { startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url))) }
                        result.success(opened.isSuccess)
                    }
                    else -> result.notImplemented()
                }
            }
        io.flutter.plugin.common.MethodChannel(engine.dartExecutor.binaryMessenger, "com.games.ulartangga/audio")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "approveVoice" -> return@setMethodCallHandler approveVoice(result)
                    "requestMic" -> {
                        if (checkSelfPermission(mic) == android.content.pm.PackageManager.PERMISSION_GRANTED)
                            return@setMethodCallHandler result.success(true)
                        if (micRequest != null) return@setMethodCallHandler result.success(false)
                        micRequest = result
                        requestPermissions(arrayOf(mic), 8018)
                        return@setMethodCallHandler
                    }
                    "config" -> return@setMethodCallHandler result.success(listOf(BuildConfig.BANNER, BuildConfig.INTERSTITIAL, BuildConfig.ORIGIN, BuildConfig.REWARDED))
                    "sync" -> sound.sync(call.argument<Boolean>("music")==true, call.argument<Boolean>("effects")==true, call.argument<Boolean>("game")==true, call.argument<Boolean>("voice")==true)
                    "play" -> sound.play(call.arguments as String)
                    else -> return@setMethodCallHandler result.notImplemented()
                }
                result.success(null)
            }
    }
    override fun onPause() { sound.sync(false,false); super.onPause() }
    override fun onDestroy() { sound.release(); super.onDestroy() }
}
