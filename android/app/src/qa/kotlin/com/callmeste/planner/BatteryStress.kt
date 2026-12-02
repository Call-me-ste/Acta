package com.callmeste.planner

import android.app.AlarmManager
import android.app.Application
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
import android.util.AtomicFile
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.math.abs

class QaApplication : Application(), FlavorChannels {
    override fun registerFlavorChannels(messenger: BinaryMessenger) {
        val stress = BatteryStress(this)
        MethodChannel(messenger, "acta/qa-battery-stress").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "status" -> result.success(stress.status())
                    "start" -> result.success(stress.start())
                    "stop" -> result.success(stress.stop())
                    else -> result.notImplemented()
                }
            } catch (error: StressFailure) {
                result.error(error.code, null, null)
            } catch (_: Exception) {
                result.error("failed", null, null)
            }
        }
    }
}

class BatteryStressReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        BatteryStress(context).sample(
            intent.getLongExtra("run", -1),
            intent.getIntExtra("point", -1),
        )
    }
}

private class StressFailure(val code: String) : RuntimeException(code)

private class BatteryStress(private val context: Context) {
    private val prefs = context.getSharedPreferences("qa_battery_stress", Context.MODE_PRIVATE)
    private val alarms = context.getSystemService(AlarmManager::class.java)
    private val notifications = context.getSystemService(NotificationManager::class.java)
    private val power = context.getSystemService(PowerManager::class.java)
    private val battery = context.getSystemService(BatteryManager::class.java)
    private val run get() = prefs.getLong("run", 0)
    private val startElapsed get() = prefs.getLong("elapsed", 0)
    private val state get() = prefs.getString("state", "ready") ?: "ready"

    fun status(): Map<String, Any> {
        val reading = reading()
        if (state == "running") {
            interruption(reading)?.let { finish(it, reading) }
        }
        val completed = if (run == 0L) 0 else rows().count {
            it.startsWith("$run,alert,") || it.startsWith("$run,boundary,")
        }
        return mapOf(
            "state" to state,
            "plugged" to (reading.plugged != 0),
            "completed" to completed,
            "total" to BatteryStressPlan.points.size,
        )
    }

    fun start(): Map<String, Any> {
        if (Build.VERSION.SDK_INT < 26) throw StressFailure("unsupported")
        status()
        if (state == "running") throw StressFailure("already_running")
        val initial = reading()
        if (initial.plugged != 0) throw StressFailure("unplug")
        if (initial.percent < 20) throw StressFailure("low_battery")
        if (Build.VERSION.SDK_INT >= 31 && !alarms.canScheduleExactAlarms()) {
            throw StressFailure("exact_permission")
        }
        val channel = NotificationChannel(CHANNEL, "Stress test Acta", NotificationManager.IMPORTANCE_LOW)
        channel.setShowBadge(false)
        notifications.createNotificationChannel(channel)
        if (!notifications.areNotificationsEnabled() ||
            notifications.getNotificationChannel(CHANNEL).importance == NotificationManager.IMPORTANCE_NONE
        ) throw StressFailure("notifications_permission")
        val id = System.currentTimeMillis()
        val elapsed = SystemClock.elapsedRealtime()
        if (!prefs.edit().putLong("run", id).putLong("elapsed", elapsed)
            .putInt("boot", boot()).putString("state", "running").commit()
        ) throw StressFailure("failed")
        try {
            record("start", null, initial)
            scheduleBlock(1)
        } catch (error: Exception) {
            finish("schedule_failed", initial)
            throw StressFailure(if (error is SecurityException) "exact_permission" else "failed")
        }
        return status()
    }

    fun stop(): Map<String, Any> {
        if (state == "running") finish("stopped", reading())
        return status()
    }

    fun sample(id: Long, pointId: Int) {
        if (id != run || state != "running") return
        val point = BatteryStressPlan.points.find { it.id == pointId } ?: return
        val reading = reading()
        interruption(reading)?.let {
            finish(it, reading)
            return
        }
        val existing = rows()
        if (existing.any { it.startsWith("$id,${point.kind},$pointId,") }) return
        val outcome = if (point.kind != "alert") "" else if (post()) "" else "post_failed"
        record(point.kind, point, reading, outcome, existing)
        if (pointId == BatteryStressPlan.points.last().id) {
            finish(if (existing.size == BatteryStressPlan.points.size) "complete" else "incomplete", reading)
        } else if (point.kind == "boundary") {
            try {
                scheduleBlock(point.block + 1)
            } catch (_: Exception) {
                finish("schedule_failed", reading)
            }
        }
    }

    private fun scheduleBlock(block: Int) {
        val id = run
        val elapsed = startElapsed
        val open = context.packageManager.getLaunchIntentForPackage(context.packageName)
            ?: error("No launch activity")
        val show = PendingIntent.getActivity(context, NOTIFICATION_ID, open, PendingIntent.FLAG_IMMUTABLE)
        BatteryStressPlan.points.filter { it.block == block }.forEach { point ->
            val offset = point.minute * MINUTE
            val operation = pending(id, point)
            if (BatteryStressPlan.usesAlarmClock(point)) {
                alarms.setAlarmClock(AlarmManager.AlarmClockInfo(id + offset, show), operation)
            } else {
                alarms.setExactAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP, elapsed + offset, operation)
            }
        }
    }

    private fun interruption(reading: Reading): String? = when {
        boot() != prefs.getInt("boot", -1) || reading.elapsed < startElapsed -> "interrupted_reboot"
        reading.plugged != 0 -> "interrupted_power"
        reading.percent in 0..14 -> "interrupted_low"
        abs(reading.wall - run - (reading.elapsed - startElapsed)) > 60_000 -> "interrupted_clock"
        else -> null
    }

    private fun finish(reason: String, reading: Reading) {
        BatteryStressPlan.points.forEach { alarms.cancel(pending(run, it)) }
        notifications.cancel(NOTIFICATION_ID)
        prefs.edit().putString("state", reason).commit()
        record("finish", null, reading, reason)
    }

    private fun pending(id: Long, point: StressPoint) = PendingIntent.getBroadcast(
        context,
        point.id,
        Intent(context, BatteryStressReceiver::class.java)
            .setData(Uri.parse("acta-qa-stress://run/$id/${point.id}"))
            .putExtra("run", id)
            .putExtra("point", point.id),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    private fun post(): Boolean {
        if (!notifications.areNotificationsEnabled() ||
            notifications.getNotificationChannel(CHANNEL)?.importance == NotificationManager.IMPORTANCE_NONE
        ) return false
        return try {
            val notification = Notification.Builder(context, CHANNEL)
                .setSmallIcon(R.drawable.ic_notifica)
                .setContentTitle("Stress test Acta")
                .setContentText("Avviso silenzioso di collaudo")
                .setOnlyAlertOnce(true)
                .setLocalOnly(true)
                .build()
            notifications.notify(NOTIFICATION_ID, notification)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun boot() = Settings.Global.getInt(context.contentResolver, Settings.Global.BOOT_COUNT, -1)

    private fun reading(): Reading {
        val elapsed = SystemClock.elapsedRealtime()
        val wall = System.currentTimeMillis()
        val status = context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        val level = status?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
        val scale = status?.getIntExtra(BatteryManager.EXTRA_SCALE, -1) ?: -1
        return Reading(
            elapsed, wall,
            if (level >= 0 && scale > 0) level * 100 / scale else -1,
            battery.getIntProperty(BatteryManager.BATTERY_PROPERTY_CHARGE_COUNTER).takeIf { it > 0 },
            battery.getLongProperty(BatteryManager.BATTERY_PROPERTY_ENERGY_COUNTER).takeIf { it > 0 },
            status?.getIntExtra(BatteryManager.EXTRA_PLUGGED, -1) ?: -1,
            status?.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, -1) ?: -1,
            power.isInteractive,
            power.isDeviceIdleMode,
        )
    }

    private fun file(): AtomicFile {
        val dir = context.getExternalFilesDir("battery-stress") ?: throw StressFailure("storage")
        return AtomicFile(File(dir, "acta-stress-$run.csv"))
    }

    private fun rows(): List<String> = try {
        file().openRead().bufferedReader().use { it.readLines().drop(1) }
    } catch (_: java.io.FileNotFoundException) {
        emptyList()
    }

    private fun record(
        kind: String,
        point: StressPoint?,
        reading: Reading,
        note: String = "",
        previous: List<String> = rows(),
    ) {
        val due = point?.let { startElapsed + it.minute * MINUTE }
        val row = listOf(
            run, kind, point?.id, point?.block, point?.mode?.name, due,
            reading.elapsed, reading.wall, due?.let { reading.elapsed - it },
            reading.percent, reading.charge, reading.energy, reading.plugged, reading.temperature,
            reading.screenOn, reading.idle, note,
        ).joinToString(",") { it?.toString() ?: "" }
        val target = file()
        val output = target.startWrite()
        try {
            output.write((listOf(HEADER) + previous + row).joinToString("\n", postfix = "\n").toByteArray())
            target.finishWrite(output)
        } catch (error: Exception) {
            target.failWrite(output)
            throw error
        }
    }

    private data class Reading(
        val elapsed: Long,
        val wall: Long,
        val percent: Int,
        val charge: Int?,
        val energy: Long?,
        val plugged: Int,
        val temperature: Int,
        val screenOn: Boolean,
        val idle: Boolean,
    )

    private companion object {
        const val CHANNEL = "acta_qa_stress"
        const val NOTIFICATION_ID = 211099
        const val MINUTE = 60_000L
        const val HEADER = "run,kind,point,block,mode,due_elapsed_ms,seen_elapsed_ms,seen_wall_ms,delay_ms,percent,charge_uah,energy_nwh,plugged,temp_tenths,screen_on,idle,note"
    }
}
