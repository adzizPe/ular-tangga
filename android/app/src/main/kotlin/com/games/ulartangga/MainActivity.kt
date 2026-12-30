package com.games.ulartangga

import android.app.KeyguardManager
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import com.google.android.play.core.appupdate.AppUpdateManagerFactory
import com.google.android.play.core.install.model.UpdateAvailability
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    private var reminderRequest: io.flutter.plugin.common.MethodChannel.Result? = null

    private fun reminders(call: io.flutter.plugin.common.MethodCall, result: io.flutter.plugin.common.MethodChannel.Result) {
        val prefs = DailyReminder.preferences(this)
        when (call.method) {
            "rewards" -> {
                prefs.edit()
                    .putInt("coinDay", call.argument<Int>("coinDay") ?: 0)
                    .putInt("spin", call.argument<Int>("spin") ?: 0)
                    .putInt("giftDay", call.argument<Int>("giftDay") ?: 0)
                    .putBoolean("complete", call.argument<Boolean>("complete") == true)
                    .apply()
                return result.success(null)
            }
            "status" -> return result.success(prefs.getBoolean("enabled", false) && DailyReminder.allowed(this))
            "start" -> if (!prefs.contains("enabled")) prefs.edit().putBoolean("enabled", true).apply()
            "setEnabled" -> prefs.edit().putBoolean("enabled", call.arguments == true).apply()
            else -> return result.notImplemented()
        }
        val manual = call.method == "setEnabled"
        if (prefs.getBoolean("enabled", false) && !DailyReminder.allowed(this)) {
            val asked = prefs.getBoolean("asked", false)
            if (Build.VERSION.SDK_INT >= 33 &&
                checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED &&
                (!asked || (manual && shouldShowRequestPermissionRationale(android.Manifest.permission.POST_NOTIFICATIONS)))) {
                if (reminderRequest != null) return result.success(false)
                reminderRequest = result
                prefs.edit().putBoolean("asked", true).apply()
                requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 8020)
                return
            }
            if (manual) {
                val settings = if (Build.VERSION.SDK_INT >= 26) {
                    Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                        .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                } else {
                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                }
                if (settings.resolveActivity(packageManager) != null) startActivity(settings)
            }
        }
        result.success(DailyReminder.update(this))
    }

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
        if (requestCode == 8020) {
            val pending = reminderRequest
            reminderRequest = null
            pending?.success(DailyReminder.update(this))
        }
        if (requestCode == 8018) {
            micRequest?.success(checkSelfPermission(mic) == android.content.pm.PackageManager.PERMISSION_GRANTED)
            micRequest = null
        }
    }
    private val sound by lazy { GameAudio(this) }

    override fun configureFlutterEngine(engine: io.flutter.embedding.engine.FlutterEngine) {
        super.configureFlutterEngine(engine)
        io.flutter.plugin.common.MethodChannel(engine.dartExecutor.binaryMessenger, "com.games.ulartangga/reminders")
            .setMethodCallHandler(::reminders)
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
    override fun onResume() {
        super.onResume()
        DailyReminder.opened(this)
    }
    override fun onPause() { DailyReminder.playing = false; sound.sync(false,false); super.onPause() }
    override fun onDestroy() { sound.release(); super.onDestroy() }
}
