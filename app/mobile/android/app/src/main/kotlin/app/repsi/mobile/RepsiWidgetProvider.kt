package app.repsi.mobile

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Home screen widget: today's steps against the goal, streak, water and today's planned workout.
 * The app writes the numbers (lib/core/widget/home_widget_sync.dart); tapping opens REPSI.
 */
class RepsiWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val steps = widgetData.getString("steps", null)
        val goal = widgetData.getString("step_goal", null)
        val streak = widgetData.getString("streak", null)
        val water = widgetData.getString("water", null)
        val note = widgetData.getString("note", null)
        val progress = widgetData.getInt("step_percent", 0)

        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.repsi_widget).apply {
                setTextViewText(R.id.widget_steps, steps ?: "—")
                setTextViewText(R.id.widget_goal, if (goal != null) "of $goal steps" else "Open REPSI to sync")
                setProgressBar(R.id.widget_progress, 100, progress.coerceIn(0, 100), false)
                setTextViewText(R.id.widget_streak, streak ?: "0")
                setTextViewText(R.id.widget_water, water ?: "0 ml")
                setTextViewText(R.id.widget_note, note ?: "")
                setOnClickPendingIntent(
                    R.id.widget_root,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
                )
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
