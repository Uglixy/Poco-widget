package com.poco.schedulewidget

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RadialGradient
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.text.TextPaint
import android.text.TextUtils
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

/** Куда поставить тикающий таймер (dp). */
data class TimerSpot(val x: Float, val top: Float, val size: Float, val color: Int)

/** Куда поставить пульсирующий индикатор урока (dp). */
data class PulseSpot(val x: Float, val top: Float, val hot: Boolean)

class Painted(val bitmap: Bitmap, val timer: TimerSpot?, val pulse: PulseSpot?)

/**
 * Рисует виджет целиком под точный размер. Один и тот же код для рабочего стола
 * и предпросмотра. Все координаты в dp, строки имеют фиксированную высоту и не сжимаются.
 */
class WidgetPainter(private val context: Context) {
    private val regular = context.resources.getFont(R.font.inter_regular)
    private val semi = context.resources.getFont(R.font.inter_semibold)
    private val bold = context.resources.getFont(R.font.inter_bold)
    private val display = context.resources.getFont(R.font.inter_display)

    private lateinit var cv: Canvas
    private lateinit var look: Look
    private lateinit var st: State
    private var accent = 0
    private var text = 0
    private var dim = 0
    private var spot: TimerSpot? = null
    private var timerText: String? = null
    private var pulse: PulseSpot? = null
    private var preview = false
    private val fill = Paint(Paint.ANTI_ALIAS_FLAG)

    /**
     * @param w, h        размер в dp
     * @param density     пикселей в dp
     * @param drawTimer   true — нарисовать цифры таймера (предпросмотр), false — их покажет Chronometer
     */
    fun paint(state: State, look: Look, w: Float, h: Float, density: Float, drawTimer: Boolean): Painted {
        st = state
        this.look = look
        spot = null
        pulse = null
        preview = drawTimer
        timerText = if (drawTimer) state.left?.let { format(it) } else null
        val scale = min(density, kotlin.math.sqrt(1_400_000f / (w * h)))
        val bmp = Bitmap.createBitmap(max(1, (w * scale).toInt()), max(1, (h * scale).toInt()), Bitmap.Config.ARGB_8888)
        cv = Canvas(bmp)
        cv.scale(bmp.width / w, bmp.height / h)

        val light = look.style == Look.LIGHT
        val raw = look.accentFor(state.main?.let { Subjects.find(it.subject) })
        accent = if (state.hot) HOT else if (light) darken(raw) else raw
        text = if (light) Color.rgb(0x17, 0x18, 0x21) else Color.WHITE
        dim = alpha(text, .58f)

        background(w, h, raw)
        when {
            state.phase == Phase.EMPTY -> empty(w, h)
            w >= 250 && h >= 250 -> large(w, h)
            w >= 250 -> medium(w, h)
            h >= 250 -> tall(w, h)
            else -> small(0f, 0f, w, h)
        }
        return Painted(bmp, spot, pulse)
    }

    // ---------- размеры ----------

    private fun small(x: Float, y: Float, w: Float, h: Float) {
        val pad = if (h < 150 || w < 150) 12f else 16f
        val vp = if (h < 150) 10f else 14f
        val l = x + pad
        val r = x + w - pad
        var bottom = y + h - vp
        val tight = h < 135
        header(l, r, y + vp)
        val rowTop = y + vp + 13 + if (tight) 6 else 9
        val icon = if (tight) 0f else 32f
        val subject = st.main?.subject.orEmpty()
        if (icon > 0) {
            iconBox(l, rowTop, icon, subject, accent)
            title(subject, l + icon + 10, rowTop + icon / 2, r - l - icon - 10, 19f)
        } else title(subject, l, rowTop + 11, r - l, 19f)

        if (h >= 120) { segments(l, r, bottom - 5); bottom -= 5 + if (tight) 5 else 9 }
        if (h >= 150) {
            line(st.sleep?.let { "сон ${span(it)}" } ?: caption(), l, bottom - 6.5f, r - l, 11f, regular, dim)
            bottom -= 13 + 2
        }
        timer(l, bottom - if (tight) 28 else 34, if (tight) 26f else 32f)
    }

    private fun hero(l: Float, top: Float, r: Float, bottom: Float) {
        val h = bottom - top
        header(l, r, top)
        val icon = if (h < 120) 32f else 40f
        val rowTop = top + 13 + if (h < 120) 5 else 9
        val subject = st.main?.subject.orEmpty()
        iconBox(l, rowTop, icon, subject, accent)
        title(subject, l + icon + 10, rowTop + icon / 2, r - l - icon - 10, if (h < 120) 22f else 27f)

        var b = bottom
        if (h >= 112) { segments(l, r, b - 5); b -= 5 + if (h < 130) 4 else 9 }
        val size = if (h < 120) 26f else 32f
        val timerTop = b - size - 2
        val used = timer(l, timerTop, size)
        val after = st.sleep?.let { "сон ${span(it)}" } ?: caption()
        line(after, l + used + 7, timerTop + size - 7, r - l - used - 7, 11f, regular, dim)

        val metaY = rowTop + icon + 6 + 7
        val info = st.hint ?: meta()
        if (metaY + 8 <= timerTop) line(info, l, metaY, r - l, 11f, if (st.hint != null) semi else regular,
            if (st.hint != null) accent else dim)
    }

    private fun medium(w: Float, h: Float) {
        val pv = if (h < 140) 10f else 14f
        val inner = w - 32
        val next = st.lessons.drop(st.current + 1)
        val showPanel = look.next
        val leftW = if (showPanel) (inner - 12) * .58f else inner
        hero(16f, pv, 16 + leftW, h - pv)
        if (!showPanel) return

        val px = 16 + leftW + 12
        val pr = w - 16
        if (look.apple) card(px - 1, pv + 2, px - .25f, h - pv - 2, 0f, alpha(text, .16f))
        else card(px, pv, pr, h - pv, 18f, alpha(text, if (look.style == Look.LIGHT) .055f else .07f))
        line(if (st.otherDay) dayLabel() else "ДАЛЬШЕ", px + 10, pv + 16, pr - px - 20, 10f, bold, dim, .1f)

        val top = pv + 27
        val space = h - pv - 7 - top
        val fit = min(3, (space / 33f).toInt())
        if (next.isEmpty()) {
            line("Это последний урок", px + 10, top + 14, pr - px - 20, 12f, semi, text)
            return
        }
        val shown = next.take(max(1, fit))
        val slot = space / max(1, fit)
        shown.forEachIndexed { i, lesson ->
            val y = top + slot * i + (slot - 31) / 2
            val s = Subjects.find(lesson.subject)
            val a = if (lesson.cancelled) .42f else 1f
            card(px + 10, y + 1, px + 13, y + 30, 1.5f, alpha(s.color, a))
            line(s.short, px + 21, y + 8, pr - px - 29, 13f, semi, alpha(text, a), strike = lesson.cancelled)
            val info = if (lesson.cancelled) "отменён" else listOfNotNull(hhmm(lesson.start).takeIf { look.time },
                lesson.room.takeIf { look.room && it.isNotBlank() }).joinToString(" · ")
            line(info, px + 21, y + 23, pr - px - 29, 11f, regular, alpha(dim, .58f * a))
        }
    }

    private fun large(w: Float, h: Float) {
        hero(16f, 14f, w - 16, 14f + 134)
        rows(16f, w - 16, 14f + 134 + 10, h - 12, full = true)
    }

    private fun tall(w: Float, h: Float) {
        val top = 164f
        small(0f, 0f, w, top)
        rows(10f, w - 10, top + 2, h - 10, full = false)
    }

    /** Строки по 33dp. Не помещаются все — окно с текущего урока и «ещё N». */
    private fun rows(l: Float, r: Float, top: Float, bottom: Float, full: Boolean) {
        val n = st.lessons.size
        val fit = ((bottom - top) / 33f).toInt()
        if (fit < 1 || n == 0) return
        val count = if (n <= fit) n else max(1, fit - 1)
        val from = min(st.current, n - count).coerceAtLeast(0)
        var y = top
        for (i in from until from + count) {
            val lesson = st.lessons[i]
            val s = Subjects.find(lesson.subject)
            val a = if (lesson.cancelled || (i < st.current && !st.otherDay)) .42f else 1f
            val cy = y + 16.5f
            if (i == st.current) card(l, y, r, y + 33, 12f, alpha(accent, .22f))
            var x = l + 8
            if (full) {
                line("${i + 1}", x, cy, 14f, 11f, regular, alpha(dim, .58f * a))
                x += 18
                drawIcon(s.icon, x - 2, cy - 10.5f, 21f, a)
                x += 26
            }
            var right = r - 9
            val room = lesson.room.takeIf { full && look.room && it.isNotBlank() }
            if (full && look.room) {
                if (room != null) lineRight(room, right, cy, 36f, 11f, regular, alpha(dim, .58f * a))
                right -= 42
            }
            if (look.time) {
                lineRight(hhmm(lesson.start), right, cy, 40f, 11f, regular, alpha(dim, .58f * a))
                right -= 44
            }
            line(if (full) s.name else s.short, x, cy, right - x, 13f, semi, alpha(text, a), strike = lesson.cancelled)
            y += 33
        }
        if (count < n) {
            val rest = n - from - count
            val label = if (rest > 0) "ещё $rest" else "раньше: $from"
            line(label, l + 8, y + 12, r - l - 16, 11f, semi, dim)
        }
    }

    private fun empty(w: Float, h: Float) {
        line("НЕТ РАСПИСАНИЯ", 16f, h / 2 - 12, w - 32, 11f, bold, accent, .08f)
        line("Нажми, чтобы заполнить", 16f, h / 2 + 10, w - 32, 14f, semi, text)
    }

    // ---------- тексты ----------

    private fun dayLabel() = if (st.tomorrow) "ЗАВТРА" else Schedule.DAY_FULL[st.day].uppercase()

    private fun status() = if (st.chill) {
        if (st.today == 6) "ВОСКРЕСЕНЬЕ · ЧИЛЛ" else "СУББОТА · ЧИЛЛ"
    } else if (st.sleepy) "МОЖНО ПОСПАТЬ" else when (st.phase) {
        Phase.LESSON -> "СЕЙЧАС УРОК"
        Phase.BREAK -> "ПЕРЕМЕНА"
        Phase.BEFORE -> "СКОРО УРОКИ"
        Phase.NIGHT -> "НОЧЬ"
        Phase.DONE -> dayLabel()
        Phase.DAYOFF -> "ВЫХОДНОЙ"
        Phase.EMPTY -> ""
    }

    private fun caption() = when (st.phase) {
        Phase.LESSON -> "до конца"
        Phase.BREAK -> "до начала"
        Phase.BEFORE, Phase.NIGHT -> "до урока"
        Phase.DONE, Phase.DAYOFF -> when {
            st.left != null -> "до урока"
            st.tomorrow -> "начало завтра"
            else -> "начало · " + Schedule.DAY_SHORT[st.day]
        }
        Phase.EMPTY -> ""
    }

    private fun meta(): String {
        val l = st.main ?: return ""
        return listOfNotNull(
            "${st.current + 1} урок",
            "${hhmm(l.start)}–${hhmm(l.end)}".takeIf { look.time },
            "каб. ${l.room}".takeIf { look.room && l.room.isNotBlank() }
        ).joinToString(" · ")
    }

    // ---------- примитивы ----------

    private fun header(l: Float, r: Float, top: Float) {
        val cy = top + 6.5f
        when {
            st.phase == Phase.LESSON -> {
                // На рабочем столе индикатор пульсирует сам, в предпросмотре — по секундам.
                val color = if (st.hot) HOT else Color.rgb(0x4A, 0xDE, 0x9A)
                if (preview) {
                    fill.shader = null
                    fill.color = alpha(color, .3f)
                    cv.drawCircle(l + 7, cy, if ((st.left ?: 0) % 2 == 0L) 7f else 5f, fill)
                    fill.color = color
                    cv.drawCircle(l + 7, cy, 3.5f, fill)
                } else pulse = PulseSpot(l, cy - 7, st.hot)
            }
            else -> {
                val icon = when {
                    st.chill -> R.drawable.ic_st_palm
                    st.phase == Phase.BREAK -> R.drawable.ic_st_bolt
                    st.phase == Phase.BEFORE -> R.drawable.ic_st_sun
                    else -> R.drawable.ic_st_moon
                }
                drawIcon(icon, l, cy - 8, 16f, 1f)
            }
        }
        val wide = r - l > 150
        val holiday = st.holidays?.let { if (wide) " · до каникул: $it дн." else " · $it дн." }.orEmpty()
        val day = Schedule.DAY_SHORT[st.day] + holiday
        val p = textPaint(bold, 11f, dim, 0f)
        val dayWidth = min(p.measureText(day), (r - l) * .55f)
        draw(day, r - dayWidth, cy, dayWidth + 1, p)
        line(status(), l + 19, cy, r - l - 25 - dayWidth, 11f, bold, accent, .04f)
    }

    /** Предмет: уменьшаем шрифт, затем берём короткое название, затем многоточие. */
    private fun title(name: String, x: Float, cy: Float, width: Float, size: Float) {
        var label = name
        var s = size
        val p = textPaint(display, size, text, -.02f)
        fun fits() = p.measureText(label) <= width
        while (!fits() && s > size * .8f) { s -= 1; p.textSize = s }
        if (!fits()) {
            label = Subjects.find(name).short
            s = size
            p.textSize = s
            while (!fits() && s > size * .65f) { s -= 1; p.textSize = s }
        }
        draw(label, x, cy, width, p)
    }

    private fun timer(x: Float, top: Float, size: Float): Float {
        val color = if (st.hot) HOT else text
        val p = textPaint(Typeface.DEFAULT_BOLD, size, color, 0f)
        val left = st.left
        if (left == null) {
            val value = st.main?.let { hhmm(it.start) }.orEmpty()
            cv.drawText(value, x, top + size * .928f, p)
            return p.measureText(value)
        }
        val sample = if (left >= 36000) "00:00:00" else if (left >= 3600) "0:00:00" else "00:00"
        val t = timerText
        if (t != null) cv.drawText(t, x, top + size * .928f, p) else spot = TimerSpot(x, top, size, color)
        return p.measureText(sample)
    }

    private fun segments(l: Float, r: Float, y: Float) {
        val n = st.lessons.size
        if (n == 0) return
        val gap = 3f
        val unit = (r - l - gap * (n - 1)) / (n + 1)
        var x = l
        for (i in 0 until n) {
            val w = if (i == st.current) unit * 2 else unit
            if (st.chill) {
                fill.shader = LinearGradient(l, y, r, y, Color.rgb(0xFF, 0xD1, 0x66), Color.rgb(0xF2, 0x9E, 0x38), Shader.TileMode.CLAMP)
                fill.color = Color.BLACK
                cv.drawRoundRect(RectF(x, y, x + w, y + 5), 2.5f, 2.5f, fill)
                fill.shader = null
                x += w + gap
                continue
            }
            val color = when {
                st.lessons[i].cancelled -> alpha(text, .06f)
                i == st.current && !st.otherDay -> accent
                i < st.current && !st.otherDay -> alpha(accent, .45f)
                else -> alpha(text, if (look.style == Look.LIGHT) .12f else .14f)
            }
            card(x, y, x + w, y + 5, 2.5f, color)
            x += w + gap
        }
    }

    private fun iconBox(x: Float, y: Float, size: Float, subject: String, color: Int) {
        card(x, y, x + size, y + size, size * .32f, alpha(color, .22f))
        val g = size * .8f
        drawIcon(Subjects.find(subject).icon, x + (size - g) / 2, y + (size - g) / 2, g, 1f)
    }

    /** Цветные объёмные значки; заменяются на PNG с тем же именем в res/drawable. */
    private fun drawIcon(res: Int, x: Float, y: Float, size: Float, opacity: Float) {
        val d = context.getDrawable(res)!!.mutate()
        d.alpha = (opacity * 255).toInt()
        cv.save()
        cv.translate(x, y)
        cv.scale(size / 96f, size / 96f)
        d.setBounds(0, 0, 96, 96)
        d.draw(cv)
        cv.restore()
    }

    private fun card(l: Float, t: Float, r: Float, b: Float, radius: Float, color: Int) {
        fill.shader = null
        fill.color = color
        cv.drawRoundRect(RectF(l, t, r, b), radius, radius, fill)
    }

    private fun textPaint(face: Typeface, size: Float, color: Int, spacing: Float) =
        TextPaint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG or Paint.LINEAR_TEXT_FLAG).apply {
            typeface = face
            textSize = size
            this.color = color
            letterSpacing = spacing
            fontFeatureSettings = "tnum"
        }

    private fun span(seconds: Long): String {
        val m = seconds / 60
        return if (m >= 60) "${m / 60} ч ${m % 60} м" else "$m м"
    }

    private fun draw(value: String, x: Float, cy: Float, width: Float, p: TextPaint) {
        if (width <= 4 || value.isEmpty()) return
        val s = TextUtils.ellipsize(value, p, width, TextUtils.TruncateAt.END).toString()
        cv.drawText(s, x, cy - (p.ascent() + p.descent()) / 2, p)
    }

    private fun line(v: String, x: Float, cy: Float, width: Float, size: Float, face: Typeface, color: Int,
                     spacing: Float = 0f, strike: Boolean = false) =
        draw(v, x, cy, width, textPaint(face, size, color, spacing).apply { isStrikeThruText = strike })

    private fun lineRight(v: String, right: Float, cy: Float, width: Float, size: Float, face: Typeface, color: Int) {
        val p = textPaint(face, size, color, 0f)
        draw(v, right - min(width, p.measureText(v)), cy, width, p)
    }

    private fun background(w: Float, h: Float, raw: Int) {
        val corner = if (look.apple) 24f else 28f
        val clip = Path().apply { addRoundRect(RectF(0f, 0f, w, h), corner, corner, Path.Direction.CW) }
        val base = when (look.style) {
            Look.LIGHT -> if (look.apple) Color.WHITE else Color.rgb(0xF6, 0xF6, 0xF9)
            Look.GRADIENT -> Color.rgb(0x14, 0x16, 0x20)
            else -> if (look.apple) Color.rgb(0x1C, 0x1C, 0x1E) else Color.rgb(0x13, 0x15, 0x1C)
        }
        fill.shader = null
        fill.color = base
        cv.drawPath(clip, fill)
        fill.color = Color.BLACK
        fill.shader = if (look.style == Look.GRADIENT) {
            val a = Math.toRadians(145.0)
            val dx = sin(a).toFloat()
            val dy = -cos(a).toFloat()
            val len = (kotlin.math.abs(w * dx) + kotlin.math.abs(h * dy)) / 2
            LinearGradient(w / 2 - dx * len, h / 2 - dy * len, w / 2 + dx * len, h / 2 + dy * len,
                intArrayOf(alpha(raw, .62f), alpha(raw, .20f), alpha(raw, 0f)), floatArrayOf(0f, .55f, 1f), Shader.TileMode.CLAMP)
        } else {
            val strength = if (look.apple) { if (look.style == Look.LIGHT) .05f else .08f }
                else { if (look.style == Look.LIGHT) .24f else .30f }
            RadialGradient(w, 0f, max(w, h) * 1.05f,
                intArrayOf(alpha(raw, strength), alpha(raw, 0f)), floatArrayOf(0f, .62f), Shader.TileMode.CLAMP)
        }
        cv.drawPath(clip, fill)
        fill.shader = null
    }

    private fun darken(c: Int): Int {
        val hsv = FloatArray(3)
        Color.colorToHSV(c, hsv)
        hsv[1] = max(hsv[1], .55f)
        hsv[2] = min(hsv[2], .72f)
        return Color.HSVToColor(hsv)
    }

    companion object {
        val HOT = Color.rgb(0xFF, 0x6B, 0x4A)

        fun format(s: Long): String =
            if (s >= 3600) "%d:%02d:%02d".format(s / 3600, s / 60 % 60, s % 60) else "%02d:%02d".format(s / 60, s % 60)
    }
}
