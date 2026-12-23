package com.poco.schedulewidget

import android.content.Context
import android.graphics.Color

/** Настройки оформления. */
data class Look(
    val style: Int = MATTE, val accent: Int = DEFAULT_ACCENT, val bySubject: Boolean = false,
    val room: Boolean = true, val time: Boolean = true, val next: Boolean = true
) {
    fun accentFor(subject: Subject?): Int = if (bySubject && subject != null) subject.color else accent

    fun save(c: Context) {
        Schedule.prefs(c).edit().putInt("v2_style", style).putInt("v2_accent", accent)
            .putBoolean("v2_by_subject", bySubject).putBoolean("v2_room", room)
            .putBoolean("v2_time", time).putBoolean("v2_next", next).apply()
    }

    companion object {
        const val MATTE = 0
        const val GRADIENT = 1
        const val LIGHT = 2
        val DEFAULT_ACCENT = Color.rgb(0x8B, 0x7C, 0xFF)

        fun load(c: Context): Look {
            val p = Schedule.prefs(c)
            return Look(
                p.getInt("v2_style", MATTE), p.getInt("v2_accent", DEFAULT_ACCENT),
                p.getBoolean("v2_by_subject", false), p.getBoolean("v2_room", true),
                p.getBoolean("v2_time", true), p.getBoolean("v2_next", true)
            )
        }
    }
}

fun alpha(color: Int, a: Float): Int = (color and 0x00FFFFFF) or ((a * 255).toInt().coerceIn(0, 255) shl 24)
