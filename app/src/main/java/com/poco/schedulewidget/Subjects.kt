package com.poco.schedulewidget

class Subject(val name: String, val icon: Int, val color: Int, val short: String = name, val aliases: List<String> = emptyList())

object Subjects {
    private fun c(v: Long) = v.toInt()
    val all = listOf(
        Subject("Физика", R.drawable.ic_physics, c(0xFF6EC6FF)),
        Subject("Алгебра", R.drawable.ic_algebra, c(0xFF8C9EFF)),
        Subject("Геометрия", R.drawable.ic_geometry, c(0xFF9FA8DA)),
        Subject("Русский язык", R.drawable.ic_russian, c(0xFFFF9E9E), "Русский", listOf("русский")),
        Subject("Литература", R.drawable.ic_literature, c(0xFFD7A6FF), "Литер-ра"),
        Subject("Английский язык", R.drawable.ic_english, c(0xFF7FD1E8), "Англ. яз.", listOf("английский", "англ. яз.")),
        Subject("Химия", R.drawable.ic_chemistry, c(0xFF7FE0B8)),
        Subject("Биология", R.drawable.ic_biology, c(0xFF9BE37A)),
        Subject("География", R.drawable.ic_geography, c(0xFF6FD6C8), "Геогр."),
        Subject("История", R.drawable.ic_history, c(0xFFE6C07B)),
        Subject("Обществознание", R.drawable.ic_people, c(0xFFE3A0D4), "Общество", listOf("общество")),
        Subject("Информатика", R.drawable.ic_informatics, c(0xFFA0B4FF), "Информ."),
        Subject("Физкультура", R.drawable.ic_pe, c(0xFFFFB866), "Физ-ра", listOf("физ-ра")),
        Subject("ОБЗР", R.drawable.ic_obzr, c(0xFF7EDC9A)),
        Subject("Технология", R.drawable.ic_tools, c(0xFFE7A96B), "Технол.", listOf("труд")),
        Subject("Музыка", R.drawable.ic_music, c(0xFFB69AFF)),
        Subject("Разговоры о важном", R.drawable.ic_chat, c(0xFF73B7FF), "Разговоры", listOf("ров"))
    )

    fun find(name: String): Subject {
        val n = name.trim().lowercase().replace('ё', 'е').trimEnd('.')
        return all.firstOrNull { s -> s.name.lowercase() == n || s.aliases.any { it.trimEnd('.') == n } }
            ?: Subject(name, R.drawable.ic_other, c(0xFFB0BEC5))
    }
}
