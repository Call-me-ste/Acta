package com.callmeste.planner

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import androidx.core.content.ContextCompat
import androidx.core.location.LocationManagerCompat
import androidx.core.os.CancellationSignal
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

internal class PlacePlatform(private val activity: Activity) {
    private val handler = Handler(Looper.getMainLooper())
    private var pending: MethodChannel.Result? = null
    private var cancellation: CancellationSignal? = null
    private val timeout = Runnable { complete(null) }

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, "planner/places").setMethodCallHandler { call, result ->
            when (call.method) {
                "nearby" -> {
                    if (pending != null) {
                        result.success(null)
                        return@setMethodCallHandler
                    }
                    pending = result
                    if (activity.checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION)
                        == PackageManager.PERMISSION_GRANTED
                    ) {
                        locate()
                    } else {
                        activity.requestPermissions(arrayOf(Manifest.permission.ACCESS_COARSE_LOCATION), REQUEST)
                    }
                }
                "googleMaps" -> {
                    val query = call.argument<String>("query")?.take(240).orEmpty()
                    val uri = Uri.Builder().scheme("https").authority("www.google.com")
                        .path("/maps/search/").appendQueryParameter("api", "1")
                        .appendQueryParameter("query", query).build()
                    val launched = runCatching { activity.startActivity(Intent(Intent.ACTION_VIEW, uri)) }
                    result.success(launched.isSuccess)
                }
                else -> result.notImplemented()
            }
        }
    }

    fun permissionResult(requestCode: Int, grants: IntArray) {
        if (requestCode != REQUEST || pending == null) return
        if (grants.firstOrNull() == PackageManager.PERMISSION_GRANTED) locate() else complete(null)
    }

    private fun locate() {
        val manager = activity.getSystemService(Context.LOCATION_SERVICE) as LocationManager
        val providers = buildList {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) add(LocationManager.FUSED_PROVIDER)
            add(LocationManager.NETWORK_PROVIDER)
        }.filter { runCatching { manager.isProviderEnabled(it) }.getOrDefault(false) }
        val recent = providers.mapNotNull { provider ->
            runCatching { manager.getLastKnownLocation(provider) }.getOrNull()
        }.maxByOrNull { it.elapsedRealtimeNanos }
        if (recent != null && SystemClock.elapsedRealtimeNanos() - recent.elapsedRealtimeNanos in 0..120_000_000_000L) {
            complete(recent)
            return
        }
        val provider = providers.firstOrNull() ?: run {
            complete(null)
            return
        }
        val signal = CancellationSignal()
        cancellation = signal
        handler.postDelayed(timeout, 4_000)
        runCatching {
            LocationManagerCompat.getCurrentLocation(manager, provider, signal, ContextCompat.getMainExecutor(activity)) {
                if (cancellation === signal) complete(it)
            }
        }.onFailure { complete(null) }
    }

    private fun complete(location: Location?) {
        handler.removeCallbacks(timeout)
        val signal = cancellation
        cancellation = null
        signal?.cancel()
        val result = pending
        pending = null
        result?.success(location?.let { listOf(it.latitude, it.longitude) })
    }

    private companion object {
        const val REQUEST = 3064
    }
}
