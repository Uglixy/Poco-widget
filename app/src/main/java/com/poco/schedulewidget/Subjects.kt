package com.poco.schedulewidget

class Subject(
    val name: String,
    val icon: Int,
    val color: Int,
    val short: String = name,
    val aliases: List<String> = emptyList()
)

object Subjects {
    private fun c(v: Long) = v.toInt()

    val all = listOf(
        Subject("Физика", R.drawable.sub_fizika, c(0xFF6EC6FF)),
        Subject("Алгебра", R.drawable.sub_algebra, c(0xFF8C9EFF)),
        Subject("Геометрия", R.drawable.sub_geometriya, c(0xFF9FA8DA)),
        Subject("Русский язык", R.drawable.sub_russkiy, c(0xFFFF9E9E), "Русский", listOf("русский")),
        Subject("Литература", R.drawable.sub_literatura, c(0xFFD7A6FF), "Литер-ра"),
        Subject("Английский язык", R.drawable.sub_angliyskiy, c(0xFF7FD1E8), "Англ. яз.", listOf("английский", "англ. яз.")),
        Subject("Химия", R.drawable.sub_himiya, c(0xFF7FE0B8)),
        Subject("Биология", R.drawable.sub_biologiya, c(0xFF9BE37A)),
        Subject("География", R.drawable.sub_geografiya, c(0xFF6FD6C8), "Геогр."),
        Subject("История", R.drawable.sub_istoriya, c(0xFFE6C07B)),
        Subject("Обществознание", R.drawable.sub_obshchestvo, c(0xFFE3A0D4), "Общество", listOf("общество")),
        Subject("Информатика", R.drawable.sub_informatika, c(0xFFA0B4FF), "Информ."),
        Subject("Физкультура", R.drawable.sub_fizra, c(0xFFFFB866), "Физ-ра", listOf("физ-ра")),
        Subject("ОБЗР", R.drawable.sub_obzr, c(0xFF7EDC9A)),
        Subject("Технология", R.drawable.sub_tehnologiya, c(0xFFE7A96B), "Технол.", listOf("труд", "труд (технология)")),
        Subject("Музыка", R.drawable.sub_muzyka, c(0xFFB69AFF)),
        Subject("Разговоры о важном", R.drawable.sub_razgovory, c(0xFF73B7FF), "Разговоры", listOf("ров")),
        Subject("ВиС", R.drawable.sub_vis, c(0xFF9ABFEA), aliases = listOf("вис"))
    )

    fun find(name: String): Subject {
        val n = name.trim().lowercase().replace('ё', 'е')
        return all.firstOrNull {
            it.name.lowercase() == n || n in it.aliases
        } ?: Subject(name, R.drawable.ic_other, c(0xFFB0BEC5))
    }
}
