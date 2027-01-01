package com.games.ulartangga

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import java.util.Calendar

class DailyReminder : BroadcastReceiver() {
    companion object {
        const val CHANNEL = "hadiah_harian"
        private const val ID = 1810
        private const val ACTION = "com.games.ulartangga.DAILY_REWARD"
        private const val FLAGS = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        var playing = false

        fun preferences(context: Context) = context.getSharedPreferences("reminders", Context.MODE_PRIVATE)

        fun allowed(context: Context): Boolean {
            val manager = context.getSystemService(NotificationManager::class.java)
            return manager.areNotificationsEnabled() && (Build.VERSION.SDK_INT < 26 ||
                manager.getNotificationChannel(CHANNEL)?.importance != NotificationManager.IMPORTANCE_NONE)
        }

        fun update(context: Context): Boolean {
            val prefs = preferences(context)
            val manager = context.getSystemService(NotificationManager::class.java)
            val alarm = context.getSystemService(AlarmManager::class.java)
            val trigger = PendingIntent.getBroadcast(context, ID,
                Intent(context, DailyReminder::class.java).setAction(ACTION), FLAGS)
            if (!prefs.getBoolean("enabled", false) || !allowed(context)) {
                alarm.cancel(trigger)
                manager.cancel(ID)
                return false
            }
            if (Build.VERSION.SDK_INT >= 26) {
                manager.createNotificationChannel(NotificationChannel(
                    CHANNEL, "Pengingat harian", NotificationManager.IMPORTANCE_DEFAULT
                ).apply {
                    description = "Ajakan bermain, absensi, dan hadiah harian Ular Tangga."
                })
            }
            // PendingIntent yang sama mengganti jadwal lama, tanpa alarm presisi.
            alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,
                ReminderPlan.next(Calendar.getInstance()), trigger)
            return true
        }

        fun opened(context: Context) {
            playing = true
            context.getSystemService(NotificationManager::class.java).cancel(ID)
            if (preferences(context).contains("enabled")) update(context)
        }
    }

    @Suppress("DEPRECATION")
    override fun onReceive(context: Context, intent: Intent) {
        if (!update(context) || intent.action != ACTION) return
        val prefs = preferences(context)
        val now = Calendar.getInstance()
        if (!ReminderPlan.due(now, prefs.getInt("lastSent", 0), playing)) return
        val day = ReminderPlan.date(now)
        val (title, text) = ReminderPlan.message(day, prefs.getInt("coinDay", 0),
            prefs.getInt("spin", 0), prefs.getInt("giftDay", 0), prefs.getBoolean("complete", false))
        val open = PendingIntent.getActivity(context, ID,
            Intent(context, MainActivity::class.java)
                .setAction(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
                .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP), FLAGS)
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL)
            else Notification.Builder(context)
        val notification = builder.setSmallIcon(R.drawable.ic_notification_snake)
            .setLargeIcon(Icon.createWithResource(context, R.drawable.ic_game))
            .setColor(0xff14644c.toInt()).setContentTitle(title).setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(text))
            .setCategory(Notification.CATEGORY_REMINDER).setContentIntent(open)
            .setAutoCancel(true).build()
        try {
            context.getSystemService(NotificationManager::class.java).notify(ID, notification)
            prefs.edit().putInt("lastSent", day).apply()
        } catch (_: SecurityException) {
            // Izin dapat dicabut sesudah alarm diterima.
            update(context)
        }
    }
}
