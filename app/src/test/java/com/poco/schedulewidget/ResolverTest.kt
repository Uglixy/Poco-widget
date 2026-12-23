package com.poco.schedulewidget

import org.junit.Assert.assertEquals
import org.junit.Test

class ResolverTest {
    private val a = Lesson("Физика", "", 510, 555)
    private val b = Lesson("Алгебра", "", 565, 610)
    private val week = listOf(listOf(a, b), emptyList(), emptyList(), listOf(a, b), listOf(b), emptyList(), emptyList())
    private fun at(day: Int, h: Int, m: Int) = Resolver.resolve(week, day, h * 3600 + m * 60)

    @Test fun boundaries() {
        assertEquals(Phase.LESSON, at(3, 8, 30).phase)
        assertEquals(Phase.BREAK, at(3, 9, 15).phase)
        assertEquals(Phase.LESSON, at(3, 9, 25).phase)
        assertEquals(Phase.DONE, at(3, 10, 10).phase)
    }

    @Test fun nightAndMorning() {
        assertEquals(Phase.NIGHT, at(3, 2, 20).phase)
        assertEquals((510 - 140) * 60L, at(3, 2, 20).left)
        assertEquals(Phase.BEFORE, at(3, 6, 0).phase)
    }

    @Test fun nextSchoolDay() {
        val done = at(3, 20, 0)
        assertEquals(4, done.day)
        assertEquals(true, done.tomorrow)
        val sunday = at(6, 12, 0)
        assertEquals(Phase.DAYOFF, sunday.phase)
        assertEquals(6, sunday.day)
    }

    @Test fun textImportParser() {
        assertEquals(
            listOf(
                TextScheduleParser.Entry(1, "Физика", "201"),
                TextScheduleParser.Entry(2, "Алгебра", "305"),
                TextScheduleParser.Entry(3, "Английский язык", "")
            ),
            TextScheduleParser.parse("1. Физика 201, 2. Алгебра каб 305, 3. Английский язык")
        )
        assertEquals(
            listOf(TextScheduleParser.Entry(1, "Физика", "201"), TextScheduleParser.Entry(2, "Алгебра", "305")),
            TextScheduleParser.parse("1. Физика 201\n2. Алгебра 305")
        )
    }

    @Test fun cancelledFirstLessonMovesWidgetToSecondLesson() {
        val cancelled = listOf(
            Lesson("✕ Физика", "", 510, 555),
            Lesson("Алгебра", "", 565, 610)
        )
        val beforeSecond = Resolver.resolve(listOf(cancelled) + List(6) { emptyList<Lesson>() }, 0, 9 * 3600)
        assertEquals(Phase.BEFORE, beforeSecond.phase)
        assertEquals(1, beforeSecond.current)
        assertEquals((565 - 540) * 60L, beforeSecond.left)
        val inSecond = Resolver.resolve(listOf(cancelled) + List(6) { emptyList<Lesson>() }, 0, 9 * 3600 + 25 * 60)
        assertEquals(Phase.LESSON, inSecond.phase)
        assertEquals(1, inSecond.current)
    }

    @Test fun empty() {
        assertEquals(Phase.EMPTY, Resolver.resolve(List(7) { emptyList<Lesson>() }, 0, 0).phase)
    }

    @Test fun parsing() {
        assertEquals(listOf(Bell(510, 555), Bell(565, 610)), Schedule.parseBells("9.25—10:10\n08:30-09:15\nмусор"))
        assertEquals(listOf("Физика" to "203", "Алгебра" to ""), Schedule.parseEntries("1. Физика | 203\n\nАлгебра"))
    }
}
