package com.games.ulartangga

import java.util.Calendar

internal object ReminderPlan {
    private const val HOUR = 18

    fun date(now: Calendar) = now.get(Calendar.YEAR) * 10000 +
        (now.get(Calendar.MONTH) + 1) * 100 + now.get(Calendar.DAY_OF_MONTH)

    // Hitung ulang berdasarkan jam setempat, termasuk saat zona waktu berubah.
    fun next(now: Calendar): Long {
        val next = now.clone() as Calendar
        next.set(Calendar.HOUR_OF_DAY, HOUR)
        next.set(Calendar.MINUTE, 0)
        next.set(Calendar.SECOND, 0)
        next.set(Calendar.MILLISECOND, 0)
        if (!next.after(now)) next.add(Calendar.DAY_OF_MONTH, 1)
        return next.timeInMillis
    }

    fun due(now: Calendar, lastSent: Int, playing: Boolean) =
        !playing && date(now) > lastSent && now.get(Calendar.HOUR_OF_DAY) in HOUR..20

    fun message(day: Int, coins: Int, spin: Int, card: Int, attendanceComplete: Boolean) = when {
        coins < day && !attendanceComplete ->
            "Ayo absen di Ular Tangga!" to "Masuk hari ini untuk mendapatkan 5 koin dan melanjutkan absensimu."
        coins < day -> "Bonus harianmu sudah siap!" to "Ayo main Ular Tangga lagi dan dapatkan 5 koin hari ini."
        spin < day -> "Spin gratis menunggumu!" to "Putar roda di menu Spin dan lihat hadiahmu hari ini."
        card < day -> "Room Card gratis hari ini" to "Klaim 1 Room Card di Pengaturan dan ajak teman bermain."
        else -> "Siap lempar dadu lagi?" to "Ayo main satu ronde Ular Tangga. Siapa yang sampai di finis duluan?"
    }
}
