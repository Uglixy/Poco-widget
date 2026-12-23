package com.poco.schedulewidget

import android.content.Context
import android.graphics.Canvas
import android.graphics.RectF
import android.view.View
import java.time.LocalDateTime
import kotlin.math.min
import kotlin.math.roundToInt

/** Предпросмотр: та же отрисовка, что у настоящего виджета. */
class PreviewView(context: Context) : View(context) {
    var mode = 1
        set(value) { field = value; requestLayout(); invalidate() }
    var look = Look.load(context)
        set(value) { field = value; invalidate() }
    var now: () -> LocalDateTime = { LocalDateTime.now() }
    private val painter = WidgetPainter(context)

    private fun sizeDp(available: Float): Pair<Float, Float> = when (mode) {
        0 -> 170f to 176f
        1 -> min(available, 364f) to 176f
        else -> min(available, 364f) to 376f
    }

    override fun onMeasure(w: Int, h: Int) {
        val width = MeasureSpec.getSize(w)
        setMeasuredDimension(width, (sizeDp(width / context.dens).second * context.dens).roundToInt())
    }

    override fun onDraw(c: Canvas) {
        val d = context.dens
        val (w, h) = sizeDp(width / d)
        val state = ScheduleWidgetProvider.state(context, now())
        val bitmap = painter.paint(state, look, w, h, d, drawTimer = true).bitmap
        val left = (width - w * d) / 2
        c.drawBitmap(bitmap, null, RectF(left, 0f, left + w * d, h * d), null)
    }
}
