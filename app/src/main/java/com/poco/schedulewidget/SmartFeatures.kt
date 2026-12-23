package com.poco.schedulewidget

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.time.LocalDate
import java.time.temporal.WeekFields
import java.util.Locale

/** Date-scoped lesson exceptions. The normal weekly timetable is never overwritten. */
object DayOverrides {
    private fun key(date: LocalDate) = "date_overrides_${date}"
    data class Change(val cancelled: Boolean, val subject: String, val room: String)

    fun get(c: Context, date: LocalDate, index: Int): Change? = runCatching {
        val raw = Schedule.prefs(c).getString(key(date), null) ?: return null
        val o = JSONObject(raw)
        val item = o.optJSONObject(index.toString()) ?: return null
        Change(item.optBoolean("cancelled"), item.optString("subject"), item.optString("room"))
    }.getOrNull()

    fun apply(c: Context, date: LocalDate, lessons: List<Lesson>): List<Lesson> =
        lessons.mapIndexed { i, lesson ->
            val change = get(c, date, i) ?: return@mapIndexed lesson
            if (change.cancelled) lesson.copy(subject = "✕ " + lesson.subject)
            else lesson.copy(subject = change.subject.ifBlank { lesson.subject }, room = change.room)
        }

    fun set(c: Context, date: LocalDate, index: Int, change: Change?) {
        val prefs = Schedule.prefs(c)
        val o = runCatching { JSONObject(prefs.getString(key(date), "{}") ?: "{}") }.getOrDefault(JSONObject())
        if (change == null) o.remove(index.toString()) else o.put(index.toString(), JSONObject()
            .put("cancelled", change.cancelled).put("subject", change.subject).put("room", change.room))
        if (o.length() == 0) prefs.edit().remove(key(date)).apply()
        else prefs.edit().putString(key(date), o.toString()).apply()
    }
}

/** Parses free-form numbered lesson lists. Cabinet is optional. */
object TextScheduleParser {
    data class Entry(val number: Int, val subject: String, val room: String)
    private val item = Regex("""(?:^|[,;\n])\s*(\d{1,2})\s*[.)]\s*(.+?)(?:\s+(?:каб(?:инет)?\.?\s*)?(\d{1,4}[A-Za-zА-Яа-я]?))?\s*(?=$|[,;\n])""", RegexOption.IGNORE_CASE)

    fun parse(raw: String): List<Entry> {
        val result = mutableListOf<Entry>()
        item.findAll(raw).forEach { m ->
            val number = m.groupValues[1].toIntOrNull() ?: return@forEach
            var subject = m.groupValues[2].trim().trimEnd(',', '.', ':')
            val room = m.groupValues[3].trim()
            subject = subject.replace(Regex("""\s+каб(?:инет)?\.?$""", RegexOption.IGNORE_CASE), "").trim()
            if (number in 1..16 && subject.isNotBlank()) result.add(Entry(number, subject, room))
        }
        return result.distinctBy { it.number }.sortedBy { it.number }
    }
}

/** ISO week parity, anchored to a Monday and stable across year boundaries. */
object AlternateWeeks {
    fun enabled(c: Context) = Schedule.prefs(c).getBoolean("alternate_weeks", false)
    fun setEnabled(c: Context, value: Boolean) { Schedule.prefs(c).edit().putBoolean("alternate_weeks", value).apply() }
    fun current(): String {
        val monday = LocalDate.now().with(java.time.DayOfWeek.MONDAY)
        val anchor = LocalDate.of(2026, 1, 5)
        val weeks = java.time.temporal.ChronoUnit.WEEKS.between(anchor, monday)
        return if (Math.floorMod(weeks, 2L) == 0L) "A" else "B"
    }
    fun selected(c: Context): String = forDate(c, LocalDate.now())

    fun forDate(c: Context, date: LocalDate): String {
        if (!enabled(c)) return ""
        val monday = date.with(java.time.DayOfWeek.MONDAY)
        val thisMonday = LocalDate.now().with(java.time.DayOfWeek.MONDAY)
        val p = Schedule.prefs(c)
        if (monday == thisMonday && p.getString("alternate_monday", null) == monday.toString()) {
            return p.getString("alternate_selected", current()) ?: current()
        }
        val anchor = LocalDate.of(2026, 1, 5)
        val weeks = java.time.temporal.ChronoUnit.WEEKS.between(anchor, monday)
        return if (Math.floorMod(weeks, 2L) == 0L) "A" else "B"
    }
    fun select(c: Context, value: String) {
        val monday = LocalDate.now().with(java.time.DayOfWeek.MONDAY).toString()
        Schedule.prefs(c).edit().putString("alternate_selected", value).putString("alternate_monday", monday).apply()
    }
}

object VacationDate {
    fun set(c: Context, date: LocalDate?) {
        val e = Schedule.prefs(c).edit()
        if (date == null) e.remove("vacation_date") else e.putString("vacation_date", date.toString())
        e.apply()
    }
    fun get(c: Context): LocalDate? = runCatching {
        Schedule.prefs(c).getString("vacation_date", null)?.let(LocalDate::parse)
    }.getOrNull()
    fun days(c: Context, now: LocalDate = LocalDate.now()): Long? =
        get(c)?.let { java.time.temporal.ChronoUnit.DAYS.between(now, it) }?.takeIf { it in 0..7 }
}
