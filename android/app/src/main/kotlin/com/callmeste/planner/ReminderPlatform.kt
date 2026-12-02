package com.callmeste.planner

import android.app.Activity
import android.app.ActivityManager
import android.app.NotificationManager
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

internal class ReminderPlatform(
    private val context: Context,
    messenger: BinaryMessenger,
    private val activity: Activity? = null,
    private val finished: ((Boolean) -> Unit)? = null,
    private val isRecovery: Boolean = false,
) {
    private val channel = MethodChannel(messenger, "acta/reminders")
    private val token = Any()

    init {
        channel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "acquire" -> {
                        val available = owner == null
                        if (available) owner = token
                        result.success(available)
                    }
                    "release" -> {
                        unlock()
                        result.success(null)
                    }
                    "maintenance" -> {
                        ReminderMaintenanceJob.configure(context, call.arguments == true)
                        result.success(null)
                    }
                    "finish" -> {
                        result.success(null)
                        Handler(Looper.getMainLooper()).post { finished?.invoke(call.arguments == true) }
                    }
                    "rebuild" -> result.success(isRecovery)
                    "recordPreview" -> {
                        val expected = (call.arguments as? Number)?.toLong()
                        if (expected != null && expected > 0) previewPrefs.edit()
                            .putLong("expected", expected).remove("delivered").apply()
                        result.success(null)
                    }
                    "status" -> result.success(mapOf(
                        "brand" to Build.MANUFACTURER,
                        "unrestricted" to context.getSystemService(PowerManager::class.java)
                            .isIgnoringBatteryOptimizations(context.packageName),
                        "restricted" to (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P &&
                            context.getSystemService(ActivityManager::class.java).isBackgroundRestricted),
                        "blocked" to blockedChannels(call.arguments as? List<*>),
                    ) + previewStatus())
                    "battery" -> result.success(open(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                    "details" -> result.success(open(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, true))
                    else -> result.notImplemented()
                }
            } catch (_: Exception) {
                result.error("reminders", null, null)
            }
        }
    }

    private val previewPrefs get() = context.getSharedPreferences("acta.reminder-preview", Context.MODE_PRIVATE)

    private fun previewStatus(): Map<String, Long> {
        val expected = previewPrefs.getLong("expected", 0)
        if (expected <= 0) return emptyMap()
        var delivered = previewPrefs.getLong("delivered", 0)
        if (delivered == 0L && System.currentTimeMillis() >= expected) {
            val manager = context.getSystemService(NotificationManager::class.java)
            delivered = manager.activeNotifications.firstOrNull {
                it.id == PREVIEW_ID && it.tag == null && it.postTime >= expected
            }?.postTime ?: 0L
            if (delivered > 0) previewPrefs.edit().putLong("delivered", delivered).apply()
        }
        return mapOf("previewExpected" to expected, "previewDelivered" to delivered)
    }

    private fun blockedChannels(ids: List<*>?): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O || ids == null) return false
        val manager = context.getSystemService(NotificationManager::class.java)
        return ids.filterIsInstance<String>().any { id ->
            val channel = manager.getNotificationChannel(id) ?: return@any false
            channel.importance == NotificationManager.IMPORTANCE_NONE ||
                (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P &&
                    channel.group?.let { manager.getNotificationChannelGroup(it)?.isBlocked } == true)
        }
    }

    private fun open(action: String, forPackage: Boolean = false): Boolean {
        val foreground = activity ?: return false
        val intent = Intent(action)
        if (forPackage) intent.data = Uri.parse("package:${context.packageName}")
        return try {
            foreground.startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun unlock() {
        if (owner === token) owner = null
    }

    fun close() {
        unlock()
        channel.setMethodCallHandler(null)
    }

    private companion object {
        const val PREVIEW_ID = 2000000001
        var owner: Any? = null
    }
}

class ReminderMaintenanceReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        ReminderMaintenanceJob.recover(context)
    }
}

class ReminderMaintenanceJob : JobService() {
    private var engine: FlutterEngine? = null
    private var platform: ReminderPlatform? = null
    private var active: JobParameters? = null
    private val handler = Handler(Looper.getMainLooper())
    private val timeout = Runnable { complete(false) }

    override fun onStartJob(params: JobParameters): Boolean {
        if (active != null) {
            handler.post { jobFinished(params, true) }
            return true
        }
        active = params
        handler.post {
            if (active !== params) return@post
            try {
                val loader = FlutterInjector.instance().flutterLoader()
                loader.startInitialization(applicationContext)
                loader.ensureInitializationComplete(applicationContext, null)
                val created = FlutterEngine(applicationContext)
                engine = created
                platform = ReminderPlatform(applicationContext, created.dartExecutor.binaryMessenger,
                    finished = { successful -> complete(successful) },
                    isRecovery = params.jobId == RECOVERY)
                handler.postDelayed(timeout, 60_000)
                created.dartExecutor.executeDartEntrypoint(
                    DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "maintainActaReminders"),
                )
            } catch (_: Exception) {
                complete(false)
            }
        }
        return true
    }

    override fun onStopJob(params: JobParameters): Boolean {
        if (active === params) cleanup()
        return true
    }

    override fun onDestroy() {
        cleanup()
        super.onDestroy()
    }

    private fun complete(success: Boolean) {
        val params = active ?: return
        cleanup()
        jobFinished(params, !success && params.jobId == RECOVERY)
    }

    private fun cleanup() {
        handler.removeCallbacks(timeout)
        active = null
        platform?.close()
        platform = null
        engine?.destroy()
        engine = null
    }

    companion object {
        private const val PERIODIC = 18745
        private const val RECOVERY = 18746
        private const val PREFS = "acta.reminders"

        private fun scheduler(context: Context) = context.getSystemService(JobScheduler::class.java)
        private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

        internal fun configure(context: Context, enabled: Boolean) {
            val scheduler = scheduler(context)
            val prefs = prefs(context)
            if (prefs.getBoolean("enabled", false) != enabled) prefs.edit().putBoolean("enabled", enabled).apply()
            if (!enabled) {
                scheduler.cancel(PERIODIC)
                scheduler.cancel(RECOVERY)
                return
            }
            if (scheduler.getPendingJob(PERIODIC) == null) {
                scheduler.schedule(JobInfo.Builder(PERIODIC, ComponentName(context, ReminderMaintenanceJob::class.java))
                    .setPeriodic(6 * 60 * 60 * 1000L).setPersisted(true).build())
            }
        }

        internal fun recover(context: Context) {
            if (!prefs(context).getBoolean("enabled", false)) return
            configure(context, true)
            val job = JobInfo.Builder(RECOVERY, ComponentName(context, ReminderMaintenanceJob::class.java))
                .setMinimumLatency(30_000).build()
            scheduler(context).schedule(job)
        }
    }
}
