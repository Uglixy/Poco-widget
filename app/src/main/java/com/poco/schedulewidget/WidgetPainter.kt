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

class Painted(val bitmap: Bitmap, val timer: TimerSpot?)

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
        timerText = if (drawTimer) {
            if (state.manualVacation) "Каникулы!" else state.left?.let { format(it) }
        } else null
        val scale = min(density, kotlin.math.sqrt(1_400_000f / (w * h)))
        val bmp = Bitmap.createBitmap(max(1, (w * scale).toInt()), max(1, (h * scale).toInt()), Bitmap.Config.ARGB_8888)
        cv = Canvas(bmp)
        cv.scale(bmp.width / w, bmp.height / h)

        val light = look.style == Look.LIGHT
        val raw = look.accentFor(state.main?.let { Subjects.find(it.subject.removePrefix("✕ ").trim()) })
        val urgent = (state.phase == Phase.LESSON || state.phase == Phase.BREAK) && (state.left ?: Long.MAX_VALUE) <= 120
        accent = when { state.phase == Phase.DAYOFF && state.day == 6 -> Color.rgb(0xFF,0xD1,0x66); urgent -> Color.rgb(0xFF,0x6B,0x4A); light -> darken(raw); else -> raw }
        text = if (light) Color.rgb(0x17, 0x18, 0x21) else Color.WHITE
        dim = alpha(text, .58f)

        background(w, h, raw)
        when {
            state.phase == Phase.EMPTY -> empty(w, h)
            state.manualVacation -> vacation(w, h)
            w >= 250 && h >= 250 -> large(w, h)
            w >= 250 -> medium(w, h)
            h >= 250 -> tall(w, h)
            else -> small(0f, 0f, w, h)
        }
        return Painted(bmp, spot)
    }

    // ---------- режим каникул ----------

    /** Отдельная композиция без фиктивного предмета и списка уроков. */
    private fun vacation(w: Float, h: Float) {
        val compact = w < 150f || h < 125f
        val pad = if (compact) 12f else 16f
        header(pad, w - pad, if (compact) 9f else 13f)

        val centerY = if (compact) h * .43f else h * .42f
        val titleSize = min(if (compact) 20f else 29f, w * if (compact) .22f else .16f)
        val titlePaint = textPaint(display, titleSize, Color.rgb(0xFF, 0xE2, 0xA0), -.02f)
        titlePaint.setShadowLayer(if (compact) 5f else 9f, 0f, 0f, alpha(Color.rgb(0xF2, 0xC5, 0x62), .38f))
        val seasonLabel = VacationSeason.labels[st.vacationSeason.coerceIn(
            VacationSeason.SUMMER, VacationSeason.SPRING
        )]
        val label = if (w >= 280f) "$seasonLabel каникулы" else "Каникулы!"
        val baseline = centerY - (titlePaint.ascent() + titlePaint.descent()) / 2
        val available = w - pad * 2
        val measured = titlePaint.measureText(label)
        cv.drawText(label, pad + max(0f, (available - measured) / 2), baseline, titlePaint)
        titlePaint.clearShadowLayer()

        val barY = if (compact) h - 22f else h - 30f
        vacationBar(pad, w - pad, barY)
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

        if (h >= 120 || st.manualVacation) { segments(l, r, bottom - 5); bottom -= 5 + if (tight) 5 else 9 }
        if (h >= 150) {
            line(caption(), l, bottom - 6.5f, r - l, 11f, regular, dim)
            bottom -= 13 + 2
        }
        val active = st.phase == Phase.LESSON || st.phase == Phase.BREAK
        val timerSize = if (active) { if (tight) 26f else 32f } else 22f
        timer(l, bottom - if (active && !tight) 34f else 27f, timerSize)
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
        if (h >= 112 || st.manualVacation) { segments(l, r, b - 5); b -= 5 + if (h < 130) 4 else 9 }
        // Во время урока/перемены таймер остаётся главным акцентом.
        // Вне учебного времени он становится компактной вторичной метрикой.
        val active = st.phase == Phase.LESSON || st.phase == Phase.BREAK
        val size = if (active) { if (h < 120) 26f else 32f } else 22f
        val timerTop = b - size - 2
        val used = timer(l, timerTop, size)
        line(caption(), l + used + 8, timerTop + size - 6, r - l - used - 8, 10f, regular, dim)

        val metaY = rowTop + icon + 6 + 7
        if (metaY + 8 <= timerTop) line(meta(), l, metaY, r - l, 11f, regular, dim)
    }

    private fun medium(w: Float, h: Float) {
        val pv = if (h < 140) 10f else 14f
        val inner = w - 32
        val next = st.lessons.drop(st.current + 1)
        val showPanel = look.next && !st.manualVacation
        val leftW = if (showPanel) min(194f, inner - 112f) else inner
        hero(16f, pv, 16 + leftW, h - pv)
        if (!showPanel) return

        val px = 16 + leftW + 12
        val pr = w - 16
        card(px, pv, pr, h - pv, 18f, alpha(text, if (look.style == Look.LIGHT) .055f else .07f))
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
            val cancelled = lesson.subject.startsWith("✕ ")
            val clean = lesson.subject.removePrefix("✕ ").trim()
            val s = Subjects.find(clean)
            iconBox(px + 8, y + 7, 17f, clean, accent)
            line(s.short, px + 31, y + 8, pr - px - 39, 13f, semi, alpha(text, if (cancelled) .36f else 1f))
            if (cancelled) {
                val strike = textPaint(semi, 13f, text, 0f)
                val width = min(pr - px - 39, strike.measureText(s.short))
                fill.color = alpha(text, .48f)
                cv.drawLine(px + 31, y + 8, px + 31 + width, y + 8, fill)
            }
            line(listOfNotNull(hhmm(lesson.start).takeIf { look.time }, lesson.room.takeIf { look.room && it.isNotBlank() })
                .joinToString(" · "), px + 31, y + 23, pr - px - 39, 11f, regular, dim)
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
            val cancelled = lesson.subject.startsWith("✕ ")
            val cleanSubject = lesson.subject.removePrefix("✕ ").trim()
            val s = Subjects.find(cleanSubject)
            val a = if (cancelled) .34f else if (i < st.current && !st.otherDay) .42f else 1f
            val cy = y + 16.5f
            if (i == st.current && !cancelled) card(l, y, r, y + 33, 12f, alpha(accent, .22f))
            var x = l + 8
            if (full) {
                line("${i + 1}", x, cy, 14f, 11f, regular, alpha(dim, .58f * a))
                x += 18
                iconBox(x, cy - 8.5f, 17f, cleanSubject, accent)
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
            val label = if (full) s.name else s.short
            line(label, x, cy, right - x, 13f, semi, alpha(text, a))
            if (cancelled) {
                fill.color = alpha(text, .55f)
                val width = min(right - x, textPaint(semi, 13f, text, 0f).measureText(label))
                cv.drawLine(x, cy, x + width, cy, fill)
            }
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

    private fun status(): String {
        if (st.manualVacation) return "КАНИКУЛЫ"
        return when (st.phase) {
        Phase.LESSON -> "СЕЙЧАС УРОК"
        Phase.BREAK -> "ПЕРЕМЕНА"
        Phase.BEFORE -> "СКОРО УРОКИ"
        Phase.NIGHT -> "НОЧЬ"
        Phase.DONE -> dayLabel()
        Phase.DAYOFF -> if (st.day == 6) "ВОСКРЕСЕНЬЕ · ЧИЛЛ" else "ВЫХОДНОЙ"
        Phase.EMPTY -> ""
        }
    }

    private fun caption(): String {
        if (st.manualVacation) return ""
        return when (st.phase) {
        Phase.LESSON -> "до конца"
        Phase.BREAK -> "до начала"
        Phase.BEFORE, Phase.NIGHT -> if (st.current == 1 && st.lessons.firstOrNull()?.subject?.startsWith("✕ ") == true) "Можно поспать · начало в ${st.main?.let { hhmm(it.start) }.orEmpty()}" else if (st.phase == Phase.NIGHT && st.left != null) {
            val leftSeconds = st.left ?: 0L
            val sleepSeconds = (leftSeconds - 2700).coerceAtLeast(0)
            val sleepHours = sleepSeconds / 3600
            val sleepMinutes = sleepSeconds / 60 % 60
            val tomorrow = st.lessons.filterNot { it.subject.startsWith("✕ ") }
            val sleepText = if (sleepSeconds > 0) "сон ~${sleepHours}ч ${sleepMinutes}м" else "сборы"
            "$sleepText · завтра ${tomorrow.size} уроков" + if (tomorrow.any { Subjects.find(it.subject).name == "Физкультура" }) " · форма" else ""
        } else "до урока"
        Phase.DONE -> if (st.tomorrow) "начало завтра" else "начало"
        else -> "начало · " + Schedule.DAY_SHORT[st.day]
        }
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
        val glyph = if (st.manualVacation) when (st.vacationSeason) {
            VacationSeason.SUMMER -> "🏖️"
            VacationSeason.AUTUMN -> "🍂"
            VacationSeason.WINTER -> "❄️"
            VacationSeason.SPRING -> "🌸"
            else -> "🏖️"
        } else when (st.phase) {
            Phase.LESSON -> "💓"
            Phase.BREAK -> "⚡"
            Phase.NIGHT -> "🌙"
            Phase.BEFORE -> "☀️"
            Phase.DAYOFF -> if (st.day == 6) "🌴" else "☕"
            else -> "☕"
        }
        val pulse = if (st.phase == Phase.LESSON) (0.86f + 0.14f * kotlin.math.sin(System.currentTimeMillis() / 360.0).toFloat()) else 1f
        val badgeSize = 17f
        fill.shader = RadialGradient(l + 7f, cy, 12f,
            intArrayOf(alpha(accent, .62f * pulse), alpha(accent, .08f * pulse), alpha(accent, 0f)),
            floatArrayOf(0f, .72f, 1f), Shader.TileMode.CLAMP)
        cv.drawCircle(l + 7f, cy, 10f, fill)
        fill.shader = null
        fill.color = alpha(Color.BLACK, .18f)
        cv.drawCircle(l + 7f, cy + 1.5f, 6.5f, fill)
        val gp = textPaint(Typeface.DEFAULT, 12f, text, 0f).apply {
            setShadowLayer(2.5f, 0f, 1.2f, alpha(Color.BLACK, .45f))
            alpha = (255 * pulse).toInt()
        }
        cv.drawText(glyph, l, cy + 4f, gp)
        gp.clearShadowLayer()
        val day = if (st.phase == Phase.DAYOFF && st.day == 6) "ВС" else Schedule.DAY_SHORT[st.day]
        val vacation = if (st.manualVacation) null else VacationDate.days(context)
        val dayText = if (vacation != null) "$day · до каникул: $vacation дн." else day
        lineRight(dayText, r, cy, if (vacation != null) 118f else 30f, if (vacation != null) 9f else 11f, bold, dim)
        val statusColor = if ((st.phase == Phase.LESSON || st.phase == Phase.BREAK) && (st.left ?: Long.MAX_VALUE) <= 120) accent else accent
        if (!st.manualVacation) {
            line(status(), l + 17, cy, r - l - 47, 11f, bold, statusColor, .08f)
        }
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
        val urgent = (st.phase == Phase.LESSON || st.phase == Phase.BREAK) && (st.left ?: Long.MAX_VALUE) <= 120
        val vacationGold = Color.rgb(0xF2, 0xC5, 0x62)
        val p = textPaint(Typeface.DEFAULT_BOLD, if (st.manualVacation) min(size, 25f) else size,
            if (st.manualVacation) vacationGold else if (urgent) Color.rgb(0xFF,0x6B,0x4A) else text, 0f)
        if (st.manualVacation) {
            val label = "Каникулы!"
            val rendered = timerText
            if (rendered != null) {
                cv.drawText(rendered, x, top + p.textSize * .928f, p)
            } else {
                spot = TimerSpot(x, top, p.textSize, p.color)
            }
            return p.measureText(label)
        }
        val left = st.left
        if (left == null) {
            val value = st.main?.let { hhmm(it.start) }.orEmpty()
            cv.drawText(value, x, top + size * .928f, p)
            return p.measureText(value)
        }
        val sample = if (left >= 36000) "00:00:00" else if (left >= 3600) "0:00:00" else "00:00"
        val t = timerText
        if (t != null) cv.drawText(t, x, top + size * .928f, p) else spot = TimerSpot(x, top, size, p.color)
        return p.measureText(sample)
    }

    private fun segments(l: Float, r: Float, y: Float) {
        if (st.manualVacation) {
            vacationBar(l, r, y)
            return
        }
        val n = st.lessons.size
        if (n == 0) return
        val gap = 3f
        val unit = (r - l - gap * (n - 1)) / (n + 1)
        var x = l
        for (i in 0 until n) {
            val w = if (i == st.current) unit * 2 else unit
            val color = when {
                st.phase == Phase.DAYOFF && st.day == 6 -> Color.rgb(0xFF,0xD1,0x66)
                i == st.current && !st.otherDay -> accent
                i < st.current && !st.otherDay -> alpha(accent, .45f)
                else -> alpha(text, if (look.style == Look.LIGHT) .12f else .14f)
            }
            if (st.phase == Phase.DAYOFF && st.day == 6) {
                fill.shader = LinearGradient(x, y, x + w, y + 5,
                    intArrayOf(Color.rgb(0xFF,0xE6,0x9A), Color.rgb(0xFF,0xB8,0x3D)), null, Shader.TileMode.CLAMP)
                cv.drawRoundRect(RectF(x, y, x + w, y + 5), 2.5f, 2.5f, fill)
                fill.shader = null
            } else card(x, y, x + w, y + 5, 2.5f, color)
            x += w + gap
        }
    }

    private fun vacationBar(l: Float, r: Float, y: Float) {
        val height = 6f
        val rect = RectF(l, y, r, y + height)
        val gold = Color.rgb(0xD9, 0xA9, 0x43)
        fill.shader = null
        fill.color = alpha(gold, .22f)
        fill.setShadowLayer(7f, 0f, 0f, alpha(Color.rgb(0xFF, 0xD4, 0x78), .42f))
        cv.drawRoundRect(rect, height / 2, height / 2, fill)
        fill.clearShadowLayer()
        val base = LinearGradient(l, y, r, y + height,
            intArrayOf(Color.rgb(0xB8, 0x82, 0x2F), Color.rgb(0xF2, 0xC5, 0x62),
                Color.rgb(0xFF, 0xE8, 0xA0), Color.rgb(0xD6, 0xA0, 0x3B)),
            floatArrayOf(0f, .34f, .62f, 1f), Shader.TileMode.CLAMP)
        fill.shader = base
        cv.drawRoundRect(rect, height / 2, height / 2, fill)
        fill.shader = null
        // The highlight advances whenever the widget is naturally redrawn.
        // No periodic background alarm is used, preserving battery life.
        val progress = (System.currentTimeMillis() % 9000L) / 9000f
        val center = l - (r - l) * .18f + (r - l) * 1.36f * progress
        val shineWidth = max(10f, (r - l) * .16f)
        fill.shader = LinearGradient(center - shineWidth, y, center + shineWidth, y + height,
            intArrayOf(Color.TRANSPARENT, alpha(Color.WHITE, .08f), alpha(Color.rgb(0xFF, 0xF4, 0xC8), .78f),
                alpha(Color.WHITE, .10f), Color.TRANSPARENT),
            floatArrayOf(0f, .28f, .5f, .72f, 1f), Shader.TileMode.CLAMP)
        cv.drawRoundRect(rect, height / 2, height / 2, fill)
        fill.shader = null
        fill.color = alpha(Color.WHITE, .32f)
        cv.drawRoundRect(RectF(l + 2f, y + 1f, r - 2f, y + 1.1f), .5f, .5f, fill)
    }

    private fun iconBox(x: Float, y: Float, size: Float, subject: String, color: Int) {
        val subjectColor = Subjects.find(subject.removePrefix("✕ ").trim()).color
        val base = if (look.bySubject) subjectColor else blend(subjectColor, color, .42f)
        val rect = RectF(x, y, x + size, y + size)
        fill.shader = RadialGradient(x + size * .30f, y + size * .22f, size * 1.1f,
            intArrayOf(Color.WHITE, base, darken(base)), floatArrayOf(0f, .34f, 1f), Shader.TileMode.CLAMP)
        cv.drawRoundRect(rect, size * .32f, size * .32f, fill)
        fill.shader = null
        fill.color = alpha(Color.BLACK, .16f)
        cv.drawOval(RectF(x + size * .18f, y + size * .80f, x + size * .84f, y + size * .96f), fill)
        val g = size * .58f
        drawIcon(Subjects.find(subject.removePrefix("✕ ").trim()).icon, x + (size - g) / 2, y + (size - g) / 2, g, Color.WHITE)
        fill.color = alpha(Color.WHITE, .48f)
        cv.drawOval(RectF(x + size * .17f, y + size * .12f, x + size * .42f, y + size * .21f), fill)
    }

    private fun drawIcon(res: Int, x: Float, y: Float, size: Float, color: Int) {
        fun pass(dx: Float, dy: Float, tint: Int, alphaValue: Int) {
            val d = context.getDrawable(res)?.mutate() ?: return
            d.setTint(tint)
            d.alpha = alphaValue
            cv.save()
            cv.translate(x + dx, y + dy)
            cv.scale(size / 96f, size / 96f)
            d.setBounds(0, 0, 96, 96)
            d.draw(cv)
            cv.restore()
        }
        // Three aligned layers create a raised, softly bevelled glyph while
        // keeping each subject replaceable through its drawable resource.
        pass(0f, size * .055f, Color.BLACK, (Color.alpha(color) * .28f).toInt())
        pass(-size * .018f, -size * .018f, Color.WHITE, (Color.alpha(color) * .24f).toInt())
        pass(0f, 0f, color, Color.alpha(color))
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

    private fun draw(value: String, x: Float, cy: Float, width: Float, p: TextPaint) {
        if (width <= 4 || value.isEmpty()) return
        val s = TextUtils.ellipsize(value, p, width, TextUtils.TruncateAt.END).toString()
        cv.drawText(s, x, cy - (p.ascent() + p.descent()) / 2, p)
    }

    private fun line(v: String, x: Float, cy: Float, width: Float, size: Float, face: Typeface, color: Int, spacing: Float = 0f) =
        draw(v, x, cy, width, textPaint(face, size, color, spacing))

    private fun lineRight(v: String, right: Float, cy: Float, width: Float, size: Float, face: Typeface, color: Int) {
        val p = textPaint(face, size, color, 0f)
        draw(v, right - min(width, p.measureText(v)), cy, width, p)
    }

    private fun background(w: Float, h: Float, raw: Int) {
        val clip = Path().apply { addRoundRect(RectF(0f, 0f, w, h), 28f, 28f, Path.Direction.CW) }
        val base = when (look.style) {
            Look.LIGHT -> Color.rgb(0xF6, 0xF6, 0xF9)
            Look.GRADIENT -> Color.rgb(0x14, 0x16, 0x20)
            else -> Color.rgb(0x13, 0x15, 0x1C)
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
            val strength = if (look.style == Look.LIGHT) .24f else .30f
            RadialGradient(w, 0f, max(w, h) * 1.05f,
                intArrayOf(alpha(raw, strength), alpha(raw, 0f)), floatArrayOf(0f, .62f), Shader.TileMode.CLAMP)
        }
        cv.drawPath(clip, fill)
        fill.shader = null
    }

    private fun blend(a: Int, b: Int, amount: Float): Int = Color.rgb(
        (Color.red(a) * (1 - amount) + Color.red(b) * amount).toInt(),
        (Color.green(a) * (1 - amount) + Color.green(b) * amount).toInt(),
        (Color.blue(a) * (1 - amount) + Color.blue(b) * amount).toInt()
    )

    private fun darken(c: Int): Int {
        val hsv = FloatArray(3)
        Color.colorToHSV(c, hsv)
        hsv[1] = max(hsv[1], .55f)
        hsv[2] = min(hsv[2], .72f)
        return Color.HSVToColor(hsv)
    }

    companion object {
        fun format(s: Long): String =
            if (s >= 3600) "%d:%02d:%02d".format(s / 3600, s / 60 % 60, s % 60) else "%02d:%02d".format(s / 60, s % 60)
    }
}
