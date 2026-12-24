package com.poco.schedulewidget

import android.graphics.Color

enum class Phase { LESSON, BREAK, BEFORE, NIGHT, DONE, DAYOFF, EMPTY }

/**
 * @param day     день, чьи уроки показаны (0 = понедельник)
 * @param current номер показанного урока в списке (с нуля)
 * @param left    секунд до конца урока / начала; null — таймер не нужен
 */
object VacationSeason {
    const val SUMMER = 0
    const val AUTUMN = 1
    const val WINTER = 2
    const val SPRING = 3

    val labels = listOf("Летние", "Осенние", "Зимние", "Весенние")

    fun color(season: Int): Int = when (season.coerceIn(SUMMER, SPRING)) {
        SUMMER -> Color.rgb(0xFF, 0xC4, 0x00)
        AUTUMN -> Color.rgb(0xFF, 0x7A, 0x18)
        WINTER -> Color.rgb(0x12, 0xB8, 0xFF)
        SPRING -> Color.rgb(0x22, 0xD0, 0x70)
        else -> Color.rgb(0xFF, 0xC4, 0x00)
    }

    fun icon(season: Int): String = when (season.coerceIn(SUMMER, SPRING)) {
        SUMMER -> "🏖️"
        AUTUMN -> "🍂"
        WINTER -> "❄️"
        SPRING -> "🌸"
        else -> "🏖️"
    }
}

data class State(
    val phase: Phase, val day: Int, val lessons: List<Lesson>,
    val current: Int, val left: Long?, val tomorrow: Boolean = false,
    val manualVacation: Boolean = false,
    val vacationSeason: Int = VacationSeason.SUMMER
) {
    val main: Lesson? get() = lessons.getOrNull(current)
    /** Показаны уроки не сегодняшнего дня. */
    val otherDay: Boolean get() = phase == Phase.DONE || phase == Phase.DAYOFF
}

object Resolver {
    /** week — 7 списков уроков, today 0..6, second — секунды от полуночи. */
    fun resolve(week: List<List<Lesson>>, today: Int, second: Int): State {
        val list = week[today]
        val minute = second / 60
        list.forEachIndexed { i, l ->
            if (l.subject.startsWith("✕ ")) return@forEachIndexed
            if (minute >= l.start && minute < l.end) {
                return State(Phase.LESSON, today, list, i, l.end * 60L - second)
            }
            if (minute < l.start) {
                val phase = when {
                    i > 0 && list.take(i).any { it.subject.startsWith("✕ ") } -> Phase.BEFORE
                    i > 0 -> Phase.BREAK
                    minute < 5 * 60 -> Phase.NIGHT
                    else -> Phase.BEFORE
                }
                return State(phase, today, list, i, l.start * 60L - second)
            }
        }
        if (today == 6 || today == 5) {
            val monday = week[0]
            return State(Phase.DAYOFF, 6, monday, 0, null, true)
        }
        for (step in 1..7) {
            val d = (today + step) % 7
            if (week[d].isNotEmpty()) {
                val phase = if (list.isEmpty()) Phase.DAYOFF else Phase.DONE
                return State(phase, d, week[d], 0, null, step == 1)
            }
        }
        return State(Phase.EMPTY, today, emptyList(), 0, null)
    }
}
