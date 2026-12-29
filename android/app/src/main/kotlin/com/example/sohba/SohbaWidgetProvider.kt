package com.example.sohba

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Color
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class SohbaWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val launchPendingIntent = PendingIntent.getActivity(
                context,
                widgetId,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val views = RemoteViews(context.packageName, R.layout.sohba_widget).apply {
                setOnClickPendingIntent(R.id.widget_root, launchPendingIntent)

                setTextViewText(
                    R.id.tv_prayer_label,
                    widgetData.getString("next_prayer_label", "الصلاة القادمة")
                )
                setTextViewText(
                    R.id.tv_prayer_name,
                    widgetData.getString("next_prayer_name", "الفجر")
                )
                setTextViewText(
                    R.id.tv_prayer_time,
                    widgetData.getString("next_prayer_time", "--:--")
                )
                setTextViewText(
                    R.id.tv_remaining,
                    widgetData.getString("next_prayer_remaining", "")
                )

                val prayers = listOf(
                    "fajr" to R.id.dot_fajr,
                    "dhuhr" to R.id.dot_dhuhr,
                    "asr" to R.id.dot_asr,
                    "maghrib" to R.id.dot_maghrib,
                    "isha" to R.id.dot_isha
                )
                for ((key, viewId) in prayers) {
                    // Aligned with SohbaPalette.dark semantic prayer tokens
                    val color = when (widgetData.getString("dot_$key", "upcoming")) {
                        "mosque" -> "#1E9B6B"       // SohbaPalette.dark.mosque
                        "congregation" -> "#2CB5A0" // SohbaPalette.dark.congregation
                        "individual" -> "#E5A93C"   // SohbaPalette.dark.individual
                        "qada" -> "#5FA8C9"         // SohbaPalette.dark.qada
                        "missed" -> "#D96B6B"       // SohbaPalette.dark.missed
                        "pending" -> "#D8B65A"      // SohbaPalette.dark.gold (awaiting record)
                        else -> "#839C93"           // SohbaPalette.dark.upcoming
                    }
                    setInt(viewId, "setColorFilter", Color.parseColor(color))
                }
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}