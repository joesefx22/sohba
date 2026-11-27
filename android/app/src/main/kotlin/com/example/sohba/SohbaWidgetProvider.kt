package com.example.sohba

import android.appwidget.AppWidgetManager
import android.content.Context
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
            val views = RemoteViews(context.packageName, R.layout.sohba_widget).apply {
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
                    val color = when (widgetData.getString("dot_$key", "pending")) {
                        "mosque" -> "#146C43"
                        "congregation" -> "#209E87"
                        "individual" -> "#D99B26"
                        "missed" -> "#B84A5E"
                        else -> "#CBD5CE"
                    }
                    setInt(viewId, "setColorFilter", Color.parseColor(color))
                }
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}