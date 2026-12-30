package com.games.ulartangga

import java.util.Calendar
import java.util.TimeZone
import org.junit.Assert.*
import org.junit.Test

class ReminderPlanTest {
    private fun at(hour: Int, zone: String = "Asia/Jakarta") =
        Calendar.getInstance(TimeZone.getTimeZone(zone)).apply {
            clear()
            set(2026, Calendar.DECEMBER, 31, hour, 0)
        }

    @Test fun nextLocalEvening() {
        for (zone in listOf("Asia/Jakarta", "Asia/Makassar", "Asia/Jayapura")) {
            assertEquals(at(18, zone).timeInMillis, ReminderPlan.next(at(17, zone)))
            val tomorrow = at(18, zone).apply { add(Calendar.DATE, 1) }
            assertEquals(20270101, ReminderPlan.date(tomorrow))
            assertEquals(tomorrow.timeInMillis, ReminderPlan.next(at(18, zone)))
        }
    }

    @Test fun neverDuplicateOrInterrupt() {
        assertTrue(ReminderPlan.due(at(18), 20261230, false))
        assertTrue(ReminderPlan.due(at(20), 0, false))
        assertFalse(ReminderPlan.due(at(18), 0, true))
        assertFalse(ReminderPlan.due(at(19), 20261231, false))
        assertFalse(ReminderPlan.due(at(19), 20270101, false))
        assertFalse(ReminderPlan.due(at(21), 0, false))
        assertFalse(ReminderPlan.due(at(2), 0, false))
    }

    @Test fun rewardMessageMatchesProgress() {
        val day = 20261231
        fun title(coins: Int, spin: Int, card: Int, done: Boolean = false) =
            ReminderPlan.message(day, coins, spin, card, done).first
        assertTrue(title(0,0,0).contains("absen"))
        assertFalse(title(0,0,0,true).contains("absen"))
        assertTrue(title(day,0,0).contains("Spin"))
        assertTrue(title(day,day,0).contains("Room Card"))
        assertTrue(title(day,day,day).contains("dadu"))
    }
}
