package com.poco.schedulewidget

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.util.SizeF
import android.util.TypedValue
import android.widget.RemoteViews
import java.time.LocalDateTime
import java.time.ZoneId

class ScheduleWidgetProvider : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_EVENT) Reminder.check(context)
        // Любое наше событие: перерисовать и запланировать следующее.
        updateAll(context)
    }

    override fun onAppWidgetOptionsChanged(c: Context, m: AppWidgetManager, id: Int, options: Bundle?) = updateAll(c)

    companion object {
        const val ACTION_TICK = "com.poco.schedulewidget.TICK"
        const val ACTION_EVENT = "com.poco.schedulewidget.EVENT"

        fun state(c: Context, now: LocalDateTime = LocalDateTime.now()): State {
            val today = now.dayOfWeek.value - 1
            val preferences = Schedule.prefs(c)
            if (preferences.getBoolean("manual_vacation", false)) {
                val lessons = if (today in 0..5) DayOverrides.apply(c, now.toLocalDate(), Schedule.lessons(c, today))
                    else Schedule.lessons(c, today)
                val season = preferences.getInt("vacation_season", VacationSeason.SUMMER)
                    .coerceIn(VacationSeason.SUMMER, VacationSeason.SPRING)
                return State(
                    phase = Phase.DAYOFF,
                    day = today,
                    lessons = lessons,
                    current = 0,
                    left = null,
                    manualVacation = true,
                    vacationSeason = season
                )
            }
            val week = Schedule.week(c).toMutableList()
            if (today in 0..5) week[today] = DayOverrides.apply(c, now.toLocalDate(), week[today])
            if (today in 0..4 && Schedule.prefs(c).getBoolean("focus_tomorrow", false)) {
                for (offset in 1..7) {
                    val date = now.toLocalDate().plusDays(offset.toLong())
                    val day = date.dayOfWeek.value - 1
                    val lessons = DayOverrides.apply(c, date, Schedule.lessonsForDate(c, date))
                    val first = lessons.firstOrNull { !it.subject.startsWith("✕ ") } ?: continue
                    val start = date.atStartOfDay().plusMinutes(first.start.toLong())
                    val left = java.time.Duration.between(now, start).seconds.coerceAtLeast(0)
                    return State(Phase.NIGHT, day, lessons, lessons.indexOf(first), left, true)
                }
            }
            return Resolver.resolve(week, today, now.toLocalTime().toSecondOfDay())
        }

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, ScheduleWidgetProvider::class.java))
            val state = state(context)
            val look = Look.load(context)
            ids.forEach { id ->
                val options = manager.getAppWidgetOptions(id)
                manager.updateAppWidget(id, views(context, options, state, look))
            }
            plan(context, state, ids.isNotEmpty())
        }

        private fun views(c: Context, o: Bundle, state: State, look: Look): RemoteViews {
            val minW = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 340)
            val maxW = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, minW)
            val minH = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 170)
            val maxH = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, minH)
            if (Build.VERSION.SDK_INT >= 31) {
                @Suppress("DEPRECATION")
                val sizes = o.getParcelableArrayList<SizeF>(AppWidgetManager.OPTION_APPWIDGET_SIZES)
                    .orEmpty().distinct()
                if (sizes.size > 1) return RemoteViews(sizes.associateWith { build(c, state, look, it.width, it.height) })
                sizes.firstOrNull()?.let { return build(c, state, look, it.width, it.height) }
            }
            // Старый способ: портрет = minWidth × maxHeight.
            val landscape = c.resources.configuration.orientation == 2
            val w = if (landscape) maxW else minW
            val h = if (landscape) minH else maxH
            return build(c, state, look, w.toFloat(), h.toFloat())
        }

        fun build(c: Context, state: State, look: Look, w: Float, h: Float): RemoteViews {
            val width = w.coerceAtLeast(100f)
            val height = h.coerceAtLeast(90f)
            val density = c.resources.displayMetrics.density
            val painted = WidgetPainter(c).paint(state, look, width, height, density, drawTimer = false)
            val v = RemoteViews(c.packageName, R.layout.widget)
            v.setImageViewBitmap(R.id.canvas, painted.bitmap)
            val t = painted.timer
            val left = state.left
            if (t != null && (left != null || state.manualVacation)) {
                v.setViewVisibility(R.id.timer_box, android.view.View.VISIBLE)
                v.setViewPadding(R.id.timer_box, (t.x * density).toInt(), (t.top * density).toInt(), 0, 0)
                v.setTextViewTextSize(R.id.timer, TypedValue.COMPLEX_UNIT_DIP, t.size)
                v.setTextColor(R.id.timer, t.color)
                if (state.manualVacation) {
                    v.setChronometer(R.id.timer, SystemClock.elapsedRealtime(), null, false)
                    v.setTextViewText(R.id.timer, "Каникулы!")
                } else {
                    v.setChronometer(R.id.timer, SystemClock.elapsedRealtime() + left!! * 1000, null, true)
                    v.setChronometerCountDown(R.id.timer, true)
                }
            } else {
                v.setViewVisibility(R.id.timer_box, android.view.View.GONE)
            }
            val open = PendingIntent.getActivity(c, 0, Intent(c, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
            v.setOnClickPendingIntent(R.id.root, open)
            return v
        }

        private fun pending(c: Context, action: String, code: Int) = PendingIntent.getBroadcast(
            c, code, Intent(c, ScheduleWidgetProvider::class.java).setAction(action),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        /** EVENT будит телефон на границах уроков и напоминаниях; TICK двигает прогресс раз в минуту без пробуждения. */
        private fun plan(c: Context, state: State, hasWidgets: Boolean) {
            val am = c.getSystemService(AlarmManager::class.java)
            val tick = pending(c, ACTION_TICK, 1)
            val event = pending(c, ACTION_EVENT, 2)
            am.cancel(tick)
            am.cancel(event)
            val notify = Reminder.enabled(c) && !state.manualVacation
            if (!hasWidgets && !notify) return
            if (state.manualVacation) return

            val now = LocalDateTime.now()
            val zone = ZoneId.systemDefault()
            val times = mutableListOf(now.toLocalDate().plusDays(1).atStartOfDay())
            if (now.hour < 5) times.add(now.toLocalDate().atTime(5, 0))
            val dayIndex = now.dayOfWeek.value - 1
            val today = DayOverrides.apply(c, now.toLocalDate(), Schedule.lessons(c, dayIndex)).filterNot { it.subject.startsWith("✕ ") }
            val before = Reminder.minutes(c)
            today.forEach { l ->
                val points = mutableListOf(l.start, l.end)
                if (notify) points.add(l.start - before)
                points.filter { it >= 0 }.forEach { times.add(now.toLocalDate().atStartOfDay().plusMinutes(it.toLong())) }
            }
            val next = times.filter { it.isAfter(now) }.minOrNull() ?: return
            set(am, AlarmManager.RTC_WAKEUP, next.atZone(zone).toInstant().toEpochMilli() + 200, event)

            if (hasWidgets && (state.phase == Phase.LESSON || state.phase == Phase.BREAK)) {
                set(am, AlarmManager.RTC, (System.currentTimeMillis() / 60_000 + 1) * 60_000 + 300, tick)
            }
        }

        private fun set(am: AlarmManager, type: Int, at: Long, pi: PendingIntent) {
            val exact = Build.VERSION.SDK_INT < 31 || am.canScheduleExactAlarms()
            if (exact) am.setExactAndAllowWhileIdle(type, at, pi) else am.setAndAllowWhileIdle(type, at, pi)
        }
    }
}

object Reminder {
    fun enabled(c: Context) = Schedule.prefs(c).getBoolean("v2_notify", false)
    fun minutes(c: Context) = Schedule.prefs(c).getInt("v2_notify_min", 2)

    fun set(c: Context, on: Boolean, min: Int) {
        Schedule.prefs(c).edit().putBoolean("v2_notify", on).putInt("v2_notify_min", min).apply()
        ScheduleWidgetProvider.updateAll(c)
    }

    fun check(c: Context) {
        if (!enabled(c) || Schedule.prefs(c).getBoolean("manual_vacation", false)) return
        val now = LocalDateTime.now()
        val minute = now.hour * 60 + now.minute
        val dayIndex = now.dayOfWeek.value - 1
        val lesson = DayOverrides.apply(c, now.toLocalDate(), Schedule.lessons(c, dayIndex))
            .filterNot { it.subject.startsWith("✕ ") }
            .firstOrNull { minute >= it.start - minutes(c) && minute < it.start } ?: return
        val key = "${now.toLocalDate()}/${lesson.start}"
        if (Schedule.prefs(c).getString("v2_notified", null) == key) return
        Schedule.prefs(c).edit().putString("v2_notified", key).apply()

        val nm = c.getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(NotificationChannel("lessons", "Напоминания об уроках", NotificationManager.IMPORTANCE_HIGH))
        val left = lesson.start - minute
        val text = listOfNotNull(
            lesson.room.takeIf { it.isNotBlank() }?.let { "Кабинет $it" },
            "начало в ${hhmm(lesson.start)}, осталось $left мин"
        ).joinToString(" · ")
        val open = PendingIntent.getActivity(c, 0, Intent(c, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
        nm.notify(1, Notification.Builder(c, "lessons")
            .setSmallIcon(R.drawable.ic_notify)
            .setContentTitle("Скоро урок: ${lesson.subject}")
            .setContentText(text)
            .setContentIntent(open)
            .setAutoCancel(true)
            .build())
    }
}
