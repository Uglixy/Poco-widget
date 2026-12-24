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
        assertEquals(0, sunday.day)
    }

    @Test fun empty() {
        assertEquals(Phase.EMPTY, Resolver.resolve(List(7) { emptyList<Lesson>() }, 0, 0).phase)
    }

    @Test fun parsing() {
        assertEquals(listOf(Bell(510, 555), Bell(565, 610)), Schedule.parseBells("9.25—10:10\n08:30-09:15\nмусор"))
        assertEquals(listOf("Физика" to "203", "Алгебра" to ""), Schedule.parseEntries("1. Физика | 203\n\nАлгебра"))
    }

    @Test fun cancelledFirstLessonMeansSleep() {
        val w = week.toMutableList().also { it[3] = listOf(a.copy(cancelled = true), b) }
        val s = Resolver.resolve(w, 3, 7 * 3600)
        assertEquals(true, s.sleepy)
        assertEquals(1, s.current)
    }

    @Test fun lastTwoMinutesAndChill() {
        assertEquals(true, at(3, 9, 13).hot)
        assertEquals(false, at(3, 9, 12).hot)
        assertEquals(true, at(6, 12, 0).chill)
    }

    @Test fun eveningCountsSleep() {
        val s = at(3, 21, 0)
        assertEquals((3 * 3600 + 565 * 60).toLong(), s.left)
        assertEquals(s.left!! - 2700, s.sleep)
    }

    @Test fun textImport() {
        assertEquals(
            listOf(Imported(1, "Физика", "201"), Imported(2, "Алгебра", "305")),
            TextImport.parse("1. Физика 201, 2. Алгебра каб 305")
        )
        assertEquals(
            listOf(Imported(1, "Английский язык", "12а"), Imported(3, "Физкультура", "спортзал")),
            TextImport.parse("1) англ. яз., каб. 12а\n3 физ-ра спортзал")
        )
    }
}
