package com.poco.schedulewidget

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.AlertDialog
import android.app.DatePickerDialog
import android.app.WallpaperManager
import android.app.Dialog
import android.app.TimePickerDialog
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
import android.graphics.drawable.ColorDrawable
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.InsetDrawable
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
import android.text.InputType
import android.text.TextUtils
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.WindowInsets
import android.view.animation.OvershootInterpolator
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

/** Выбранный дизайн: Apple или обычный. */
private var ios = true
private val BG get() = if (ios) Color.BLACK else Color.rgb(0x07, 0x08, 0x0B)
private val CARD get() = if (ios) Color.rgb(0x1C, 0x1C, 0x1E) else Color.rgb(0x13, 0x15, 0x1C)
private val CHIP get() = if (ios) Color.rgb(0x2C, 0x2C, 0x2E) else Color.rgb(0x1A, 0x1C, 0x25)
private val DIM get() = if (ios) Color.rgb(0x8E, 0x8E, 0x93) else Color.rgb(0x8A, 0x8F, 0xA3)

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
    private var week = 0
    private var animateCards = false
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
        ios = look.apple
        day = (LocalDate.now().dayOfWeek.value - 1).let { if (it > 5) 0 else it }
        week = Schedule.weekOf(this, dateOf(day))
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
        val page = saved?.getInt("page") ?: 0
        if (page != 0) pager.post { pager.go(page) }
    }

    override fun onSaveInstanceState(out: Bundle) {
        super.onSaveInstanceState(out)
        out.putInt("page", pager.page)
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

    private fun switchDesign(apple: Boolean) {
        if (apple == look.apple) return
        // Свой цвет не трогаем, меняем только стандартный.
        val accent = if (look.accent == Look.defaultAccent(look.apple)) Look.defaultAccent(apple) else look.accent
        change(look.copy(apple = apple, accent = accent))
        handler.post { recreate() }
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

    private fun card(padding: Int = if (ios) 0 else 6) = column().apply {
        background = round(CARD, if (ios) 14 else 24)
        clipToOutline = true
        setPadding(dp(padding), dp(padding), dp(padding), dp(padding))
        if (ios && padding == 0) {
            // Тонкие разделители с отступом слева, как в iOS.
            dividerDrawable = InsetDrawable(GradientDrawable().apply {
                setColor(Color.rgb(0x38, 0x38, 0x3A))
                setSize(0, 1)
            }, dp(16), 0, 0, 0)
            showDividers = LinearLayout.SHOW_DIVIDER_MIDDLE
        }
    }

    private fun title(value: String) = text(value, if (ios) 34f else 30f, face = display).apply { letterSpacing = -.022f }

    private fun section(value: String) = text(value, if (ios) 13f else 12f, DIM, if (ios) regular else bold).apply {
        if (!ios) letterSpacing = .08f
        setPadding(dp(if (ios) 16 else 8), 0, 0, dp(8))
    }

    private fun bigButton(value: String, onClick: () -> Unit) = text(value, if (ios) 17f else 15f, face = if (ios) semi else bold).apply {
        gravity = Gravity.CENTER
        setPadding(dp(12), dp(17), dp(12), dp(17))
        tint {
            background = round(it, if (ios) 14 else 18)
            setTextColor(on(it))
        }
        pressable(onClick)
    }

    private fun on(color: Int) = if (Color.luminance(color) > .5f) Color.BLACK else Color.WHITE

    private fun chips(labels: List<String>, selected: Int, radius: Int = 14, onSelect: (Int) -> Unit) = row().apply {
        var current = selected
        // Обычные переключатели выглядят как сегменты iOS, дни — как кружки календаря.
        val segmented = ios && radius != 16
        if (segmented) {
            background = round(CARD, 10)
            setPadding(dp(2), dp(2), dp(2), dp(2))
        }
        val views = labels.mapIndexed { i, label ->
            text(label, 13f, face = bold).apply {
                gravity = Gravity.CENTER
                maxLines = 1
                val py = dp(if (segmented) 8 else if (ios) 12 else 13)
                setPadding(0, py, 0, py)
            }.also { addView(it, lp(0, WC, 1f, left = if (i == 0 || segmented) 0 else 6)) }
        }
        tint { a ->
            views.forEachIndexed { i, v ->
                if (segmented) {
                    v.background = round(if (i == current) Color.rgb(0x63, 0x63, 0x66) else Color.TRANSPARENT, 8)
                    v.setTextColor(Color.WHITE)
                } else if (ios) {
                    v.background = round(if (i == current) a else Color.TRANSPARENT, 20)
                    v.setTextColor(if (i == current) on(a) else DIM)
                } else {
                    v.background = round(if (i == current) a else CHIP, radius)
                    v.setTextColor(if (i == current) on(a) else if (radius == 16) DIM else Color.WHITE)
                }
            }
        }
        val mine = tints[building].last()
        views.forEachIndexed { i, v -> v.pressable { current = i; mine(accent()); onSelect(i) } }
    }

    private fun item(title: String, sub: String? = null, trailing: View? = null, onClick: () -> Unit) = row().apply {
        minimumHeight = dp(if (ios) 52 else 56)
        val px = dp(if (ios) 16 else 10)
        val py = dp(if (ios) 10 else 8)
        setPadding(px, py, px, py)
        val texts = column()
        texts.addView(text(title, if (ios) 16f else 15f, face = if (ios) regular else semi))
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
        val alternating = Schedule.alternating(this)
        if (alternating) {
            root.addView(chips(listOf("Неделя А", "Неделя Б"), week) { week = it; animateCards = true; handler.post { rebuild() } }, lp(top = 14))
        }
        root.addView(chips(Schedule.DAY_SHORT.take(6), day, 16) {
            day = it
            if (Schedule.alternating(this)) week = Schedule.weekOf(this, dateOf(it))
            animateCards = true
            handler.post { rebuild() }
        }, lp(top = if (alternating) 8 else 14))

        val date = dateOf(day)
        // Разовые изменения есть только у сегодняшней даты своей недели.
        val isToday = date == LocalDate.now() && week == Schedule.weekOf(this, date)
        val lessons = if (isToday) Schedule.lessonsOn(this, date) else Schedule.lessons(this, day, week)
        val state = ScheduleWidgetProvider.state(this)
        val list = card()
        if (lessons.isEmpty()) {
            list.addView(text("Уроков нет", 15f, DIM).apply { gravity = Gravity.CENTER; setPadding(0, dp(28), 0, dp(28)) })
        }
        lessons.forEachIndexed { i, lesson ->
            val s = Subjects.find(lesson.subject)
            val line = row().apply {
                minimumHeight = dp(56)
                setPadding(dp(10), dp(8), dp(12), dp(8))
            }
            val icon = ImageView(this).apply {
                setImageResource(s.icon)
                setPadding(dp(4), dp(4), dp(4), dp(4))
                tint { background = round(alpha(if (look.bySubject) s.color else it, .18f), 13) }
            }
            line.addView(icon, lp(dp(40), dp(40)))
            val texts = column()
            texts.addView(text(lesson.subject, 15f).apply {
                maxLines = 1
                ellipsize = TextUtils.TruncateAt.END
                if (lesson.cancelled) paintFlags = paintFlags or Paint.STRIKE_THRU_TEXT_FLAG
            })
            val changed = isToday && Schedule.changed(this, date, lesson.start)
            val sub = "${hhmm(lesson.start)}–${hhmm(lesson.end)}" + (if (lesson.room.isBlank()) "" else " · каб. ${lesson.room}") +
                (if (lesson.cancelled) " · отменён" else if (changed) " · замена" else "")
            texts.addView(text(sub, 12f, DIM, regular), lp(top = 4))
            line.addView(texts, lp(0, WC, 1f, left = 12))
            line.addView(value("${i + 1}"))
            val current = state.phase == Phase.LESSON && isToday && state.current == i
            // Фон непрозрачный, чтобы кнопки свайпа не просвечивали.
            val corner = if (ios) 0 else 18
            line.background = round(CARD, corner)
            if (current) tint { line.background = round(mix(it, CARD, if (ios) .18f else .2f), corner) }
            if (lesson.cancelled) { texts.alpha = .45f; icon.alpha = .45f }
            val view: View = if (isToday) {
                val actions = row()
                fun action(label: String, color: Int, onClick: () -> Unit) {
                    val b = text(label, 12f, color, bold).apply {
                        gravity = Gravity.CENTER
                        background = if (ios) round(mix(color, CARD, .22f), 0) else round(alpha(color, .16f), 14)
                        setOnClickListener { onClick() }
                    }
                    actions.addView(b, lp(dp(92), MP, left = if (ios) 0 else 6))
                }
                action(if (lesson.cancelled) "Вернуть" else "Отменить\nсегодня", Color.rgb(0xFF, 0x6B, 0x4A)) {
                    Schedule.setCancelled(this, date, lesson.start, !lesson.cancelled)
                    handler.post { saved() }
                }
                if (changed && !lesson.cancelled) action("Как было", DIM) {
                    Schedule.restore(this, date, lesson.start)
                    handler.post { saved() }
                } else action("Заменить", Color.rgb(0x6E, 0xC6, 0xFF)) { replaceLesson(date, lesson) }
                SwipeRow(this, line, actions) { editLesson(i) }
            } else line.apply { pressable { editLesson(i) } }
            if (animateCards) {
                view.alpha = 0f
                view.translationY = dp(28).toFloat()
                view.animate().alpha(1f).translationY(0f).setStartDelay(i * 35L).setDuration(360)
                    .setInterpolator(OvershootInterpolator(1.4f)).start()
            }
            list.addView(view)
        }
        root.addView(list, lp(top = 12))
        root.addView(bigButton("+ Добавить урок") { editLesson(-1) }, lp(top = 12))
        if (isToday && lessons.isNotEmpty()) root.addView(text("Свайп по уроку влево — отмена или замена на сегодня", 12f, DIM, regular)
            .apply { gravity = Gravity.CENTER }, lp(top = 10))
        animateCards = false
    }

    /** Ближайшая дата выбранного дня недели (сегодня или вперёд). */
    private fun dateOf(d: Int): LocalDate {
        val now = LocalDate.now()
        return now.plusDays(((d - (now.dayOfWeek.value - 1) + 7) % 7).toLong())
    }

    private fun mix(a: Int, b: Int, t: Float) = Color.rgb(
        (Color.red(a) * t + Color.red(b) * (1 - t)).toInt(),
        (Color.green(a) * t + Color.green(b) * (1 - t)).toInt(),
        (Color.blue(a) * t + Color.blue(b) * (1 - t)).toInt()
    )

    private fun replaceLesson(date: LocalDate, lesson: Lesson) = sheet { body, dialog ->
        body.addView(text("Замена только на сегодня", 20f, face = display))
        val name = field(lesson.subject, "Предмет")
        val room = field(lesson.room, "Кабинет (необязательно)")
        body.addView(name, lp(top = 14))
        body.addView(room, lp(top = 8))
        body.addView(bigButton("Заменить") {
            val subject = name.text.toString().trim()
            if (subject.isEmpty()) toast("Впиши предмет") else {
                Schedule.setReplacement(this, date, lesson.start, subject, room.text.toString().trim())
                dialog.dismiss()
                saved()
            }
        }, lp(top = 14))
    }

    private fun sheet(build: (LinearLayout, Dialog) -> Unit) {
        val dialog = Dialog(this)
        val body = column().apply {
            setPadding(dp(16), dp(20), dp(16), dp(24))
            background = round(CARD, 28)
        }
        building = 3
        val before = tints[3].size
        build(body, dialog)
        dialog.setContentView(ScrollView(this).apply { addView(body, MP, WC) })
        dialog.window?.apply {
            setBackgroundDrawable(ColorDrawable(Color.TRANSPARENT))
            setGravity(Gravity.BOTTOM)
            setLayout(MP, WC)
            setWindowAnimations(android.R.style.Animation_InputMethod)
        }
        dialog.setOnDismissListener { while (tints[3].size > before) tints[3].removeAt(tints[3].lastIndex) }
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
        val lessons = Schedule.lessons(this, day, week)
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
                        Schedule.save(this, day, others + Lesson(subject, room.text.toString().trim(), start, end), week)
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
                            Schedule.save(this@MainActivity, day, lessons.filterIndexed { i, _ -> i != index }, week)
                            dialog.dismiss()
                            saved()
                        }
                        .setNegativeButton("Отмена", null)
                        .show()
                }
            })
        }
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
        box.addView(text("Из обоев", 13f, face = bold).apply {
            gravity = Gravity.CENTER
            background = round(CHIP, 14)
            setPadding(dp(16), dp(11), dp(16), dp(11))
            pressable {
                val color = wallpaperColor()
                if (color == null) toast("Телефон не отдаёт цвет обоев") else {
                    wheel.color = color
                    seek.progress = (wheel.saturation * 100).toInt()
                    change(look.copy(accent = color, bySubject = false))
                }
            }
        }, lp(WC, WC, top = 4).apply { gravity = Gravity.CENTER_HORIZONTAL })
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

    private fun wallpaperColor(): Int? {
        if (Build.VERSION.SDK_INT < 27) return null
        val colors = runCatching { WallpaperManager.getInstance(this).getWallpaperColors(WallpaperManager.FLAG_SYSTEM) }.getOrNull()
            ?: return null
        val hsv = FloatArray(3)
        Color.colorToHSV(colors.primaryColor.toArgb(), hsv)
        // Слишком тёмный или бледный цвет на тёмном фоне не читается.
        if (hsv[1] > .08f) hsv[1] = hsv[1].coerceIn(.4f, .75f)
        hsv[2] = hsv[2].coerceAtLeast(.85f)
        return Color.HSVToColor(hsv)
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

        root.addView(section("ДИЗАЙН"), lp(top = 16))
        root.addView(chips(listOf("Apple", "Обычный"), if (look.apple) 0 else 1) { switchDesign(it == 0) })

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
        root.addView(widget)

        root.addView(section("РАСПИСАНИЕ"), lp(top = 16))
        val data = card()
        data.addView(item("Звонки", "Общее время уроков", value("›")) { editBells() })
        data.addView(item("Вставить из текста", "Расписание из чата", value("›")) { importText() })
        data.addView(toggleItem("Чередовать недели (А / Б)", "Переключаются по понедельникам", Schedule.alternating(this)) { on ->
            Schedule.setAlternating(this, on)
            week = Schedule.weekOf(this, dateOf(day))
            handler.post { saved() }
        })
        val holiday = Schedule.prefs(this).getLong("v2_holiday", -1)
        val holidayText = if (holiday < 0) "Не задана" else LocalDate.ofEpochDay(holiday).let { "%02d.%02d.%d".format(it.dayOfMonth, it.monthValue, it.year) }
        data.addView(item("Дата каникул", "За неделю виджет начнёт отсчёт", value("$holidayText ›")) { pickHoliday() })
        data.addView(item("Сохранить копию", "Расписание в файл", value("›")) {
            startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE)
                .setType("application/json").putExtra(Intent.EXTRA_TITLE, "raspisanie.json"), 10)
        })
        data.addView(item("Загрузить копию", "Расписание из файла", value("›")) {
            startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*"), 11)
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
            pressable { change(Look(accent = Look.defaultAccent(look.apple), apple = look.apple)); rebuild() }
        })
        root.addView(text("Версия 2.3", 12f, DIM, regular).apply { gravity = Gravity.CENTER })
    }

    private fun pickHoliday() {
        val old = Schedule.prefs(this).getLong("v2_holiday", -1)
        val start = if (old < 0) LocalDate.now() else LocalDate.ofEpochDay(old)
        val dialog = DatePickerDialog(this, android.R.style.Theme_Material_Dialog_Alert, { _, y, m, d ->
            Schedule.prefs(this).edit().putLong("v2_holiday", LocalDate.of(y, m + 1, d).toEpochDay()).apply()
            saved()
        }, start.year, start.monthValue - 1, start.dayOfMonth)
        dialog.setButton(AlertDialog.BUTTON_NEUTRAL, "Убрать") { _, _ ->
            Schedule.prefs(this).edit().remove("v2_holiday").apply()
            saved()
        }
        dialog.show()
    }

    private fun importText() = sheet { body, dialog ->
        var target = day
        var targetWeek = week
        body.addView(text("Вставить из текста", 20f, face = display))
        if (Schedule.alternating(this)) body.addView(chips(listOf("Неделя А", "Неделя Б"), targetWeek) { targetWeek = it }, lp(top = 12))
        body.addView(chips(Schedule.DAY_SHORT.take(6), target, 16) { target = it }, lp(top = 10))
        val input = field("", "1. Физика 201, 2. Алгебра каб 305", 6)
        body.addView(input, lp(top = 10))
        body.addView(text("Уроки выбранного дня будут заменены. Время — из «Звонков».", 12f, DIM, regular), lp(top = 8))
        body.addView(bigButton("Добавить") {
            val items = TextImport.parse(input.text.toString())
            if (items.isEmpty()) toast("Не нашёл уроков. Пример: 1. Физика 201") else {
                val bells = Schedule.parseBells(Schedule.commonBells(this)).ifEmpty { Schedule.parseBells(Schedule.DEFAULT_BELLS) }
                val preview = items.joinToString("\n") { "${it.number}. ${it.subject}" + if (it.room.isBlank()) "" else " · ${it.room}" }
                AlertDialog.Builder(this, android.R.style.Theme_Material_Dialog_Alert)
                    .setTitle("${Schedule.DAY_FULL[target]}: всё верно?")
                    .setMessage(preview)
                    .setPositiveButton("Сохранить") { _, _ ->
                        Schedule.save(this, target, TextImport.toLessons(items, bells), targetWeek)
                        day = target
                        week = targetWeek
                        dialog.dismiss()
                        saved()
                    }
                    .setNegativeButton("Исправить", null)
                    .show()
            }
        }, lp(top = 14))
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
