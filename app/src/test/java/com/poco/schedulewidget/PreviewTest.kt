package com.poco.schedulewidget

import android.graphics.Bitmap
import android.graphics.Canvas
import android.view.View
import org.junit.Assert.assertNotNull
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File
import java.time.LocalDateTime
import java.util.concurrent.TimeUnit

/** Рисует виджет и экраны приложения в PNG, чтобы сравнить с макетом. */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], qualifiers = "w393dp-h852dp-xxhdpi")
class PreviewTest {
    private val out = File("build/previews").apply { mkdirs() }
    private fun save(name: String, b: Bitmap) = File(out, "$name.png").outputStream().use { b.compress(Bitmap.CompressFormat.PNG, 100, it) }
    private fun time(s: String) = LocalDateTime.parse(s)

    @Test fun widgets() {
        val c = RuntimeEnvironment.getApplication()
        val painter = WidgetPainter(c)
        val lesson = ScheduleWidgetProvider.state(c, time("2026-12-24T09:40:14"))
        val sizes = listOf(170f to 176f, 364f to 176f, 364f to 376f, 170f to 290f, 150f to 120f, 320f to 130f, 260f to 260f, 110f to 110f)
        sizes.forEach { (w, h) -> save("w_${w.toInt()}x${h.toInt()}", painter.paint(lesson, Look(), w, h, 3f, true).bitmap) }
        val states = mapOf("night" to "2026-12-24T02:21:00", "break" to "2026-12-24T09:18:00",
            "done" to "2026-12-24T19:00:00", "sunday" to "2026-12-27T12:00:00", "last" to "2026-12-24T13:30:00")
        states.forEach { (name, t) -> save("s_$name", painter.paint(ScheduleWidgetProvider.state(c, time(t)), Look(), 364f, 176f, 3f, true).bitmap) }
        save("style_gradient", painter.paint(lesson, Look(style = Look.GRADIENT, accent = 0xFFFF8A3D.toInt()), 364f, 176f, 3f, true).bitmap)
        save("s_hot", painter.paint(ScheduleWidgetProvider.state(c, time("2026-12-24T09:09:00")), Look(), 364f, 176f, 3f, true).bitmap)
        save("s_evening", painter.paint(ScheduleWidgetProvider.state(c, time("2026-12-24T22:00:00")), Look(), 364f, 176f, 3f, true).bitmap)
        save("style_light", painter.paint(lesson, Look(style = Look.LIGHT), 364f, 376f, 3f, true).bitmap)
        sizes.forEach { (w, h) -> assertNotNull(ScheduleWidgetProvider.build(c, lesson, Look(), w, h).apply(c, null)) }
    }

    @Test fun screens() {
        val activity = Robolectric.buildActivity(MainActivity::class.java).setup().get()
        val root = (activity.findViewById<android.view.ViewGroup>(android.R.id.content)).getChildAt(0)
        fun settle() = shadowOf(android.os.Looper.getMainLooper()).idleFor(600, TimeUnit.MILLISECONDS)
        fun shot(name: String) {
            settle()
            root.measure(View.MeasureSpec.makeMeasureSpec(1179, View.MeasureSpec.EXACTLY), View.MeasureSpec.makeMeasureSpec(2556, View.MeasureSpec.EXACTLY))
            root.layout(0, 0, 1179, 2556)
            settle()
            val b = Bitmap.createBitmap(1179, 2556, Bitmap.Config.ARGB_8888)
            root.draw(Canvas(b))
            save(name, b)
        }
        shot("app_1_schedule")
        activity.openPage(1)
        shot("app_2_widget")
        activity.openPage(2)
        shot("app_3_settings")
    }
}
