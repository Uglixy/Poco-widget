package com.poco.schedulewidget

enum class Phase { LESSON, BREAK, BEFORE, NIGHT, DONE, DAYOFF, EMPTY }

/**
 * @param day      день, чьи уроки показаны (0 = понедельник)
 * @param current  номер показанного урока в списке (с нуля)
 * @param left     секунд до конца урока / начала; null — таймер не нужен
 * @param sleepy   первый урок отменён, можно поспать
 * @param chill    суббота после уроков или воскресенье
 * @param holidays дней до каникул (если не больше 7)
 */
data class State(
    val phase: Phase, val day: Int, val lessons: List<Lesson>,
    val current: Int, val left: Long?, val tomorrow: Boolean = false,
    val today: Int = day, val sleepy: Boolean = false, val chill: Boolean = false,
    val holidays: Int? = null
) {
    val main: Lesson? get() = lessons.getOrNull(current)
    /** Показаны уроки не сегодняшнего дня. */
    val otherDay: Boolean get() = phase == Phase.DONE || phase == Phase.DAYOFF
    /** Последние две минуты урока или перемены. */
    val hot: Boolean get() = (phase == Phase.LESSON || phase == Phase.BREAK) && left != null && left <= 120
    /** Отсчёт идёт до первого урока — можно посчитать сон. */
    val night: Boolean get() = left != null && (phase == Phase.NIGHT || otherDay)
    /** Чистый сон: минус 45 минут на сборы. */
    val sleep: Long? get() = if (night) maxOf(0L, left!! - 45 * 60) else null

    /** «Завтра 6 уроков · Не забудь форму» */
    val hint: String?
        get() {
            if (!otherDay && phase != Phase.NIGHT) return null
            val active = lessons.filter { !it.cancelled }
            if (active.isEmpty()) return null
            val whenText = when {
                !otherDay -> "Сегодня"
                tomorrow -> "Завтра"
                else -> Schedule.DAY_SHORT[day]
            }
            val n = active.size
            val word = when {
                n % 100 in 11..14 -> "уроков"
                n % 10 == 1 -> "урок"
                n % 10 in 2..4 -> "урока"
                else -> "уроков"
            }
            val sport = active.any { Subjects.find(it.subject).name == "Физкультура" }
            return "$whenText $n $word" + if (sport) " · Не забудь форму" else ""
        }
}

object Resolver {
    /** week — 7 списков уроков, today 0..6, second — секунды от полуночи. */
    fun resolve(week: List<List<Lesson>>, today: Int, second: Int): State {
        val list = week[today]
        val minute = second / 60
        val active = list.indices.filter { !list[it].cancelled }
        val chill = today == 6 || (today == 5 && active.all { minute >= list[it].end })
        active.forEachIndexed { n, i ->
            val l = list[i]
            if (minute >= l.start && minute < l.end) {
                return State(Phase.LESSON, today, list, i, l.end * 60L - second)
            }
            if (minute < l.start) {
                val phase = when {
                    n > 0 -> Phase.BREAK
                    minute < 5 * 60 -> Phase.NIGHT
                    else -> Phase.BEFORE
                }
                return State(phase, today, list, i, l.start * 60L - second,
                    sleepy = n == 0 && list.first().cancelled)
            }
        }
        for (step in 1..7) {
            val d = (today + step) % 7
            val first = week[d].indexOfFirst { !it.cancelled }
            if (first >= 0) {
                val phase = if (list.isEmpty()) Phase.DAYOFF else Phase.DONE
                // Вечером перед учебным днём уже тикает отсчёт до первого урока.
                val left = if (step == 1 && minute >= 20 * 60) 86400L - second + week[d][first].start * 60L else null
                return State(phase, d, week[d], first, left, step == 1, today = today,
                    sleepy = first > 0, chill = chill)
            }
        }
        return State(Phase.EMPTY, today, emptyList(), 0, null, chill = chill)
    }
}
