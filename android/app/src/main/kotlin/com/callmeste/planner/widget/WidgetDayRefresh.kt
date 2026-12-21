package com.callmeste.planner.widget

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import java.util.Calendar

internal object WidgetDayRefresh {
    private const val TIMEOUT = 10 * 60 * 1000L
    private const val EXPIRE = "widget_selection_expire"
    private const val MIDNIGHT = "widget_midnight"
    private const val ROWS = "widget_rows_expire"
    private const val ID = AppWidgetManager.EXTRA_APPWIDGET_ID
    private val handler by lazy { Handler(Looper.getMainLooper()) }
    private var rowsAlarm: RowsAlarm? = null
    private var rowsCallback: Runnable? = null

    private data class RowsAlarm(val at: Long, val exact: Boolean)

    fun touched(context: Context, prefs: SharedPreferences, id: Int) {
        val now = SystemClock.elapsedRealtime()
        prefs.edit()
            .putLong(timeKey(id), now)
            .putString(dateKey(id), WidgetPayload.dataOggi(prefs))
            .apply()
        schedule(context, AlarmManager.ELAPSED_REALTIME_WAKEUP, now + TIMEOUT,
            pending(context, EXPIRE, id))
    }

    fun active(prefs: SharedPreferences, id: Int): Boolean {
        val lastTouch = prefs.getLong(timeKey(id), -1)
        if (lastTouch < 0) return false
        val stillActive = active(
            prefs.getString(dateKey(id), null), WidgetPayload.dataOggi(prefs),
            lastTouch, SystemClock.elapsedRealtime(),
        )
        // A date or time-zone correction must not revive an expired selection.
        if (!stillActive) clear(prefs, id)
        return stillActive
    }

    fun active(selectionDay: String?, today: String, lastTouch: Long, now: Long): Boolean =
        selectionDay == today && lastTouch >= 0 && now - lastTouch in 0 until TIMEOUT

    private fun timeKey(id: Int) = "widget_last_touch_$id"
    private fun dateKey(id: Int) = "widget_date_at_touch_$id"

    fun clear(prefs: SharedPreferences, id: Int) {
        prefs.edit().remove(timeKey(id)).remove(dateKey(id)).apply()
    }

    fun cancelExpiry(context: Context, id: Int) {
        val alarm = context.getSystemService(AlarmManager::class.java)
        alarm.cancel(pending(context, EXPIRE, id))
    }

    fun nextMidnight(now: Calendar): Long = (now.clone() as Calendar).apply {
        add(Calendar.DAY_OF_MONTH, 1)
        set(Calendar.HOUR_OF_DAY, 0)
        set(Calendar.MINUTE, 0)
        set(Calendar.SECOND, 0)
        set(Calendar.MILLISECOND, 0)
    }.timeInMillis

    fun scheduleMidnight(context: Context) {
        schedule(context, AlarmManager.RTC_WAKEUP, nextMidnight(Calendar.getInstance()),
            pending(context, MIDNIGHT, AppWidgetManager.INVALID_APPWIDGET_ID))
        scheduleRows(context)
    }

    private fun scheduleRows(context: Context) {
        val prefs = es.antonborri.home_widget.HomeWidgetPlugin.getData(context)
        val intent = pending(context, ROWS, AppWidgetManager.INVALID_APPWIDGET_ID)
        val now = System.currentTimeMillis()
        val next = WidgetPayload.prossimaScadenza(prefs, now)
        val alarm = context.getSystemService(AlarmManager::class.java)
        if (next == null) {
            clearRows()
            alarm.cancel(intent)
            return
        }
        val exact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarm.canScheduleExactAlarms()
        val plan = RowsAlarm(next, exact)
        // Più istanze del widget ricevono lo stesso pacchetto. Sostituire
        // ogni volta lo stesso allarme rimette il lavoro nella coda di Android.
        if (rowsAlarm == plan) return
        clearRows()
        rowsAlarm = plan
        val app = context.applicationContext
        rowsCallback = Runnable {
            // Il callback vale solo finché il processo può girare. Il
            // PendingIntent resta la consegna anche quando Android lo chiude.
            if (app.getSystemService(PowerManager::class.java).isInteractive) {
                receive(app, Intent(ROWS))
            }
        }.also { handler.postDelayed(it, next - now) }

        // È un aggiornamento visivo del launcher. Con il display attivo usa
        // l'allarme esatto ordinario, evitando la coda degli allarmi in idle.
        // A schermo spento non serve svegliare il dispositivo per una riga.
        if (exact) {
            try {
                alarm.setExact(AlarmManager.RTC, next, intent)
                return
            } catch (_: SecurityException) {
                // L'accesso può cambiare tra il controllo e la chiamata.
            }
        }
        alarm.setAndAllowWhileIdle(AlarmManager.RTC, next, intent)
    }

    private fun clearRows() {
        rowsCallback?.let(handler::removeCallbacks)
        rowsCallback = null
        rowsAlarm = null
    }

    private fun pending(context: Context, action: String, id: Int) = PendingIntent.getBroadcast(
        context, id, Intent(context, WidgetDayRefreshReceiver::class.java)
            .setAction(action).putExtra(ID, id),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun schedule(context: Context, type: Int, at: Long, intent: PendingIntent) {
        val alarm = context.getSystemService(AlarmManager::class.java)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarm.canScheduleExactAlarms()) {
            try {
                alarm.setExactAndAllowWhileIdle(type, at, intent)
                return
            } catch (_: SecurityException) {
                // Il permesso può essere revocato dopo il controllo.
            }
        }
        alarm.setAndAllowWhileIdle(type, at, intent)
    }

    fun receive(context: Context, intent: Intent) {
        val manager = AppWidgetManager.getInstance(context)
        val prefs = es.antonborri.home_widget.HomeWidgetPlugin.getData(context)
        if (intent.action == EXPIRE) {
            val id = intent.getIntExtra(ID, AppWidgetManager.INVALID_APPWIDGET_ID)
            val provider = manager.getAppWidgetInfo(id)?.provider ?: return
            if (!active(prefs, id)) update(context, provider, intArrayOf(id))
            return
        }

        // Se un allarme già in consegna arriva dopo il callback locale, il
        // prossimo orario è stato riarmato e non serve ridisegnare una seconda volta.
        if (intent.action == ROWS && rowsAlarm?.at?.let { it > System.currentTimeMillis() } == true) return
        clearRows()
        var installed = false
        for (provider in manager.installedProviders) {
            val component = provider.provider
            if (component.packageName != context.packageName) continue
            val ids = manager.getAppWidgetIds(component)
            if (ids.isEmpty()) continue
            if (intent.action == Intent.ACTION_BOOT_COMPLETED) {
                for (id in ids) clear(prefs, id)
            }
            update(context, component, ids)
            installed = true
        }
        if (installed) scheduleMidnight(context)
    }

    private fun update(context: Context, provider: ComponentName, ids: IntArray) {
        context.sendBroadcast(Intent(AppWidgetManager.ACTION_APPWIDGET_UPDATE)
            .setComponent(provider).putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids))
    }
}

class WidgetDayRefreshReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = WidgetDayRefresh.receive(context, intent)
}
