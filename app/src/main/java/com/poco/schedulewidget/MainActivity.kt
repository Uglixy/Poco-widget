package com.poco.schedulewidget

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.AlertDialog
import android.app.Dialog
import android.app.DatePickerDialog
import android.app.TimePickerDialog
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.ColorDrawable
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.app.WallpaperManager
import android.provider.Settings
import android.text.InputType
import android.text.TextUtils
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.WindowInsets
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.SeekBar
import android.widget.TextView
import android.widget.Toast
import java.time.LocalDate

private const val MP = ViewGroup.LayoutParams.MATCH_PARENT
private const val WC = ViewGroup.LayoutParams.WRAP_CONTENT

private val BG = Color.rgb(0x07, 0x08, 0x0B)
private val CARD = Color.rgb(0x13, 0x15, 0x1C)
private val CHIP = Color.rgb(0x1A, 0x1C, 0x25)
private val DIM = Color.rgb(0x8A, 0x8F, 0xA3)

class MainActivity : Activity() {
    private lateinit var pager: Pager
    private lateinit var nav: FrameLayout
    private val pages = arrayOfNulls<ScrollView>(3)
    private val columns = arrayOfNulls<LinearLayout>(3)
    /** Что перекрасить при смене акцента, по экранам (индекс 3 — нижнее меню). */
    private val tints = Array(4) { mutableListOf<(Int) -> Unit>() }
    private var building = 0
    private lateinit var look: Look
    private var day = 0
    private var previewMode = 1
    private var preview: PreviewView? = null
    private var insetTop = 0
    private var insetBottom = 0
    private var lastWidgetPush = 0L

    private val handler = Handler(Looper.getMainLooper())
    private val ticker = object : Runnable {
        override fun run() {
            preview?.invalidate()
            handler.postDelayed(this, 1000)
        }
    }

    private val semi: Typeface by lazy { resources.getFont(R.font.inter_semibold) }
    private val regular: Typeface by lazy { resources.getFont(R.font.inter_regular) }
    private val bold: Typeface by lazy { resources.getFont(R.font.inter_bold) }
    private val display: Typeface by lazy { resources.getFont(R.font.inter_display) }

    override fun onCreate(saved: Bundle?) {
        super.onCreate(saved)
        look = Look.load(this)
        day = (LocalDate.now().dayOfWeek.value - 1).let { if (it > 5) 0 else it }
        edgeToEdge()

        val root = FrameLayout(this).apply { setBackgroundColor(BG) }
        pager = Pager(this)
        for (i in 0..2) {
            val column = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
            val scroll = ScrollView(this).apply {
                isVerticalScrollBarEnabled = false
                clipToPadding = false
                addView(column, MP, WC)
            }
            columns[i] = column
            pages[i] = scroll
            pager.addView(scroll)
        }
        root.addView(pager, MP, MP)
        nav = buildNav()
        root.addView(nav, FrameLayout.LayoutParams(MP, dp(64), Gravity.BOTTOM))
        root.setOnApplyWindowInsetsListener { _, insets ->
            @Suppress("DEPRECATION")
            if (Build.VERSION.SDK_INT >= 30) {
                val bars = insets.getInsets(WindowInsets.Type.systemBars())
                insetTop = bars.top
                insetBottom = bars.bottom
            } else {
                insetTop = insets.systemWindowInsetTop
                insetBottom = insets.systemWindowInsetBottom
            }
            applyInsets()
            insets
        }
        setContentView(root)
        applyInsets()
        rebuild()
    }

    @Suppress("DEPRECATION")
    private fun edgeToEdge() {
        window.statusBarColor = Color.TRANSPARENT
        window.navigationBarColor = Color.TRANSPARENT
        if (Build.VERSION.SDK_INT >= 29) window.isNavigationBarContrastEnforced = false
        if (Build.VERSION.SDK_INT >= 30) window.setDecorFitsSystemWindows(false)
        else window.decorView.systemUiVisibility = View.SYSTEM_UI_FLAG_LAYOUT_STABLE or
            View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN or View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
    }

    private fun applyInsets() {
        columns.forEach { it?.setPadding(dp(16), insetTop + dp(16), dp(16), insetBottom + dp(104)) }
        (nav.layoutParams as FrameLayout.LayoutParams).apply {
            setMargins(dp(16), 0, dp(16), insetBottom + dp(14))
        }
        nav.requestLayout()
    }

    override fun onResume() {
        super.onResume()
        rebuild()
        ScheduleWidgetProvider.updateAll(this)
        handler.post(ticker)
    }

    override fun onPause() {
        handler.removeCallbacks(ticker)
        super.onPause()
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        @Suppress("DEPRECATION")
        if (pager.page != 0) pager.go(0) else super.onBackPressed()
    }

    fun openPage(index: Int) = pager.go(index)

    private fun accent() = look.accent

    private fun tint(apply: (Int) -> Unit) {
        tints[building].add(apply)
        apply(accent())
    }

    private fun retint() = tints.forEach { list -> list.forEach { it(accent()) } }

    private fun change(new: Look, push: Boolean = true) {
        look = new
        look.save(this)
        preview?.look = look
        retint()
        if (push) ScheduleWidgetProvider.updateAll(this)
    }

    private fun rebuild() {
        for (i in 0..2) {
            val keep = pages[i]!!.scrollY
            building = i
            tints[i].clear()
            columns[i]!!.removeAllViews()
            when (i) {
                0 -> schedulePage(columns[0]!!)
                1 -> widgetPage(columns[1]!!)
                else -> settingsPage(columns[2]!!)
            }
            pages[i]!!.post { pages[i]!!.scrollTo(0, keep) }
        }
    }

    // ---------- общие элементы ----------

    private fun text(value: String, size: Float, color: Int = Color.WHITE, face: Typeface = semi) = TextView(this).apply {
        text = value
        textSize = size
        setTextColor(color)
        typeface = face
        includeFontPadding = false
    }

    private fun column() = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
    private fun row() = LinearLayout(this).apply { gravity = Gravity.CENTER_VERTICAL }

    private fun lp(w: Int = MP, h: Int = WC, weight: Float = 0f, top: Int = 0, left: Int = 0) =
        LinearLayout.LayoutParams(w, h, weight).apply { setMargins(dp(left), dp(top), 0, 0) }

    private fun card(padding: Int = 6) = column().apply {
        background = round(CARD, 24)
        setPadding(dp(padding), dp(padding), dp(padding), dp(padding))
    }

    private fun title(value: String) = text(value, 30f, face = display).apply { letterSpacing = -.02f }

    private fun section(value: String) = text(value, 12f, DIM, bold).apply {
        letterSpacing = .08f
        setPadding(dp(8), 0, 0, dp(8))
    }

    private fun bigButton(value: String, onClick: () -> Unit) = text(value, 15f, face = bold).apply {
        gravity = Gravity.CENTER
        setPadding(dp(12), dp(17), dp(12), dp(17))
        tint {
            background = round(it, 18)
            setTextColor(on(it))
        }
        pressable(onClick)
    }

    private fun blendColors(a: Int, b: Int, amount: Float): Int = Color.rgb(
        (Color.red(a) * (1 - amount) + Color.red(b) * amount).toInt(),
        (Color.green(a) * (1 - amount) + Color.green(b) * amount).toInt(),
        (Color.blue(a) * (1 - amount) + Color.blue(b) * amount).toInt()
    )

    private fun on(color: Int) = if (Color.luminance(color) > .5f) Color.BLACK else Color.WHITE

    private fun chips(labels: List<String>, selected: Int, radius: Int = 14, onSelect: (Int) -> Unit) = row().apply {
        var current = selected
        val views = labels.mapIndexed { i, label ->
            text(label, 13f, face = bold).apply {
                gravity = Gravity.CENTER
                maxLines = 1
                setPadding(0, dp(15), 0, dp(15))
            }.also { addView(it, lp(0, WC, 1f, left = if (i == 0) 0 else 6)) }
        }
        tint { a ->
            views.forEachIndexed { i, v ->
                val active = i == current
                v.background = GradientDrawable(
                    GradientDrawable.Orientation.TL_BR,
                    if (active) intArrayOf(blendColors(a, Color.WHITE, .10f), blendColors(a, Color.BLACK, .12f))
                    else intArrayOf(blendColors(CHIP, Color.WHITE, .035f), CHIP)
                ).apply {
                    cornerRadius = dp(radius).toFloat()
                    if (!active) setStroke(dp(1), alpha(Color.WHITE, .045f))
                }
                v.elevation = dp(if (active) 4 else 1).toFloat()
                v.setTextColor(if (active) on(a) else if (radius == 16) Color.rgb(0xB4, 0xB8, 0xC8) else Color.WHITE)
            }
        }
        val mine = tints[building].last()
        views.forEachIndexed { i, v -> v.pressable {
            v.performHapticFeedback(android.view.HapticFeedbackConstants.CLOCK_TICK)
            current = i
            mine(accent())
            onSelect(i)
        } }
    }

    private fun vacationSeasonChips(selected: Int, onSelect: (Int) -> Unit) = row().apply {
        VacationSeason.labels.forEachIndexed { index, label ->
            val color = VacationSeason.color(index)
            val active = index == selected
            val chip = text(label, 11f, if (active) Color.WHITE else color, bold).apply {
                gravity = Gravity.CENTER
                maxLines = 1
                setPadding(dp(3), dp(13), dp(3), dp(13))
                background = if (active) {
                    GradientDrawable(
                        GradientDrawable.Orientation.TL_BR,
                        intArrayOf(blendColors(color, Color.WHITE, .10f), blendColors(color, Color.BLACK, .16f))
                    ).apply {
                        cornerRadius = dp(14).toFloat()
                        setStroke(dp(1), alpha(Color.WHITE, .22f))
                    }
                } else {
                    GradientDrawable().apply {
                        setColor(CHIP)
                        cornerRadius = dp(14).toFloat()
                        setStroke(dp(1), alpha(color, .72f))
                    }
                }
                elevation = dp(if (active) 4 else 1).toFloat()
            }
            addView(chip, lp(0, WC, 1f, left = if (index == 0) 0 else 6))
            chip.pressable {
                chip.performHapticFeedback(android.view.HapticFeedbackConstants.CLOCK_TICK)
                onSelect(index)
            }
        }
    }

    private fun item(title: String, sub: String? = null, trailing: View? = null, onClick: () -> Unit) = row().apply {
        minimumHeight = dp(56)
        setPadding(dp(10), dp(8), dp(10), dp(8))
        val texts = column()
        texts.addView(text(title, 15f))
        if (sub != null) texts.addView(text(sub, 12f, DIM, regular), lp(top = 3))
        addView(texts, lp(0, WC, 1f))
        if (trailing != null) addView(trailing, lp(WC, WC, left = 10))
        pressable(onClick)
    }

    private fun value(v: String) = text(v, 14f, DIM, regular)

    private fun toggleItem(title: String, sub: String?, checked: Boolean, onChange: (Boolean) -> Unit): View {
        val toggle = Toggle(this, checked, accent(), onChange)
        tint { toggle.setAccent(it) }
        return item(title, sub, toggle) { toggle.toggle() }
    }

    // ---------- нижнее меню ----------

    private fun buildNav(): FrameLayout {
        building = 3
        val bar = FrameLayout(this).apply {
            background = round(CHIP, 32)
            elevation = 12 * dens
            setPadding(dp(5), dp(5), dp(5), dp(5))
            isClickable = true
        }
        val pill = View(this)
        bar.addView(pill, FrameLayout.LayoutParams(0, MP))
        val tabs = row()
        bar.addView(tabs, MP, MP)
        val icons = mutableListOf<ImageView>()
        val labels = mutableListOf<TextView>()
        listOf(R.drawable.ic_calendar to "Расписание", R.drawable.ic_widget to "Виджет", R.drawable.ic_settings to "Настройки")
            .forEachIndexed { i, (icon, label) ->
                val tab = column().apply { gravity = Gravity.CENTER }
                val image = ImageView(this).apply { setImageResource(icon) }
                val name = text(label, 11f)
                tab.addView(image, lp(dp(22), dp(22)).apply { gravity = Gravity.CENTER_HORIZONTAL })
                tab.addView(name, lp(WC, WC, top = 4).apply { gravity = Gravity.CENTER_HORIZONTAL })
                tab.setOnClickListener {
                    tab.performHapticFeedback(android.view.HapticFeedbackConstants.CLOCK_TICK)
                    if (pager.page == i) pages[i]!!.smoothScrollTo(0, 0) else pager.go(i)
                }
                icons.add(image)
                labels.add(name)
                tabs.addView(tab, lp(0, MP, 1f))
            }
        var selected = 0
        tint { a ->
            pill.background = round(alpha(a, .18f), 27)
            icons.forEachIndexed { i, v ->
                v.setColorFilter(if (i == selected) a else DIM)
                labels[i].setTextColor(if (i == selected) a else DIM)
            }
        }
        val paintTabs = tints[3].last()
        pager.onPage = { p ->
            selected = p
            paintTabs(accent())
            icons[p].animate().scaleX(1.15f).scaleY(1.15f).setDuration(110).withEndAction {
                icons[p].animate().scaleX(1f).scaleY(1f).setDuration(140).start()
            }.start()
        }
        var offset = 0f
        fun place() {
            val w = tabs.width / 3
            if (w <= 0) return
            if (pill.layoutParams.width != w) pill.layoutParams = FrameLayout.LayoutParams(w, MP)
            pill.translationX = offset * w
        }
        pager.onOffset = { offset = it; place() }
        tabs.addOnLayoutChangeListener { _, _, _, _, _, _, _, _, _ -> tabs.post { place() } }
        return bar
    }

    // ---------- экран «Расписание» ----------

    private fun schedulePage(root: LinearLayout) {
        root.addView(title("Расписание"))
        root.addView(chips(Schedule.DAY_SHORT.take(6), day, 16) { day = it; handler.post { rebuild() } }, lp(top = 14))
        if (AlternateWeeks.enabled(this)) {
            val selected = if (AlternateWeeks.selected(this) == "A") 0 else 1
            root.addView(chips(listOf("Неделя А", "Неделя Б"), selected) {
                AlternateWeeks.select(this, if (it == 0) "A" else "B")
                saved()
            }, lp(top = 8))
        }

        val todayIndex = LocalDate.now().dayOfWeek.value - 1
        val lessons = if (day == todayIndex) DayOverrides.apply(this, LocalDate.now(), Schedule.lessons(this, day)) else Schedule.lessons(this, day)
        val state = ScheduleWidgetProvider.state(this)

        // Компактная акцентная карточка задаёт визуальную иерархию,
        // но сохраняет тёмную палитру и спокойную геометрию старого интерфейса.
        val featuredIndex = if (day == todayIndex &&
            state.phase in setOf(Phase.LESSON, Phase.BREAK, Phase.BEFORE, Phase.NIGHT) &&
            state.current in lessons.indices &&
            !lessons[state.current].subject.startsWith("✕ ")
        ) state.current else lessons.indexOfFirst { !it.subject.startsWith("✕ ") }
        if (featuredIndex >= 0) {
            root.addView(featuredLesson(lessons[featuredIndex], featuredIndex, day == todayIndex, state.phase), lp(top = 14))
        }

        val list = card(6)
        if (lessons.isEmpty()) {
            list.addView(text("Уроков нет", 15f, DIM).apply {
                gravity = Gravity.CENTER
                setPadding(0, dp(24), 0, dp(24))
            })
        }
        val visibleLessonIndices = lessons.indices.filter { it != featuredIndex }
        if (visibleLessonIndices.isEmpty() && featuredIndex >= 0) {
            list.addView(text("Это единственный урок на этот день", 12f, DIM, regular).apply {
                gravity = Gravity.CENTER
                setPadding(0, dp(18), 0, dp(18))
            })
        }
        visibleLessonIndices.forEachIndexed { visiblePosition, i ->
            val lesson = lessons[i]
            val cancelled = lesson.subject.startsWith("✕ ")
            val cleanSubject = lesson.subject.removePrefix("✕ ").trim()
            val s = Subjects.find(cleanSubject)
            val iconColor = if (look.bySubject) s.color else blendColors(s.color, look.accent, .20f)
            val line = row().apply {
                minimumHeight = dp(60)
                setPadding(dp(10), dp(8), dp(12), dp(8))
            }
            val icon = ImageView(this).apply {
                setImageResource(s.icon)
                setColorFilter(Color.WHITE)
                setPadding(dp(9), dp(9), dp(9), dp(9))
                background = GradientDrawable(GradientDrawable.Orientation.TL_BR,
                    intArrayOf(Color.WHITE, iconColor, Color.rgb((Color.red(iconColor) * .55f).toInt(), (Color.green(iconColor) * .55f).toInt(), (Color.blue(iconColor) * .55f).toInt()))).apply {
                    cornerRadius = dp(13).toFloat()
                }
                elevation = dp(3).toFloat()
            }
            line.addView(icon, lp(dp(40), dp(40)))
            val texts = column()
            texts.addView(text(cleanSubject, 15f).apply {
                maxLines = 1
                ellipsize = TextUtils.TruncateAt.END
                if (cancelled) { alpha = .38f; paintFlags = paintFlags or android.graphics.Paint.STRIKE_THRU_TEXT_FLAG }
            })
            val sub = "${hhmm(lesson.start)}–${hhmm(lesson.end)}" + if (lesson.room.isBlank()) "" else " · каб. ${lesson.room}"
            texts.addView(text(sub, 12f, DIM, regular), lp(top = 4))
            line.addView(texts, lp(0, WC, 1f, left = 12))
            val number = text("${i + 1}", 12f, look.accent, bold).apply {
                gravity = Gravity.CENTER
                background = round(alpha(look.accent, if (cancelled) .08f else .17f), 14)
            }
            line.addView(number, lp(dp(28), dp(28), left = 8))
            val today = LocalDate.now().dayOfWeek.value - 1
            if (state.phase == Phase.LESSON && day == today && state.current == i) tint {
                line.background = GradientDrawable().apply {
                    setColor(blendColors(CARD, it, .20f))
                    cornerRadius = dp(18).toFloat()
                    setStroke(dp(1), alpha(it, .38f))
                }
                number.background = round(alpha(it, .25f), 14)
                number.setTextColor(it)
            }
            line.tag = i
            line.pressable { editLesson(i) }
            var swipeStart = 0f
            line.setOnTouchListener { v, event ->
                when (event.actionMasked) {
                    android.view.MotionEvent.ACTION_DOWN -> { swipeStart = event.x; false }
                    android.view.MotionEvent.ACTION_UP -> {
                        val delta = event.x - swipeStart
                        if (day == todayIndex && kotlin.math.abs(delta) > dp(64)) {
                            v.performHapticFeedback(android.view.HapticFeedbackConstants.CLOCK_TICK)
                            quickTodayActions(i, cleanSubject, lesson.room)
                            true
                        } else false
                    }
                    else -> false
                }
            }
            line.setOnLongClickListener { v ->
                val clip = android.content.ClipData.newPlainText("lesson_index", i.toString())
                v.startDragAndDrop(clip, View.DragShadowBuilder(v), null, 0)
                true
            }
            line.setOnDragListener { v, event ->
                when (event.action) {
                    android.view.DragEvent.ACTION_DRAG_STARTED -> event.clipDescription?.hasMimeType("text/plain") == true
                    android.view.DragEvent.ACTION_DRAG_ENTERED -> { v.alpha = .58f; true }
                    android.view.DragEvent.ACTION_DRAG_EXITED -> { v.alpha = 1f; true }
                    android.view.DragEvent.ACTION_DROP -> {
                        val from = event.clipData.getItemAt(0).text.toString().toIntOrNull()
                        val to = v.tag as? Int
                        if (from != null && to != null && from in lessons.indices && to in lessons.indices && from != to) {
                            val reordered = lessons.toMutableList()
                            val source = reordered[from]
                            val target = reordered[to]
                            reordered[from] = source.copy(subject = target.subject, room = target.room)
                            reordered[to] = target.copy(subject = source.subject, room = source.room)
                            Schedule.save(this@MainActivity, day, reordered)
                            saved()
                        }
                        v.alpha = 1f
                        true
                    }
                    android.view.DragEvent.ACTION_DRAG_ENDED -> { v.alpha = 1f; true }
                    else -> false
                }
            }
            list.addView(line)
            if (visiblePosition != visibleLessonIndices.lastIndex) {
                list.addView(View(this).apply {
                    setBackgroundColor(alpha(Color.WHITE, .055f))
                }, lp(MP, dp(1), top = 1, left = 62))
            }
        }
        root.addView(list, lp(top = 12))
        for (i in 0 until list.childCount) {
            val child = list.getChildAt(i)
            child.alpha = 0f
            child.translationY = dp(8).toFloat()
            child.animate().alpha(1f).translationY(0f).setStartDelay(i * 24L).setDuration(240)
                .setInterpolator(android.view.animation.OvershootInterpolator(0.85f)).start()
        }
        val addLesson = text("+ Добавить урок", 14f, Color.WHITE, bold).apply {
            gravity = Gravity.CENTER
            setPadding(dp(20), dp(14), dp(20), dp(14))
            tint { color ->
                background = GradientDrawable(
                    GradientDrawable.Orientation.TL_BR,
                    intArrayOf(blendColors(color, Color.WHITE, .08f), blendColors(color, Color.BLACK, .18f))
                ).apply {
                    cornerRadius = dp(24).toFloat()
                    setStroke(dp(1), alpha(Color.WHITE, .12f))
                }
                elevation = dp(5).toFloat()
            }
            pressable { editLesson(-1) }
        }
        root.addView(row().apply {
            gravity = Gravity.END or Gravity.CENTER_VERTICAL
            addView(addLesson)
        }, lp(top = 12))
    }

    /** Главный урок — выразительная карточка из новой композиции. */
    private fun featuredLesson(lesson: Lesson, index: Int, isToday: Boolean, phase: Phase): View {
        val subject = Subjects.find(lesson.subject.removePrefix("✕ ").trim())
        val iconColor = if (look.bySubject) subject.color else blendColors(subject.color, look.accent, .20f)
        val startColor = blendColors(look.accent, Color.WHITE, .10f)
        val endColor = blendColors(look.accent, Color.BLACK, .22f)

        val panel = FrameLayout(this).apply {
            minimumHeight = dp(142)
            background = GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                intArrayOf(startColor, blendColors(startColor, endColor, .42f), endColor)
            ).apply {
                cornerRadius = dp(26).toFloat()
                setStroke(dp(1), alpha(Color.WHITE, .16f))
            }
            elevation = dp(6).toFloat()
            clipToOutline = true
        }

        val glow = View(this).apply {
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(alpha(Color.WHITE, .13f))
            }
        }
        panel.addView(glow, FrameLayout.LayoutParams(dp(154), dp(154), Gravity.END or Gravity.CENTER_VERTICAL).apply {
            rightMargin = -dp(12)
        })

        val isCurrent = isToday && phase == Phase.LESSON
        val isUpcoming = isToday && phase in setOf(Phase.BREAK, Phase.BEFORE, Phase.NIGHT)
        val label = when {
            isCurrent -> "СЕЙЧАС ИДЁТ"
            isUpcoming -> "СЛЕДУЮЩИЙ УРОК"
            else -> "ПЕРВЫЙ УРОК ДНЯ"
        }
        val detail = if (isCurrent) "До конца · ${hhmm(lesson.end)}"
            else "Первый урок, до ${hhmm(lesson.end)}"
        val content = column().apply {
            addView(text(label, 10f, alpha(Color.WHITE, .84f), bold).apply {
                letterSpacing = .11f
            })
            addView(text(subject.name, 25f, Color.WHITE, this@MainActivity.display).apply {
                maxLines = 1
                ellipsize = TextUtils.TruncateAt.END
                letterSpacing = -.025f
                setShadowLayer(dp(3).toFloat(), 0f, dp(1).toFloat(), alpha(Color.BLACK, .16f))
            }, lp(top = 8))
            addView(text(detail, 13f, alpha(Color.WHITE, .88f), regular), lp(top = 7))
        }
        panel.addView(content, FrameLayout.LayoutParams(MP, WC, Gravity.CENTER_VERTICAL).apply {
            leftMargin = dp(20)
            rightMargin = dp(112)
            topMargin = dp(16)
            bottomMargin = dp(16)
        })

        val icon = ImageView(this).apply {
            setImageResource(subject.icon)
            setColorFilter(Color.WHITE)
            setPadding(dp(17), dp(17), dp(17), dp(17))
            background = GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                intArrayOf(Color.WHITE, iconColor, blendColors(iconColor, Color.BLACK, .34f))
            ).apply {
                cornerRadius = dp(21).toFloat()
                setStroke(dp(1), alpha(Color.WHITE, .34f))
            }
            elevation = dp(8).toFloat()
        }
        panel.addView(icon, FrameLayout.LayoutParams(dp(76), dp(76), Gravity.END or Gravity.CENTER_VERTICAL).apply {
            rightMargin = dp(20)
        })
        panel.pressable { editLesson(index) }
        return panel
    }

    private fun sheet(build: (LinearLayout, Dialog) -> Unit) {
        val dialog = Dialog(this)
        val body = column().apply {
            setPadding(dp(16), dp(20), dp(16), dp(24))
            background = round(CARD, 28)
        }
        building = 3
        build(body, dialog)
        dialog.setContentView(ScrollView(this).apply { addView(body, MP, WC) })
        dialog.window?.apply {
            setBackgroundDrawable(ColorDrawable(Color.TRANSPARENT))
            setGravity(Gravity.BOTTOM)
            setLayout(MP, WC)
            setWindowAnimations(android.R.style.Animation_InputMethod)
        }
        val count = tints[3].size
        dialog.setOnDismissListener { while (tints[3].size > 1 && tints[3].size >= count) tints[3].removeAt(tints[3].lastIndex) }
        dialog.show()
    }

    private fun field(value: String, hint: String, lines: Int = 1) = EditText(this).apply {
        setText(value)
        this.hint = hint
        setTextColor(Color.WHITE)
        setHintTextColor(DIM)
        textSize = 15f
        typeface = semi
        background = round(CHIP, 14)
        setPadding(dp(14), dp(13), dp(14), dp(13))
        inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_CAP_SENTENCES
        if (lines > 1) {
            inputType = inputType or InputType.TYPE_TEXT_FLAG_MULTI_LINE
            minLines = lines
            gravity = Gravity.TOP
        } else maxLines = 1
    }

    private fun editLesson(index: Int) {
        val lessons = Schedule.lessons(this, day)
        val old = lessons.getOrNull(index)
        val last = lessons.lastOrNull()
        var start = old?.start ?: minOf(last?.let { it.end + 10 } ?: (8 * 60 + 30), 23 * 60)
        var end = old?.end ?: minOf(start + 45, 23 * 60 + 59)

        sheet { body, dialog ->
            body.addView(text(if (old == null) "Новый урок" else "Урок ${index + 1}", 20f, face = display))
            val name = field(old?.subject.orEmpty(), "Предмет")
            body.addView(name, lp(top = 14))
            Subjects.all.chunked(3).forEach { group ->
                val line = row()
                group.forEachIndexed { i, s ->
                    val chip = text(s.short, 12f).apply {
                        gravity = Gravity.CENTER
                        maxLines = 1
                        ellipsize = TextUtils.TruncateAt.END
                        setPadding(dp(4), dp(10), dp(4), dp(10))
                        setTextColor(s.color)
                        background = round(alpha(s.color, .14f), 12)
                        pressable { name.setText(s.name) }
                    }
                    line.addView(chip, lp(0, WC, 1f, left = if (i == 0) 0 else 6))
                }
                repeat(3 - group.size) { line.addView(View(this), lp(0, 1, 1f, left = 6)) }
                body.addView(line, lp(top = 6))
            }
            val room = field(old?.room.orEmpty(), "Кабинет (необязательно)")
            body.addView(room, lp(top = 12))

            val times = row()
            fun timeButton(label: String, get: () -> Int, set: (Int) -> Unit): TextView {
                val v = text("", 15f).apply {
                    gravity = Gravity.CENTER
                    background = round(CHIP, 14)
                    setPadding(0, dp(14), 0, dp(14))
                }
                fun show() { v.text = "$label ${hhmm(get())}" }
                show()
                v.pressable {
                    TimePickerDialog(this, android.R.style.Theme_Material_Dialog_Alert, { _, h, m -> set(h * 60 + m); show() },
                        get() / 60, get() % 60, true).show()
                }
                return v
            }
            times.addView(timeButton("Начало", { start }) { start = it }, lp(0, WC, 1f))
            times.addView(timeButton("Конец", { end }) { end = it }, lp(0, WC, 1f, left = 8))
            body.addView(times, lp(top = 8))

            body.addView(bigButton("Сохранить") {
                val subject = name.text.toString().trim()
                val others = lessons.filterIndexed { i, _ -> i != index }
                when {
                    subject.isEmpty() -> toast("Впиши предмет")
                    end <= start -> toast("Конец должен быть позже начала")
                    others.any { start < it.end && end > it.start } -> toast("Время пересекается с другим уроком")
                    else -> {
                        Schedule.save(this, day, others + Lesson(subject, room.text.toString().trim(), start, end))
                        dialog.dismiss()
                        saved()
                    }
                }
            }, lp(top = 14))
            if (old != null) body.addView(text("Удалить урок", 14f, Color.rgb(0xFF, 0x6B, 0x6B), bold).apply {
                gravity = Gravity.CENTER
                setPadding(0, dp(16), 0, 0)
                pressable {
                    AlertDialog.Builder(this@MainActivity, android.R.style.Theme_Material_Dialog_Alert)
                        .setMessage("Удалить «${old.subject}»?")
                        .setPositiveButton("Удалить") { _, _ ->
                            Schedule.save(this@MainActivity, day, lessons.filterIndexed { i, _ -> i != index })
                            dialog.dismiss()
                            saved()
                            AlertDialog.Builder(this@MainActivity, android.R.style.Theme_Material_Dialog_Alert)
                                .setMessage("Урок удалён")
                                .setPositiveButton("Отменить") { _, _ ->
                                    Schedule.save(this@MainActivity, day, lessons)
                                    saved()
                                }
                                .setNegativeButton("Готово", null)
                                .show()
                        }
                        .setNegativeButton("Отмена", null)
                        .show()
                }
            })
        }
    }

    private fun quickTodayActions(index: Int, subject: String, room: String) {
        val date = LocalDate.now()
        AlertDialog.Builder(this, android.R.style.Theme_Material_Dialog_Alert)
            .setTitle(subject)
            .setItems(arrayOf("Отменить сегодня", "Заменить на сегодня", "Снять изменение")) { _, choice ->
                when (choice) {
                    0 -> {
                        DayOverrides.set(this, date, index, DayOverrides.Change(true, subject, room))
                        saved()
                    }
                    1 -> sheet { body, dialog ->
                        body.addView(text("Замена на сегодня", 20f, face = display))
                        val name = field(subject, "Предмет")
                        val cabinet = field(room, "Кабинет")
                        body.addView(name, lp(top = 12))
                        body.addView(cabinet, lp(top = 8))
                        body.addView(bigButton("Сохранить") {
                            if (name.text.toString().isBlank()) toast("Укажи предмет") else {
                                DayOverrides.set(this, date, index, DayOverrides.Change(false, name.text.toString().trim(), cabinet.text.toString().trim()))
                                dialog.dismiss()
                                saved()
                            }
                        }, lp(top = 14))
                    }
                    2 -> {
                        DayOverrides.set(this, date, index, null)
                        saved()
                    }
                }
            }.setNegativeButton("Закрыть", null).show()
    }

    private fun importTextSchedule() {
        AlertDialog.Builder(this, android.R.style.Theme_Material_Dialog_Alert)
            .setTitle("Выбери день")
            .setItems(Schedule.DAY_SHORT.take(6).toTypedArray()) { _, selectedDay ->
                sheet { body, dialog ->
                    body.addView(text("Импорт · ${Schedule.DAY_FULL[selectedDay]}", 20f, face = display))
                    body.addView(text("Пример: 1. Физика 201, 2. Алгебра каб 305", 12f, DIM, regular), lp(top = 8))
                    val input = field("", "Вставь список уроков", 7)
                    body.addView(input, lp(top = 12))
                    body.addView(bigButton("Импортировать") {
                        val entries = TextScheduleParser.parse(input.text.toString())
                        if (entries.isEmpty()) {
                            toast("Не удалось распознать уроки. Используй формат «1. Физика 201»")
                        } else {
                            val current = Schedule.lessons(this, selectedDay)
                            val bells = Schedule.parseBells(Schedule.prefs(this).getString("bells_day_$selectedDay", null)
                                ?: Schedule.commonBells(this))
                            val safeBells = bells.ifEmpty { current.map { Bell(it.start, it.end) } }
                            val imported = entries.mapNotNull { entry ->
                                val bell = safeBells.getOrNull(entry.number - 1) ?: current.getOrNull(entry.number - 1)?.let { Bell(it.start, it.end) }
                                bell?.let { Lesson(entry.subject, entry.room, it.start, it.end) }
                            }
                            if (imported.isEmpty()) toast("В настройках звонков нет времени для этих номеров") else {
                                Schedule.save(this, selectedDay, imported)
                                dialog.dismiss()
                                day = selectedDay
                                saved()
                                toast("Импортировано уроков: ${imported.size}")
                            }
                        }
                    }, lp(top = 14))
                }
            }.setNegativeButton("Отмена", null).show()
    }

    private fun applyWallpaperAccent() {
        if (Build.VERSION.SDK_INT < 27) {
            toast("Цвета обоев доступны начиная с Android 8.1")
            return
        }
        val colors = runCatching { getSystemService(WallpaperManager::class.java).getWallpaperColors(WallpaperManager.FLAG_SYSTEM) }.getOrNull()
        val picked = colors?.primaryColor?.toArgb()
        if (picked == null) {
            toast("Не удалось получить цвет обоев")
            return
        }
        change(look.copy(accent = picked, bySubject = false))
        toast("Акцентный цвет взят с обоев")
        rebuild()
    }

    private fun saved() {
        ScheduleWidgetProvider.updateAll(this)
        rebuild()
    }

    private fun toast(message: String) = Toast.makeText(this, message, Toast.LENGTH_LONG).show()

    // ---------- экран «Виджет» ----------

    private fun widgetPage(root: LinearLayout) {
        root.addView(title("Виджет"))
        val view = PreviewView(this)
        view.look = look
        view.mode = previewMode
        preview = view
        root.addView(view, lp(top = 14))
        root.addView(chips(listOf("2×2", "4×2", "4×4"), previewMode) { previewMode = it; view.mode = it }, lp(top = 12))
        root.addView(chips(listOf("Матовый", "Градиент", "Светлый"), look.style) { change(look.copy(style = it)) }, lp(top = 8))

        val box = card(16)
        box.addView(text("Цвет акцента", 16f, face = bold))
        val seek = SeekBar(this)
        lateinit var wheel: ColorWheel
        wheel = ColorWheel(this, { color, finished ->
            val now = SystemClock.uptimeMillis()
            val push = finished || now - lastWidgetPush > 150
            if (push) lastWidgetPush = now
            change(look.copy(accent = color, bySubject = false), push)
        }, { hexDialog { color -> wheel.color = color; seek.progress = (wheel.saturation * 100).toInt(); change(look.copy(accent = color, bySubject = false)) } })
        wheel.color = look.accent
        box.addView(wheel, lp(top = 6))
        box.addView(bigButton("Из обоев") { applyWallpaperAccent() }, lp(top = 8))
        box.addView(text("Насыщенность", 12f, DIM, regular), lp(top = 4))
        seek.max = 100
        seek.progress = (wheel.saturation * 100).toInt()
        seek.setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
            override fun onProgressChanged(bar: SeekBar, value: Int, fromUser: Boolean) {
                if (!fromUser) return
                wheel.saturation = value / 100f
                change(look.copy(accent = wheel.color, bySubject = false), false)
            }
            override fun onStartTrackingTouch(bar: SeekBar) {}
            override fun onStopTrackingTouch(bar: SeekBar) { ScheduleWidgetProvider.updateAll(this@MainActivity) }
        })
        tint {
            seek.thumb?.setTint(it)
            seek.progressDrawable?.setTint(it)
        }
        box.addView(seek, lp(top = 6))
        root.addView(box, lp(top = 12))
        root.addView(bigButton("Добавить на рабочий стол") { pinWidget() }, lp(top = 12))
    }

    private fun hexDialog(apply: (Int) -> Unit) {
        val input = field("#%06X".format(look.accent and 0xFFFFFF), "#8B7CFF")
        AlertDialog.Builder(this, android.R.style.Theme_Material_Dialog_Alert)
            .setTitle("Цвет HEX")
            .setView(input)
            .setPositiveButton("Готово") { _, _ ->
                val v = input.text.toString().trim().removePrefix("#")
                if (v.matches(Regex("[0-9a-fA-F]{6}"))) apply(Color.parseColor("#$v")) else toast("Нужно 6 символов, например 8B7CFF")
            }
            .setNegativeButton("Отмена", null)
            .show()
    }

    private fun pinWidget() {
        val manager = getSystemService(AppWidgetManager::class.java)
        val ok = manager.isRequestPinAppWidgetSupported &&
            manager.requestPinAppWidget(ComponentName(this, ScheduleWidgetProvider::class.java), null, null)
        if (!ok) toast("Добавь вручную: долгое нажатие на рабочем столе → Виджеты → Расписание")
    }

    // ---------- экран «Настройки» ----------

    private fun settingsPage(root: LinearLayout) {
        root.addView(title("Настройки"))

        root.addView(section("УВЕДОМЛЕНИЯ"), lp(top = 16))
        val notify = card()
        notify.addView(toggleItem("Напоминать об уроке", "Перед началом", Reminder.enabled(this)) { on ->
            Reminder.set(this, on, Reminder.minutes(this))
            if (on && Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1)
            }
        })
        notify.addView(item("За сколько минут", trailing = value("${Reminder.minutes(this)} мин ›")) {
            val options = intArrayOf(1, 2, 5, 10)
            AlertDialog.Builder(this, android.R.style.Theme_Material_Dialog_Alert)
                .setItems(options.map { "$it мин" }.toTypedArray()) { _, i ->
                    Reminder.set(this, Reminder.enabled(this), options[i])
                    rebuild()
                }.show()
        })
        root.addView(notify)

        root.addView(section("НА ВИДЖЕТЕ"), lp(top = 16))
        val widget = card()
        widget.addView(toggleItem("Кабинет", null, look.room) { change(look.copy(room = it)) })
        widget.addView(toggleItem("Время урока", null, look.time) { change(look.copy(time = it)) })
        widget.addView(toggleItem("Следующие уроки", null, look.next) { change(look.copy(next = it)) })
        widget.addView(toggleItem("Цвет по предмету", "Виджет меняет цвет сам", look.bySubject) { change(look.copy(bySubject = it)) })
        widget.addView(toggleItem("Фокус на завтра", "Показывать следующий учебный день и сборы", Schedule.prefs(this).getBoolean("focus_tomorrow", false)) {
            Schedule.prefs(this).edit().putBoolean("focus_tomorrow", it).apply()
            saved()
        })
        val vacationEnabled = Schedule.prefs(this).getBoolean("manual_vacation", false)
        widget.addView(toggleItem("Режим каникул", "Специальное оформление виджета на время каникул",
            vacationEnabled) { enabled ->
            Schedule.prefs(this).edit().putBoolean("manual_vacation", enabled).apply()
            saved()
        })
        if (vacationEnabled) {
            val selectedSeason = Schedule.prefs(this)
                .getInt("vacation_season", VacationSeason.SUMMER)
                .coerceIn(VacationSeason.SUMMER, VacationSeason.SPRING)
            widget.addView(text("ПЕРИОД КАНИКУЛ", 11f, DIM, bold).apply {
                letterSpacing = .08f
                setPadding(dp(10), dp(7), 0, 0)
            })
            widget.addView(vacationSeasonChips(selectedSeason) { season ->
                Schedule.prefs(this).edit().putInt("vacation_season", season).apply()
                saved()
            }, lp(top = 8, left = 2))
        }
        root.addView(widget)

        root.addView(section("РАСПИСАНИЕ"), lp(top = 16))
        val data = card()
        data.addView(item("Звонки", "Общее время уроков", value("›")) { editBells() })
        data.addView(item("Сохранить копию", "Расписание в файл", value("›")) {
            startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE)
                .setType("application/json").putExtra(Intent.EXTRA_TITLE, "raspisanie.json"), 10)
        })
        data.addView(item("Загрузить копию", "Расписание из файла", value("›")) {
            startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*"), 11)
        })
        data.addView(item("Вставить из текста", "Импортировать список уроков", value("›")) { importTextSchedule() })
        data.addView(toggleItem("Чередовать недели (А / Б)", "Отдельное расписание для каждой недели", AlternateWeeks.enabled(this)) {
            AlternateWeeks.setEnabled(this, it)
            saved()
        })
        val vacation = VacationDate.get(this)
        data.addView(item("Дата каникул", vacation?.let { "Начало: ${it.format(java.time.format.DateTimeFormatter.ofPattern("dd.MM.yyyy"))}" } ?: "Не задана", value("›")) {
            val current = vacation ?: LocalDate.now().plusDays(14)
            DatePickerDialog(this, { _, y, m, d ->
                VacationDate.set(this, LocalDate.of(y, m + 1, d))
                ScheduleWidgetProvider.updateAll(this)
                rebuild()
            }, current.year, current.monthValue - 1, current.dayOfMonth).show()
        })
        root.addView(data)

        root.addView(section("ЧТОБЫ ВИДЖЕТ НЕ ЗАСЫПАЛ (HYPEROS)"), lp(top = 16))
        val system = card()
        system.addView(item("Автозапуск", "Включи для «Расписание»", value("›")) { openAutostart() })
        val free = getSystemService(PowerManager::class.java).isIgnoringBatteryOptimizations(packageName)
        system.addView(item("Батарея без ограничений", if (free) "Уже включено" else "Выбери «Нет ограничений»", value("›")) { openDetails() })
        if (Build.VERSION.SDK_INT >= 31 && !getSystemService(AlarmManager::class.java).canScheduleExactAlarms()) {
            system.addView(item("Точные будильники", "Разреши, чтобы урок переключался вовремя", value("›")) {
                open(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:$packageName")))
            })
        }
        root.addView(system)

        root.addView(text("Сбросить оформление", 14f, DIM, bold).apply {
            gravity = Gravity.CENTER
            setPadding(0, dp(20), 0, dp(8))
            pressable { change(Look()); rebuild() }
        })
        root.addView(text("Версия 2.0", 12f, DIM, regular).apply { gravity = Gravity.CENTER })
    }

    private fun editBells() = sheet { body, dialog ->
        body.addView(text("Звонки", 20f, face = display))
        body.addView(text("Одна строка — один урок: 08:30-09:15. Заменит время во всех днях.", 12f, DIM, regular), lp(top = 8))
        val input = field(Schedule.commonBells(this), "08:30-09:15", 7)
        body.addView(input, lp(top = 12))
        body.addView(bigButton("Сохранить") {
            val raw = input.text.toString()
            val lines = raw.lines().count { it.isNotBlank() }
            val bells = Schedule.parseBells(raw)
            when {
                bells.isEmpty() || bells.size != lines -> toast("Проверь строки: формат 08:30-09:15")
                bells.zipWithNext().any { (a, b) -> b.start < a.end } -> toast("Уроки пересекаются")
                else -> {
                    Schedule.saveCommonBells(this, raw)
                    dialog.dismiss()
                    saved()
                }
            }
        }, lp(top = 14))
    }

    private fun open(intent: Intent): Boolean = runCatching { startActivity(intent) }.isSuccess

    private fun openDetails() {
        open(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
    }

    private fun openAutostart() {
        val miui = Intent().setComponent(ComponentName("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity"))
        if (!open(miui)) openDetails()
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(request: Int, result: Int, data: Intent?) {
        val uri = data?.data ?: return
        if (result != RESULT_OK) return
        runCatching {
            if (request == 10) {
                contentResolver.openOutputStream(uri, "wt")!!.use { it.write(Schedule.export(this).toByteArray()) }
                toast("Копия сохранена")
            } else if (request == 11) {
                Schedule.import(this, contentResolver.openInputStream(uri)!!.use { it.readBytes().decodeToString() })
                saved()
                toast("Расписание загружено")
            }
        }.onFailure { toast("Не получилось: это не файл расписания") }
    }
}
