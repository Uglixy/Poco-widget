package com.poco.schedulewidget

import android.content.Context
import org.json.JSONObject

data class Bell(val start: Int, val end: Int)
data class Lesson(val subject: String, val room: String, val start: Int, val end: Int)

fun hhmm(m: Int): String = "%02d:%02d".format(m / 60, m % 60)

/** Формат хранения тот же, что в версии 1.0. */
object Schedule {
    const val PREFS = "schedule_widget_prefs"
    val DAY_SHORT = arrayOf("ПН", "ВТ", "СР", "ЧТ", "ПТ", "СБ", "ВС")
    val DAY_FULL = arrayOf("Понедельник", "Вторник", "Среда", "Четверг", "Пятница", "Суббота", "Воскресенье")

    val DEFAULT_BELLS = listOf(
        "08:30-09:15", "09:25-10:10", "10:25-11:10", "11:25-12:10",
        "12:20-13:05", "13:15-14:00", "14:10-14:55"
    ).joinToString("\n")

    private val DEFAULT_LESSONS = arrayOf(
        "Разговоры о важном\nАлгебра\nРусский язык\nЛитература\nАнглийский язык\nФизкультура",
        "Геометрия\nФизика\nХимия\nИстория\nРусский язык\nИнформатика",
        "Алгебра\nБиология\nГеография\nЛитература\nОбществознание\nТехнология",
        "Физика\nАлгебра\nАнглийский язык\nХимия\nФизкультура\nОБЗР",
        "История\nГеометрия\nРусский язык\nМузыка\nИнформатика\nЛитература",
        "Обществознание\nФизкультура\nБиология\nАлгебра\nАнглийский язык"
    )

    fun prefs(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun parseBells(raw: String): List<Bell> {
        val re = Regex("^(\\d{1,2})[:.](\\d{2})\\s*[-–—]\\s*(\\d{1,2})[:.](\\d{2})$")
        return raw.lines().mapNotNull { line ->
            val g = re.matchEntire(line.trim())?.groupValues ?: return@mapNotNull null
            val (h1, m1, h2, m2) = g.drop(1).map { it.toInt() }
            val s = h1 * 60 + m1
            val e = h2 * 60 + m2
            if (h1 < 24 && h2 < 24 && m1 < 60 && m2 < 60 && s < e) Bell(s, e) else null
        }.sortedBy { it.start }
    }

    fun parseEntries(raw: String): List<Pair<String, String>> = raw.lines()
        .map { it.trim().replace(Regex("^\\d+[.)]\\s*"), "") }
        .filter { it.isNotEmpty() }
        .map { val p = it.split("|", limit = 2); p[0].trim() to p.getOrElse(1) { "" }.trim() }
        .filter { it.first.isNotEmpty() }

    fun commonBells(c: Context): String = prefs(c).getString("bells", null) ?: DEFAULT_BELLS

    private fun bells(c: Context, day: Int): MutableList<Bell> {
        val raw = prefs(c).getString("bells_day_$day", null) ?: commonBells(c)
        return parseBells(raw).ifEmpty { parseBells(DEFAULT_BELLS) }.toMutableList()
    }

    /** Звонков не меньше, чем уроков: недостающие идут через 10 минут по 45. */
    private fun extend(b: MutableList<Bell>, size: Int) {
        while (b.size < size) {
            val s = minOf(b.last().end + 10, 23 * 60)
            b.add(Bell(s, minOf(s + 45, 23 * 60 + 59)))
        }
    }

    /** day: понедельник = 0, воскресенье = 6. */
    fun lessons(c: Context, day: Int): List<Lesson> {
        if (day !in 0..5) return emptyList()
        val week = if (AlternateWeeks.enabled(c)) AlternateWeeks.selected(c) else ""
        val key = if (week.isNotEmpty()) "lessons_${week}_$day" else "lessons_$day"
        val entries = parseEntries(prefs(c).getString(key, null) ?: prefs(c).getString("lessons_$day", null) ?: DEFAULT_LESSONS[day])
        val b = bells(c, day)
        extend(b, entries.size)
        return entries.mapIndexed { i, (s, r) -> Lesson(s, r, b[i].start, b[i].end) }
    }

    fun lessonsForDate(c: Context, date: java.time.LocalDate): List<Lesson> {
        val day = date.dayOfWeek.value - 1
        if (day !in 0..5) return emptyList()
        val week = AlternateWeeks.forDate(c, date)
        val key = if (week.isNotEmpty()) "lessons_${week}_$day" else "lessons_$day"
        val entries = parseEntries(prefs(c).getString(key, null) ?: prefs(c).getString("lessons_$day", null) ?: DEFAULT_LESSONS[day])
        val b = bells(c, day)
        extend(b, entries.size)
        return entries.mapIndexed { i, (subject, room) -> Lesson(subject, room, b[i].start, b[i].end) }
    }

    fun week(c: Context): List<List<Lesson>> = (0..6).map { lessons(c, it) }

    fun save(c: Context, day: Int, list: List<Lesson>) {
        val sorted = list.sortedBy { it.start }
        val week = if (AlternateWeeks.enabled(c)) AlternateWeeks.selected(c) else ""
        val key = if (week.isNotEmpty()) "lessons_${week}_$day" else "lessons_$day"
        prefs(c).edit()
            .putString(key, sorted.joinToString("\n") {
                val s = it.subject.replace("|", " ").replace("\n", " ")
                if (it.room.isBlank()) s else "$s | ${it.room.replace("\n", " ")}"
            })
            .putString("bells_day_$day", sorted.joinToString("\n") { "${hhmm(it.start)}-${hhmm(it.end)}" }
                .ifEmpty { commonBells(c) })
            .apply()
    }

    fun saveCommonBells(c: Context, raw: String) {
        val e = prefs(c).edit().putString("bells", raw.trim())
        (0..5).forEach { e.remove("bells_day_$it") }
        e.apply()
    }

    private fun keys() = listOf("bells") + (0..5).flatMap { listOf("lessons_$it", "bells_day_$it", "lessons_A_$it", "lessons_B_$it") }

    fun export(c: Context): String {
        val o = JSONObject()
        keys().forEach { k -> prefs(c).getString(k, null)?.let { o.put(k, it) } }
        return o.toString(2)
    }

    fun import(c: Context, json: String) {
        val o = JSONObject(json)
        val found = keys().filter { o.has(it) }
        require(found.isNotEmpty())
        val e = prefs(c).edit()
        keys().forEach { e.remove(it) }
        found.forEach { e.putString(it, o.getString(it)) }
        e.apply()
    }
}
