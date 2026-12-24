package com.poco.schedulewidget

data class Imported(val number: Int, val subject: String, val room: String)

/** Разбирает текст вроде «1. Физика 201, 2. Алгебра каб 305». */
object TextImport {
    private const val ROOM = "(?:(?:каб(?:инет)?|ауд)\\.?\\s*№?\\s*[0-9]{1,4}[а-яa-z]?|№?\\s*[0-9]{2,4}[а-яa-z]?|спортзал|спорт\\. зал|актовый зал|зал)"
    private val number = Regex("^\\s*([0-9]{1,2})\\s*(?:[.)\\]:]|-(?![0-9])|(?:-?й)?\\s*урок[.:]?|\\s)\\s*")
    private val room = Regex("[\\s,(|/–—-]*($ROOM)\\s*\\)?\\s*$", RegexOption.IGNORE_CASE)
    private val roomOnly = Regex("^\\s*\\(?\\s*($ROOM)\\s*\\)?\\s*$", RegexOption.IGNORE_CASE)
    private val prefix = Regex("^(?:(?:каб(?:инет)?|ауд)\\.?\\s*)?№?\\s*", RegexOption.IGNORE_CASE)
    private val time = Regex("[0-9]{1,2}[:.][0-9]{2}(?:\\s*[-–—]\\s*[0-9]{1,2}[:.][0-9]{2})?")

    private fun cleanRoom(raw: String) = raw.trim().replace(prefix, "")

    fun parse(text: String): List<Imported> {
        val result = mutableListOf<Imported>()
        var next = 1
        text.replace(time, " ").split('\n', ';', ',').forEach { piece ->
            var s = piece.trim()
            if (s.isEmpty()) return@forEach
            val only = roomOnly.matchEntire(s)
            if (only != null) {
                if (result.isNotEmpty()) result[result.lastIndex] = result.last().copy(room = cleanRoom(only.groupValues[1]))
                return@forEach
            }
            var n: Int? = null
            number.find(s)?.let { n = it.groupValues[1].toInt(); s = s.substring(it.range.last + 1) }
            var r = ""
            room.find(s)?.let { r = cleanRoom(it.groupValues[1]); s = s.substring(0, it.range.first) }
            s = s.trim(' ', '.', '-', '–', '—', ':', '|')
            if (s.none { it.isLetter() } || s.endsWith(":")) return@forEach
            val index = n ?: next
            if (index !in 1..12) return@forEach
            val known = Subjects.find(s)
            val name = if (known.icon == R.drawable.ic_other) s.replaceFirstChar { it.uppercase() } else known.name
            result.removeAll { it.number == index }
            result.add(Imported(index, name, r))
            next = index + 1
        }
        return result.sortedBy { it.number }
    }

    /** Время берётся из сетки звонков по номеру урока. */
    fun toLessons(items: List<Imported>, bells: List<Bell>): List<Lesson> {
        val grid = bells.toMutableList()
        while (grid.size < (items.maxOfOrNull { it.number } ?: 0)) {
            val s = minOf(grid.last().end + 10, 23 * 60)
            grid.add(Bell(s, minOf(s + 45, 23 * 60 + 59)))
        }
        return items.map { Lesson(it.subject, it.room, grid[it.number - 1].start, grid[it.number - 1].end) }
    }
}
