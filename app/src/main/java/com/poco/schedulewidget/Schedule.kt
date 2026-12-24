package com.poco.schedulewidget

import android.content.Context
import org.json.JSONObject
import java.time.DayOfWeek
import java.time.LocalDate
import java.time.temporal.TemporalAdjusters

data class Bell(val start: Int, val end: Int)
data class Lesson(val subject: String, val room: String, val start: Int, val end: Int, val cancelled: Boolean = false)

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

    /** Неделя Б хранится отдельно; пока её не меняли — повторяет неделю А. */
    private fun key(c: Context, base: String, day: Int, week: Int): String {
        val b = "${base}_b_$day"
        return if (week == 1 && prefs(c).contains(b)) b else "${base}_$day"
    }

    private fun writeKey(base: String, day: Int, week: Int) = if (week == 1) "${base}_b_$day" else "${base}_$day"

    fun alternating(c: Context) = prefs(c).getBoolean("v2_ab", false)

    private fun monday(d: LocalDate) = d.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY))

    /** 0 — неделя А, 1 — неделя Б. Меняется по понедельникам. */
    fun weekOf(c: Context, date: LocalDate): Int {
        if (!alternating(c)) return 0
        val anchor = prefs(c).getLong("v2_ab_anchor", monday(date).toEpochDay())
        return Math.floorMod((monday(date).toEpochDay() - anchor) / 7, 2L).toInt()
    }

    fun setAlternating(c: Context, on: Boolean, today: LocalDate = LocalDate.now()) {
        prefs(c).edit().putBoolean("v2_ab", on).putLong("v2_ab_anchor", monday(today).toEpochDay()).apply()
    }

    /** Дней до каникул, только если осталось не больше недели. */
    fun daysToHolidays(c: Context, today: LocalDate): Int? {
        val date = prefs(c).getLong("v2_holiday", -1)
        if (date < 0) return null
        return (date - today.toEpochDay()).takeIf { it in 0..7 }?.toInt()
    }

    // ---------- разовые изменения на дату ----------

    private fun overrides(c: Context, date: LocalDate): JSONObject =
        runCatching { JSONObject(prefs(c).getString("ovr_$date", "{}")!!) }.getOrDefault(JSONObject())

    private fun writeOverrides(c: Context, date: LocalDate, o: JSONObject) {
        val e = prefs(c).edit()
        // Прошедшие даты больше не нужны.
        prefs(c).all.keys.filter { it.startsWith("ovr_") && it < "ovr_${LocalDate.now()}" }.forEach { e.remove(it) }
        if (o.length() == 0) e.remove("ovr_$date") else e.putString("ovr_$date", o.toString())
        e.apply()
    }

    private fun entry(o: JSONObject, start: Int) = o.optJSONObject("$start") ?: JSONObject()

    fun setCancelled(c: Context, date: LocalDate, start: Int, cancelled: Boolean) {
        val o = overrides(c, date)
        o.put("$start", entry(o, start).put("c", cancelled))
        writeOverrides(c, date, o)
    }

    fun setReplacement(c: Context, date: LocalDate, start: Int, subject: String, room: String) {
        val o = overrides(c, date)
        o.put("$start", JSONObject().put("s", subject).put("r", room))
        writeOverrides(c, date, o)
    }

    fun restore(c: Context, date: LocalDate, start: Int) {
        val o = overrides(c, date)
        o.remove("$start")
        writeOverrides(c, date, o)
    }

    fun changed(c: Context, date: LocalDate, start: Int) = overrides(c, date).has("$start")

    /** Уроки конкретной даты с учётом недели А/Б и разовых изменений. */
    fun lessonsOn(c: Context, date: LocalDate): List<Lesson> {
        val o = overrides(c, date)
        return lessons(c, date.dayOfWeek.value - 1, weekOf(c, date)).map {
            val x = o.optJSONObject("${it.start}") ?: return@map it
            it.copy(subject = x.optString("s", it.subject), room = x.optString("r", it.room), cancelled = x.optBoolean("c"))
        }
    }

    private fun bells(c: Context, day: Int, week: Int): MutableList<Bell> {
        val raw = prefs(c).getString(key(c, "bells_day", day, week), null) ?: commonBells(c)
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
    fun lessons(c: Context, day: Int, week: Int = 0): List<Lesson> {
        if (day !in 0..5) return emptyList()
        val entries = parseEntries(prefs(c).getString(key(c, "lessons", day, week), null) ?: DEFAULT_LESSONS[day])
        val b = bells(c, day, week)
        extend(b, entries.size)
        return entries.mapIndexed { i, (s, r) -> Lesson(s, r, b[i].start, b[i].end) }
    }

    /** Семь дней начиная с сегодняшнего, разложенные по дням недели (0 = понедельник). */
    fun week(c: Context, today: LocalDate): List<List<Lesson>> {
        val t = today.dayOfWeek.value - 1
        return (0..6).map { lessonsOn(c, today.plusDays(((it - t + 7) % 7).toLong())) }
    }

    fun save(c: Context, day: Int, list: List<Lesson>, week: Int = 0) {
        val sorted = list.sortedBy { it.start }
        prefs(c).edit()
            .putString(writeKey("lessons", day, week), sorted.joinToString("\n") {
                val s = it.subject.replace("|", " ").replace("\n", " ")
                if (it.room.isBlank()) s else "$s | ${it.room.replace("\n", " ")}"
            })
            .putString(writeKey("bells_day", day, week), sorted.joinToString("\n") { "${hhmm(it.start)}-${hhmm(it.end)}" }
                .ifEmpty { commonBells(c) })
            .apply()
    }

    fun saveCommonBells(c: Context, raw: String) {
        val e = prefs(c).edit().putString("bells", raw.trim())
        (0..5).forEach { e.remove("bells_day_$it"); e.remove("bells_day_b_$it") }
        e.apply()
    }

    private fun keys() = listOf("bells") + (0..5).flatMap { listOf("lessons_$it", "bells_day_$it", "lessons_b_$it", "bells_day_b_$it") }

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
