package com.appguilherme.orva.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.widget.RemoteViews
import com.appguilherme.orva.R
import kotlin.math.min
import kotlin.math.roundToInt

/** Next activity, checklist pulse and planned time. */
class TodayWidgetProvider : OrvaWidgetProvider() {
    override val layoutRes = R.layout.orva_widget_today
    override val route = "today"
    override val darkSurface = true

    override fun bind(
        context: Context,
        views: RemoteViews,
        snapshot: WidgetSnapshot,
        widgetId: Int,
    ) {
        val today = snapshot.today
        views.text(R.id.widget_today_date, snapshot.dateLabel.uppercase())
        views.text(R.id.widget_today_phase, today.phaseLabel.uppercase())
        views.text(R.id.widget_today_headline, today.headline)
        views.text(R.id.widget_today_time, today.timeLabel)
        views.text(R.id.widget_today_detail, today.detail)
        views.text(R.id.widget_today_checklist, today.checklistLabel)
        views.text(
            R.id.widget_today_planned,
            "Planejado hoje · ${snapshot.progress.plannedLabel}",
        )
        views.visible(R.id.widget_today_time, today.timeLabel.isNotBlank())
        views.visible(R.id.widget_today_detail, today.detail.isNotBlank())
        val chip = snapshot.progression?.label.orEmpty()
        views.visible(R.id.widget_today_chama, chip.isNotBlank())
        if (chip.isNotBlank()) views.text(R.id.widget_today_chama, chip)
    }
}

/** Pending checklist items for today. */
class TasksWidgetProvider : OrvaWidgetProvider() {
    override val layoutRes = R.layout.orva_widget_tasks
    override val route = "tasks"
    override val darkSurface = false

    private val rows = intArrayOf(
        R.id.widget_task_row_1,
        R.id.widget_task_row_2,
        R.id.widget_task_row_3,
        R.id.widget_task_row_4,
    )
    private val titles = intArrayOf(
        R.id.widget_task_title_1,
        R.id.widget_task_title_2,
        R.id.widget_task_title_3,
        R.id.widget_task_title_4,
    )
    private val sources = intArrayOf(
        R.id.widget_task_source_1,
        R.id.widget_task_source_2,
        R.id.widget_task_source_3,
        R.id.widget_task_source_4,
    )

    override fun bind(
        context: Context,
        views: RemoteViews,
        snapshot: WidgetSnapshot,
        widgetId: Int,
    ) {
        val tasks = snapshot.tasks
        views.text(
            R.id.widget_tasks_summary,
            if (tasks.total == 0) {
                "Nenhuma tarefa para hoje"
            } else {
                "${tasks.completed} de ${tasks.total} concluídas"
            },
        )
        for (index in rows.indices) {
            val task = tasks.items.getOrNull(index)
            views.visible(rows[index], task != null)
            if (task != null) {
                views.text(titles[index], task.title)
                views.text(sources[index], task.source)
                views.visible(sources[index], task.source.isNotBlank())
            }
        }
        val empty = tasks.items.isEmpty()
        views.visible(R.id.widget_tasks_empty, empty)
        if (empty) {
            views.text(
                R.id.widget_tasks_empty,
                if (tasks.total > 0 && tasks.completed == tasks.total) {
                    "Tudo concluído por hoje."
                } else {
                    "Nada pendente agora."
                },
            )
        }
    }
}

/** Planned vs executed time and checklist completion. */
class ProgressWidgetProvider : OrvaWidgetProvider() {
    override val layoutRes = R.layout.orva_widget_progress
    override val route = "progress"
    override val darkSurface = false

    override fun bind(
        context: Context,
        views: RemoteViews,
        snapshot: WidgetSnapshot,
        widgetId: Int,
    ) {
        val progress = snapshot.progress
        views.text(
            R.id.widget_progress_coverage,
            progress.coveragePercent?.let { "$it%" } ?: "—",
        )
        views.progress(R.id.widget_progress_bar, progress.coveragePercent)
        views.text(R.id.widget_progress_planned, progress.plannedLabel)
        views.text(R.id.widget_progress_executed, progress.executedLabel)
        views.text(
            R.id.widget_progress_checklist,
            progress.checklistPercent?.let { "$it%" } ?: "—",
        )
        views.text(R.id.widget_progress_free, progress.freeLabel)
        views.text(R.id.widget_progress_conflicts, progress.conflictLabel)
        views.visible(R.id.widget_progress_conflicts, progress.conflictLabel.isNotBlank())
    }
}

/** Fixed Beto/Alfredo pair with weighted, evidence-only shares. */
class ComparisonWidgetProvider : OrvaWidgetProvider() {
    override val layoutRes = R.layout.orva_widget_comparison
    override val route = "comparison"
    override val darkSurface = false

    override fun bind(
        context: Context,
        views: RemoteViews,
        snapshot: WidgetSnapshot,
        widgetId: Int,
    ) {
        val comparison = snapshot.comparison
        views.text(R.id.widget_comparison_status, comparison.statusLabel)
        views.text(R.id.widget_comparison_alfredo_name, comparison.alfredoName)
        views.text(
            R.id.widget_comparison_alfredo_pct,
            comparison.alfredoPercent?.let { "$it%" } ?: "—",
        )
        views.progress(
            R.id.widget_comparison_alfredo_bar,
            comparison.alfredoPercent,
        )
        views.text(R.id.widget_comparison_beto_name, comparison.betoName)
        views.text(
            R.id.widget_comparison_beto_pct,
            comparison.betoPercent?.let { "$it%" } ?: "—",
        )
        views.progress(R.id.widget_comparison_beto_bar, comparison.betoPercent)
        views.text(R.id.widget_comparison_evidence, comparison.evidenceLabel)
    }
}

/** Active goals with their real progress. */
class GoalsWidgetProvider : OrvaWidgetProvider() {
    override val layoutRes = R.layout.orva_widget_goals
    override val route = "goals"
    override val darkSurface = false

    private val rows = intArrayOf(
        R.id.widget_goal_row_1,
        R.id.widget_goal_row_2,
        R.id.widget_goal_row_3,
    )
    private val titles = intArrayOf(
        R.id.widget_goal_title_1,
        R.id.widget_goal_title_2,
        R.id.widget_goal_title_3,
    )
    private val percents = intArrayOf(
        R.id.widget_goal_pct_1,
        R.id.widget_goal_pct_2,
        R.id.widget_goal_pct_3,
    )
    private val bars = intArrayOf(
        R.id.widget_goal_bar_1,
        R.id.widget_goal_bar_2,
        R.id.widget_goal_bar_3,
    )

    override fun bind(
        context: Context,
        views: RemoteViews,
        snapshot: WidgetSnapshot,
        widgetId: Int,
    ) {
        val goals = snapshot.goals
        views.text(R.id.widget_goals_summary, goals.summary)
        for (index in rows.indices) {
            val goal = goals.items.getOrNull(index)
            views.visible(rows[index], goal != null)
            if (goal != null) {
                views.text(titles[index], goal.title)
                views.text(percents[index], "${goal.percent}%")
                views.progress(bars[index], goal.percent)
            }
        }
        val empty = goals.items.isEmpty()
        views.visible(R.id.widget_goals_empty, empty)
        if (empty) views.text(R.id.widget_goals_empty, "Crie uma meta para acompanhar aqui.")
    }
}

/** Seven-day habit consistency with today's status. */
class HabitsWidgetProvider : OrvaWidgetProvider() {
    override val layoutRes = R.layout.orva_widget_habits
    override val route = "habits"
    override val darkSurface = false

    private val rows = intArrayOf(
        R.id.widget_habit_row_1,
        R.id.widget_habit_row_2,
        R.id.widget_habit_row_3,
        R.id.widget_habit_row_4,
    )
    private val names = intArrayOf(
        R.id.widget_habit_name_1,
        R.id.widget_habit_name_2,
        R.id.widget_habit_name_3,
        R.id.widget_habit_name_4,
    )
    private val statuses = intArrayOf(
        R.id.widget_habit_today_1,
        R.id.widget_habit_today_2,
        R.id.widget_habit_today_3,
        R.id.widget_habit_today_4,
    )
    private val percents = intArrayOf(
        R.id.widget_habit_pct_1,
        R.id.widget_habit_pct_2,
        R.id.widget_habit_pct_3,
        R.id.widget_habit_pct_4,
    )

    override fun bind(
        context: Context,
        views: RemoteViews,
        snapshot: WidgetSnapshot,
        widgetId: Int,
    ) {
        val habits = snapshot.habits
        views.text(R.id.widget_habits_percent, habits.percent?.let { "$it%" } ?: "—")
        views.text(R.id.widget_habits_summary, habits.summary)
        for (index in rows.indices) {
            val habit = habits.items.getOrNull(index)
            views.visible(rows[index], habit != null)
            if (habit != null) {
                views.text(names[index], habit.name)
                views.text(statuses[index], habit.todayLabel)
                views.text(
                    percents[index],
                    habit.consistencyPercent?.let { "$it%" } ?: "—",
                )
            }
        }
    }
}

/** Weekly study evidence. */
class StudyWidgetProvider : OrvaWidgetProvider() {
    override val layoutRes = R.layout.orva_widget_study
    override val route = "study"
    override val darkSurface = false

    override fun bind(
        context: Context,
        views: RemoteViews,
        snapshot: WidgetSnapshot,
        widgetId: Int,
    ) {
        val study = snapshot.study
        views.text(R.id.widget_study_minutes, study.minutesLabel)
        views.text(R.id.widget_study_sessions, study.sessionsLabel)
        views.text(R.id.widget_study_reviews, study.reviewsLabel)
        views.text(R.id.widget_study_days, study.daysLabel)
        views.text(R.id.widget_study_summary, study.summary)
    }
}

/** Today's routine as the Home "Seu Dia" shows it: planned vs executed,
 * 24h category ribbon, legend and today's timeline rows. */
class RoutineWidgetProvider : OrvaWidgetProvider() {
    override val layoutRes = R.layout.orva_widget_routine
    override val route = "agenda"
    override val darkSurface = true

    private val rows = intArrayOf(
        R.id.widget_routine_row_1,
        R.id.widget_routine_row_2,
        R.id.widget_routine_row_3,
        R.id.widget_routine_row_4,
    )
    private val times = intArrayOf(
        R.id.widget_routine_time_1,
        R.id.widget_routine_time_2,
        R.id.widget_routine_time_3,
        R.id.widget_routine_time_4,
    )
    private val dots = intArrayOf(
        R.id.widget_routine_dot_1,
        R.id.widget_routine_dot_2,
        R.id.widget_routine_dot_3,
        R.id.widget_routine_dot_4,
    )
    private val titles = intArrayOf(
        R.id.widget_routine_title_1,
        R.id.widget_routine_title_2,
        R.id.widget_routine_title_3,
        R.id.widget_routine_title_4,
    )
    private val subtitles = intArrayOf(
        R.id.widget_routine_subtitle_1,
        R.id.widget_routine_subtitle_2,
        R.id.widget_routine_subtitle_3,
        R.id.widget_routine_subtitle_4,
    )
    private val liveLabels = intArrayOf(
        R.id.widget_routine_live_1,
        R.id.widget_routine_live_2,
        R.id.widget_routine_live_3,
        R.id.widget_routine_live_4,
    )
    private val legendSlots = intArrayOf(
        R.id.widget_routine_legend_1,
        R.id.widget_routine_legend_2,
        R.id.widget_routine_legend_3,
        R.id.widget_routine_legend_4,
    )
    private val legendDots = intArrayOf(
        R.id.widget_routine_legend_dot_1,
        R.id.widget_routine_legend_dot_2,
        R.id.widget_routine_legend_dot_3,
        R.id.widget_routine_legend_dot_4,
    )
    private val legendNames = intArrayOf(
        R.id.widget_routine_legend_name_1,
        R.id.widget_routine_legend_name_2,
        R.id.widget_routine_legend_name_3,
        R.id.widget_routine_legend_name_4,
    )

    override fun bind(
        context: Context,
        views: RemoteViews,
        snapshot: WidgetSnapshot,
        widgetId: Int,
    ) {
        val routine = snapshot.routine
        val titleColor = context.getColor(R.color.orva_widget_dark_text)
        val secondaryColor = context.getColor(R.color.orva_widget_dark_secondary)
        views.text(R.id.widget_routine_date, snapshot.dateLabel.uppercase())

        val empty = routine.items.isEmpty()
        if (empty) {
            views.visible(R.id.widget_routine_metrics, false)
            views.visible(R.id.widget_routine_ribbon, false)
            views.visible(R.id.widget_routine_legend, false)
            views.visible(R.id.widget_routine_stats, false)
            for (row in rows) views.visible(row, false)
            views.visible(R.id.widget_routine_empty, true)
            views.text(
                R.id.widget_routine_empty,
                routine.summary.ifBlank { "Nenhum bloco de rotina para hoje." },
            )
            return
        }

        // Honor vertical resizing: fewer rows and less chrome in small heights.
        val options = AppWidgetManager.getInstance(context).getAppWidgetOptions(widgetId)
        val minHeight = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)
        val rowLimit = when {
            minHeight <= 0 || minHeight >= 200 -> 4
            minHeight >= 160 -> 3
            minHeight >= 120 -> 2
            else -> 1
        }
        val showChrome = rowLimit >= 4
        val showLegend = rowLimit >= 2

        views.visible(R.id.widget_routine_metrics, true)
        views.text(R.id.widget_routine_planned, snapshot.progress.plannedLabel)
        views.text(R.id.widget_routine_planned_detail, routine.plannedDetail)
        views.text(R.id.widget_routine_executed, snapshot.progress.executedLabel)
        views.text(R.id.widget_routine_executed_detail, routine.executedDetail)

        views.visible(R.id.widget_routine_ribbon, true)
        views.setImageViewBitmap(
            R.id.widget_routine_ribbon,
            buildRoutineRibbon(context, routine.segments, routine.nowMinute),
        )
        views.setContentDescription(
            R.id.widget_routine_ribbon,
            listOf(routine.plannedDetail, routine.statsLabel)
                .filter { it.isNotBlank() }
                .joinToString(". "),
        )

        views.visible(R.id.widget_routine_legend, showLegend && routine.legend.isNotEmpty())
        for (index in legendSlots.indices) {
            val entry = routine.legend.getOrNull(index)
            views.visible(legendSlots[index], showLegend && entry != null)
            if (entry != null && showLegend) {
                views.setTextColor(legendDots[index], opaque(entry.colorValue))
                views.text(legendNames[index], entry.name)
            }
        }

        views.visible(R.id.widget_routine_stats, showChrome && routine.statsLabel.isNotBlank())
        views.text(R.id.widget_routine_stats, routine.statsLabel)

        for (index in rows.indices) {
            val item = routine.items.getOrNull(index)?.takeIf { index < rowLimit }
            views.visible(rows[index], item != null)
            if (item != null) {
                val color = opaque(item.colorValue)
                views.text(times[index], item.timeLabel.substringBefore("–").trim())
                views.text(dots[index], if (item.isLive) "●" else "○")
                views.setTextColor(dots[index], color)
                views.text(titles[index], item.title)
                views.setTextColor(
                    titles[index],
                    when {
                        item.isLive -> color
                        item.isPast -> secondaryColor
                        else -> titleColor
                    },
                )
                views.text(subtitles[index], item.subtitle)
                views.setTextColor(subtitles[index], secondaryColor)
                views.visible(liveLabels[index], item.isLive)
                if (item.isLive) {
                    views.text(liveLabels[index], "agora")
                    views.setTextColor(liveLabels[index], color)
                }
            }
        }
        views.visible(R.id.widget_routine_empty, false)
    }
}

private fun opaque(rgb: Int): Int = 0xFF000000.toInt() or (rgb and 0xFFFFFF)

/** Draws the same 24h strip as the Home hero: planned segments in category
 * colors, a thin executed bar and a "now" marker. Rendering only; no domain
 * calculations happen here. */
private fun buildRoutineRibbon(
    context: Context,
    segments: List<WidgetSnapshot.RoutineSegment>,
    nowMinute: Int,
): Bitmap {
    val density = context.resources.displayMetrics.density
    val height = (10f * density).roundToInt().coerceAtLeast(12)
    val width = (320f * density).roundToInt().coerceIn(720, 1200)
    val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bitmap)
    val w = width.toFloat()
    val h = height.toFloat()
    val radius = h / 2f
    val paint = Paint(Paint.ANTI_ALIAS_FLAG)

    paint.color = Color.argb(0x1A, 0xFF, 0xFF, 0xFF)
    canvas.drawRoundRect(RectF(0f, 0f, w, h), radius, radius, paint)
    val clip = Path().apply {
        addRoundRect(RectF(0f, 0f, w, h), radius, radius, Path.Direction.CW)
    }
    canvas.save()
    canvas.clipPath(clip)

    for (segment in segments) {
        if (segment.isExecuted) continue
        val start = (segment.startMinute.coerceIn(0, 1440) / 1440f) * w
        val end = (segment.endMinute.coerceIn(0, 1440) / 1440f) * w
        val segmentWidth = end - start
        if (segmentWidth <= 0f) continue
        paint.color = opaque(segment.colorValue)
        val gap = if (segmentWidth > 4f * density) 1.5f * density else 0f
        val right = start + maxOf(segmentWidth - gap, min(2f * density, segmentWidth))
        val corner = min(3f * density, (right - start) / 2f)
        canvas.drawRoundRect(RectF(start, 0f, right, h), corner, corner, paint)
    }

    for (segment in segments) {
        if (!segment.isExecuted) continue
        val start = (segment.startMinute.coerceIn(0, 1440) / 1440f) * w
        val end = (segment.endMinute.coerceIn(0, 1440) / 1440f) * w
        if (end <= start) continue
        paint.color = Color.rgb(0xA8, 0xD5, 0xC8)
        val barHeight = min(h, maxOf(2f * density, h * 3f / 14f))
        canvas.drawRect(RectF(start, h - barHeight, maxOf(end, start + 1.5f * density), h), paint)
    }

    val nowX = (nowMinute.coerceIn(0, 1440) / 1440f) * w
    paint.color = Color.rgb(0xC9, 0x7B, 0x5A)
    val marker = 1.8f * density
    canvas.drawRect(RectF(nowX - marker / 2f, 0f, nowX + marker / 2f, h), paint)
    canvas.restore()
    return bitmap
}

/** Next planned blocks for today. */
class AgendaWidgetProvider : OrvaWidgetProvider() {
    override val layoutRes = R.layout.orva_widget_agenda
    override val route = "agenda"
    override val darkSurface = true

    private val rows = intArrayOf(
        R.id.widget_agenda_row_1,
        R.id.widget_agenda_row_2,
        R.id.widget_agenda_row_3,
    )
    private val times = intArrayOf(
        R.id.widget_agenda_time_1,
        R.id.widget_agenda_time_2,
        R.id.widget_agenda_time_3,
    )
    private val titles = intArrayOf(
        R.id.widget_agenda_title_1,
        R.id.widget_agenda_title_2,
        R.id.widget_agenda_title_3,
    )
    private val subtitles = intArrayOf(
        R.id.widget_agenda_subtitle_1,
        R.id.widget_agenda_subtitle_2,
        R.id.widget_agenda_subtitle_3,
    )

    override fun bind(
        context: Context,
        views: RemoteViews,
        snapshot: WidgetSnapshot,
        widgetId: Int,
    ) {
        val agenda = snapshot.agenda
        val liveColor = context.getColor(R.color.orva_widget_accent)
        val titleColor = context.getColor(R.color.orva_widget_dark_text)
        views.text(R.id.widget_agenda_summary, agenda.summary)
        for (index in rows.indices) {
            val item = agenda.items.getOrNull(index)
            views.visible(rows[index], item != null)
            if (item != null) {
                views.text(times[index], item.timeLabel)
                views.text(titles[index], item.title)
                views.setTextColor(titles[index], if (item.isLive) liveColor else titleColor)
                views.text(subtitles[index], item.subtitle)
            }
        }
        val empty = agenda.items.isEmpty()
        views.visible(R.id.widget_agenda_empty, empty)
        if (empty) {
            views.text(R.id.widget_agenda_empty, agenda.summary)
        }
    }
}
