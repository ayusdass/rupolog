package com.ayus.rupolog

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.res.Configuration
import android.os.Build
import android.view.View
import android.widget.RemoteViews

/** A tap on a widget's button or an app icon shortcut, with what to add as [ASKED]: out, in, lent or any. */
const val ADD = "com.ayus.rupolog.ADD"
const val ASKED = "asked"

/**
 * The Home Screen widgets. They show the texts the app last gave them, see
 * lib/home_widgets.dart, and know nothing else about the records.
 */
abstract class Widget(private val layout: Int) : AppWidgetProvider() {
    internal abstract fun draw(w: Drawing)

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val w = Drawing(context, RemoteViews(context.packageName, layout), facts(context))
        w.views.setOnClickPendingIntent(android.R.id.background, w.open(null))
        draw(w)
        manager.updateAppWidget(ids, w.views)
    }

    companion object {
        private val all = listOf(QuickAdd(), ThisMonth(), Owed())
        private fun facts(context: Context) = context.getSharedPreferences("widgets", Context.MODE_PRIVATE)

        /** Keeps the texts, also for after a restart, and draws every widget again. */
        fun show(context: Context, texts: Map<String, Any>) {
            val kept = facts(context).edit().clear()
            texts.forEach { (name, value) -> if (value is Int) kept.putInt(name, value) else kept.putString(name, "$value") }
            kept.commit()
            val manager = AppWidgetManager.getInstance(context) ?: return
            for (widget in all) {
                val ids = manager.getAppWidgetIds(ComponentName(context, widget.javaClass))
                if (ids.isNotEmpty()) widget.onUpdate(context, manager, ids)
            }
        }
    }
}

class QuickAdd : Widget(R.layout.widget_add) {
    override fun draw(w: Drawing) {
        w.back(android.R.id.background, R.drawable.w_card_light, R.drawable.w_card_dark, R.drawable.w_card)
        w.back(R.id.received, R.drawable.w_button_light, R.drawable.w_button_dark, R.drawable.w_button)
        w.ink(R.id.received_text, TEAL, WHITE)
        w.ink(R.id.received_icon, TEAL, WHITE, "setColorFilter")
        w.views.setOnClickPendingIntent(R.id.expense, w.open("out"))
        w.views.setOnClickPendingIntent(R.id.received, w.open("in"))
    }
}

class ThisMonth : Widget(R.layout.widget_month) {
    override fun draw(w: Drawing) {
        w.back(android.R.id.background, R.drawable.w_card_light, R.drawable.w_month_dark, R.drawable.w_month)
        w.text(R.id.month, "month", "Rupolog", QUIET, ON_EMERALD)
        w.text(R.id.spent, "spent", "Open the app", INK, WHITE)
        w.text(R.id.left, "left", "", QUIET, ON_EMERALD)
        val part = w.facts.getInt("part", -1)
        w.views.setViewVisibility(R.id.bar, if (part < 0) View.GONE else View.VISIBLE)
        w.back(R.id.bar, R.drawable.w_track_light, R.drawable.w_track_dark, R.drawable.w_track)
        w.back(R.id.bar, R.drawable.w_fill_light, R.drawable.w_fill_dark, R.drawable.w_fill, "setImageResource")
        w.views.setInt(R.id.bar, "setImageLevel", maxOf(part, 0))
        w.views.setOnClickPendingIntent(R.id.plus, w.open("any"))
    }
}

class Owed : Widget(R.layout.widget_owed) {
    override fun draw(w: Drawing) {
        w.back(android.R.id.background, R.drawable.w_card_light, R.drawable.w_card_dark, R.drawable.w_card)
        w.back(R.id.line, R.drawable.w_track_light, R.drawable.w_track_dark, R.drawable.w_track)
        w.ink(R.id.receive_label, QUIET, QUIET_DARK)
        w.ink(R.id.pay_label, QUIET, QUIET_DARK)
        w.text(R.id.receive, "receive", "–", INK, WHITE)
        w.text(R.id.pay, "pay", "–", INK, WHITE)
    }
}

private const val INK = 0xFF10233D.toInt()
private const val QUIET = 0xFF4B5D70.toInt()
private const val TEAL = 0xFF00695F.toInt()
private const val WHITE = 0xFFFFFFFF.toInt()
private const val QUIET_DARK = 0xFFA3A9A7.toInt()
private const val ON_EMERALD = 0xFFE2EFEC.toInt()

/** One widget being drawn, in the colours chosen in the app. */
class Drawing(private val context: Context, val views: RemoteViews, val facts: SharedPreferences) {
    private val look = facts.getString("look", "light")

    /** Each thing in light, in dark, and as one that follows the phone. */
    fun back(id: Int, light: Int, dark: Int, same: Int, method: String = "setBackgroundResource") =
        views.setInt(id, method, when (look) { "dark" -> dark; "same" -> same; else -> light })

    fun ink(id: Int, light: Int, dark: Int, method: String = "setTextColor") {
        if (look == "same" && Build.VERSION.SDK_INT >= 31) return views.setColorInt(id, method, light, dark)
        val night = context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK == Configuration.UI_MODE_NIGHT_YES
        views.setInt(id, method, if (look == "dark" || look == "same" && night) dark else light)
    }

    fun text(id: Int, fact: String, before: String, light: Int, dark: Int) {
        val said = facts.getString(fact, before)!!
        views.setTextViewText(id, said)
        views.setViewVisibility(id, if (said.isEmpty()) View.GONE else View.VISIBLE)
        ink(id, light, dark)
    }

    /** Opens the app, and the form for [asked] if any. */
    fun open(asked: String?): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        if (asked == null) intent.setAction(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER) else intent.setAction(ADD).putExtra(ASKED, asked)
        // One of each, told apart by its number.
        return PendingIntent.getActivity(context, listOf(null, "out", "in", "any").indexOf(asked), intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }
}
