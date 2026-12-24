package com.poco.schedulewidget

import android.animation.ValueAnimator
import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.SweepGradient
import android.graphics.drawable.GradientDrawable
import android.view.HapticFeedbackConstants
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.ViewGroup
import android.view.animation.DecelerateInterpolator
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin

val Context.dens: Float get() = resources.displayMetrics.density
fun Context.dp(v: Int): Int = (v * dens).roundToInt()

fun Context.round(color: Int, radius: Int): GradientDrawable = GradientDrawable().apply {
    setColor(color)
    cornerRadius = radius * dens
}

/** Лёгкое «вдавливание» при нажатии. */
@SuppressLint("ClickableViewAccessibility")
fun View.pressable(onClick: () -> Unit) {
    setOnClickListener { onClick() }
    setOnTouchListener { v, e ->
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN -> v.animate().scaleX(.97f).scaleY(.97f).setDuration(90).start()
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> v.animate().scaleX(1f).scaleY(1f).setDuration(120).start()
        }
        false
    }
}

/** Экраны в ряд, листаются пальцем. Дочерние элементы могут запретить перехват (круг цвета, ползунок). */
class Pager(context: Context) : ViewGroup(context) {
    var page = 0
        private set
    var onOffset: (Float) -> Unit = {}
    var onPage: (Int) -> Unit = {}
    private var position = 0f
    private var downX = 0f
    private var downY = 0f
    private var startPosition = 0f
    private var dragging = false
    private var animator: ValueAnimator? = null
    private val slop = ViewConfiguration.get(context).scaledTouchSlop

    override fun onMeasure(w: Int, h: Int) {
        setMeasuredDimension(MeasureSpec.getSize(w), MeasureSpec.getSize(h))
        for (i in 0 until childCount) getChildAt(i).measure(
            MeasureSpec.makeMeasureSpec(measuredWidth, MeasureSpec.EXACTLY),
            MeasureSpec.makeMeasureSpec(measuredHeight, MeasureSpec.EXACTLY)
        )
    }

    override fun onLayout(changed: Boolean, l: Int, t: Int, r: Int, b: Int) {
        for (i in 0 until childCount) getChildAt(i).layout(i * width, 0, (i + 1) * width, height)
        scrollTo((position * width).roundToInt(), 0)
    }

    private fun move(p: Float) {
        position = p.coerceIn(0f, (childCount - 1).toFloat())
        scrollTo((position * width).roundToInt(), 0)
        onOffset(position)
    }

    fun go(target: Int) {
        val t = target.coerceIn(0, childCount - 1)
        val changed = t != page
        page = t
        animator?.cancel()
        animator = ValueAnimator.ofFloat(position, t.toFloat()).apply {
            duration = 260
            interpolator = DecelerateInterpolator(1.6f)
            addUpdateListener { move(it.animatedValue as Float) }
            start()
        }
        if (changed) {
            performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
            onPage(t)
        }
    }

    override fun onInterceptTouchEvent(e: MotionEvent): Boolean {
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN -> { downX = e.x; downY = e.y; dragging = false; startPosition = position }
            MotionEvent.ACTION_MOVE -> if (abs(e.x - downX) > slop * 2 && abs(e.x - downX) > abs(e.y - downY) * 1.6f) {
                dragging = true
                animator?.cancel()
            }
        }
        return dragging
    }

    @SuppressLint("ClickableViewAccessibility")
    override fun onTouchEvent(e: MotionEvent): Boolean {
        when (e.actionMasked) {
            MotionEvent.ACTION_MOVE -> {
                if (!dragging && abs(e.x - downX) > slop) dragging = true
                if (dragging) move(startPosition + (downX - e.x) / width)
            }
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> if (dragging) {
                val delta = position - page
                go(if (abs(delta) > .22f) page + if (delta > 0) 1 else -1 else page)
                dragging = false
            }
        }
        return true
    }
}

class Toggle(context: Context, private var checked: Boolean, private var accent: Int, private val onChange: (Boolean) -> Unit) : View(context) {
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private var knob = if (checked) 1f else 0f
    private val ios = Look.load(context).apple

    fun setAccent(color: Int) { accent = color; invalidate() }

    fun set(value: Boolean, notify: Boolean) {
        if (value == checked) return
        checked = value
        ValueAnimator.ofFloat(knob, if (value) 1f else 0f).apply {
            duration = 180
            addUpdateListener { knob = it.animatedValue as Float; invalidate() }
            start()
        }
        if (notify) onChange(value)
    }

    fun toggle() = set(!checked, true)

    override fun onMeasure(w: Int, h: Int) = setMeasuredDimension(context.dp(if (ios) 51 else 46), context.dp(if (ios) 31 else 28))

    override fun onDraw(c: Canvas) {
        val d = context.dens
        paint.color = if (checked) accent else if (ios) Color.rgb(0x39, 0x39, 0x3D) else Color.rgb(0x2A, 0x2D, 0x38)
        val half = height / 2f
        c.drawRoundRect(0f, 0f, width.toFloat(), height.toFloat(), half, half, paint)
        paint.color = Color.WHITE
        if (ios) c.drawCircle((15.5f + 20 * knob) * d, half, 13.5f * d, paint)
        else c.drawCircle((14 + 18 * knob) * d, half, 11 * d, paint)
    }
}

/** Кольцо всех цветов: тянешь пальцем — меняется оттенок. */
class ColorWheel(
    context: Context,
    private val onPick: (color: Int, finished: Boolean) -> Unit,
    private val onCenter: () -> Unit
) : View(context) {
    private val hsv = floatArrayOf(246f, .51f, 1f)
    private val ring = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE }
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private var onRing = false
    private var lastTick = 0

    var color: Int
        get() = Color.HSVToColor(hsv)
        set(value) {
            val v = FloatArray(3)
            Color.colorToHSV(value, v)
            v.copyInto(hsv)
            invalidate()
        }

    var saturation: Float
        get() = hsv[1]
        set(value) { hsv[1] = value; invalidate() }

    override fun onMeasure(w: Int, h: Int) = setMeasuredDimension(MeasureSpec.getSize(w), context.dp(196))

    override fun onDraw(c: Canvas) {
        val d = context.dens
        val cx = width / 2f
        val cy = height / 2f
        val radius = 80 * d
        ring.strokeWidth = 24 * d
        ring.shader = SweepGradient(cx, cy, intArrayOf(Color.RED, Color.YELLOW, Color.GREEN, Color.CYAN, Color.BLUE, Color.MAGENTA, Color.RED), null)
            .apply { setLocalMatrix(Matrix().apply { setRotate(-90f, cx, cy) }) }
        c.drawCircle(cx, cy, radius, ring)
        val a = Math.toRadians(hsv[0].toDouble() - 90)
        val kx = cx + radius * cos(a).toFloat()
        val ky = cy + radius * sin(a).toFloat()
        paint.color = Color.WHITE
        c.drawCircle(kx, ky, 17 * d, paint)
        paint.color = color
        c.drawCircle(kx, ky, 13 * d, paint)
        c.drawCircle(cx, cy, 42 * d, paint)
        paint.color = if (Color.luminance(color) > .45f) Color.BLACK else Color.WHITE
        paint.textAlign = Paint.Align.CENTER
        paint.textSize = 13 * d
        paint.isFakeBoldText = true
        c.drawText("#%06X".format(color and 0xFFFFFF), cx, cy + 4.5f * d, paint)
    }

    @SuppressLint("ClickableViewAccessibility")
    override fun onTouchEvent(e: MotionEvent): Boolean {
        val dx = e.x - width / 2f
        val dy = e.y - height / 2f
        val dist = hypot(dx, dy)
        val d = context.dens
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                if (dist > 108 * d) return false
                onRing = dist > 52 * d
                parent.requestDisallowInterceptTouchEvent(true)
            }
            MotionEvent.ACTION_CANCEL -> { if (onRing) onPick(color, true); return true }
        }
        if (onRing) {
            hsv[0] = ((Math.toDegrees(atan2(dy, dx).toDouble()) + 450) % 360).toFloat()
            val tick = (hsv[0] / 8).toInt()
            if (tick != lastTick) {
                lastTick = tick
                performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
            }
            invalidate()
            onPick(color, e.actionMasked == MotionEvent.ACTION_UP)
        } else if (e.actionMasked == MotionEvent.ACTION_UP && dist < min(46 * d, width / 2f)) onCenter()
        return true
    }
}

/** Карточка урока: свайп влево открывает «Отменить сегодня» и «Заменить». */
class SwipeRow(context: Context, private val front: View, private val actions: View, private val onTap: () -> Unit) :
    android.widget.FrameLayout(context) {
    private var downX = 0f
    private var downY = 0f
    private var start = 0f
    private var dragging = false
    private val slop = ViewConfiguration.get(context).scaledTouchSlop

    init {
        addView(actions, LayoutParams(LayoutParams.WRAP_CONTENT, LayoutParams.MATCH_PARENT, android.view.Gravity.END))
        addView(front, LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT))
        actions.visibility = View.INVISIBLE
        isClickable = true
    }

    private val reveal: Float get() = actions.width.toFloat()

    private fun settle(open: Boolean) {
        front.animate().translationX(if (open) -reveal else 0f).setDuration(200)
            .setInterpolator(DecelerateInterpolator())
            .withEndAction { if (!open) actions.visibility = View.INVISIBLE }.start()
        if (open) performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
    }

    override fun onInterceptTouchEvent(e: MotionEvent): Boolean {
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN -> { downX = e.x; downY = e.y; start = front.translationX; dragging = false }
            MotionEvent.ACTION_MOVE -> {
                val dx = e.x - downX
                if (abs(dx) > slop && abs(dx) > abs(e.y - downY) * 1.3f) {
                    dragging = true
                    actions.visibility = View.VISIBLE
                    parent.requestDisallowInterceptTouchEvent(true)
                }
            }
        }
        // Нажатия по открытым кнопкам проходят к ним, остальное берём себе.
        return dragging || !(start < 0 && e.x > width - reveal)
    }

    @SuppressLint("ClickableViewAccessibility")
    override fun onTouchEvent(e: MotionEvent): Boolean {
        val dx = e.x - downX
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN -> { downX = e.x; downY = e.y; start = front.translationX; dragging = false }
            MotionEvent.ACTION_MOVE -> {
                if (!dragging && abs(dx) > slop && abs(dx) > abs(e.y - downY) * 1.3f) {
                    dragging = true
                    actions.visibility = View.VISIBLE
                    parent.requestDisallowInterceptTouchEvent(true)
                }
                if (dragging) front.translationX = (start + dx).coerceIn(-reveal, 0f)
            }
            MotionEvent.ACTION_UP -> if (dragging) settle(front.translationX < -reveal * .4f)
                else if (start < 0) settle(false)
                else if (abs(dx) < slop && abs(e.y - downY) < slop) onTap()
            MotionEvent.ACTION_CANCEL -> if (dragging) settle(false)
        }
        return true
    }
}
