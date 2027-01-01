package com.ayus.rupolog

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.text.format.DateUtils
import androidx.core.app.NotificationCompat
import org.json.JSONArray
import org.json.JSONObject

/**
 * Tells about subscriptions before they renew. The app gives the whole list, see
 * lib/renewals.dart. One alarm is set for the next of them, and again after the
 * phone restarts or the app is updated, when Android forgets alarms.
 *
 * shortcut: USE_EXACT_ALARM needs no question to the user, but Google Play only
 * allows it for calendars and alarms. Look at it again if Rupolog goes there.
 */
class Reminders : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = run(context)

    companion object {
        /** Shows what is due, then keeps the [fresh] list if there is one. */
        fun run(context: Context, fresh: String? = null) {
            val kept = context.getSharedPreferences("reminders", Context.MODE_PRIVATE)
            val now = System.currentTimeMillis()
            val (due, later) = read(kept.getString("all", null)).partition { it.getLong("at") <= now }
            // On a later day "tomorrow" would be wrong, and the payment is in the app.
            due.filter { DateUtils.isToday(it.getLong("at")) }.forEach { show(context, it) }
            val next = if (fresh == null) later else read(fresh).filter { it.getLong("at") > now }
            kept.edit().putString("all", JSONArray(next).toString()).commit()
            val alarm = PendingIntent.getBroadcast(
                context, 0, Intent(context, Reminders::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            val alarms = context.getSystemService(AlarmManager::class.java)
            val at = next.firstOrNull()?.getLong("at")
            when {
                at == null -> alarms.cancel(alarm)
                Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms() -> alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, alarm)
                else -> alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, alarm) // up to an hour late
            }
        }

        private fun read(list: String?) = JSONArray(list ?: "[]").let { a -> List<JSONObject>(a.length(), a::getJSONObject) }

        private fun show(context: Context, r: JSONObject) {
            val manager = context.getSystemService(NotificationManager::class.java)
            if (Build.VERSION.SDK_INT >= 26) {
                manager.createNotificationChannel(NotificationChannel(CHANNEL, context.getString(R.string.renewals), NotificationManager.IMPORTANCE_DEFAULT))
            }
            val open = Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK).setAction(ADD).putExtra(ASKED, "renewals")
            val text = r.getString("text")
            val it: Notification = NotificationCompat.Builder(context, CHANNEL)
                .setSmallIcon(R.drawable.w_icon_loop)
                .setColor(context.getColor(R.color.renewals))
                .setContentTitle(r.getString("title"))
                .setContentText(text)
                .setStyle(NotificationCompat.BigTextStyle().bigText(text))
                .setContentIntent(PendingIntent.getActivity(context, RENEWALS, open, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
                .setAutoCancel(true)
                .build()
            manager.notify(r.getString("id"), RENEWALS, it)
        }

        private const val CHANNEL = "renewals"

        /** Not a number that [Drawing.open] uses. */
        private const val RENEWALS = 10
    }
}
