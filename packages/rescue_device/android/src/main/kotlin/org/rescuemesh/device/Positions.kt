package org.rescuemesh.device

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.Looper
import android.os.SystemClock
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.PluginRegistry

private const val PERMISSION_REQUEST = 7401

/** Often enough to see that the position gets better. */
private const val EVERY_MILLISECONDS = 1000L

/**
 * Asks Android itself where the phone is, without a service of Google. It measures
 * only while somebody listens.
 */
internal class Positions(private val context: Context) :
    EventChannel.StreamHandler,
    LocationListener,
    PluginRegistry.RequestPermissionsResultListener {
    private val manager get() = context.getSystemService(LocationManager::class.java)
    private var events: EventChannel.EventSink? = null
    private var asking: ((String) -> Unit)? = null
    private var screen: Activity? = null

    private val mayRoughly get() = has(Manifest.permission.ACCESS_COARSE_LOCATION)
    private val mayExactly get() = has(Manifest.permission.ACCESS_FINE_LOCATION)

    private fun has(permission: String) =
        context.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    /** From Android 12 on, satellites can also give a rough position. */
    private val sources
        get() = listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER)
            .filter { it in manager.allProviders }

    private val usable
        get() = sources.filter {
            manager.isProviderEnabled(it) &&
                (
                    mayExactly ||
                        mayRoughly && it == LocationManager.NETWORK_PROVIDER ||
                        mayRoughly && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S
                )
        }

    fun access(): String = when {
        sources.isEmpty() -> "missing"
        !mayRoughly && !mayExactly -> "needsPermission"
        sources.none(manager::isProviderEnabled) -> "off"
        !mayExactly -> "onlyRoughly"
        else -> "ready"
    }

    fun ask(activity: Activity?, onAnswer: (String) -> Unit) {
        val before = access()
        if (before != "needsPermission" || activity == null || asking != null) {
            onAnswer(before)
            return
        }
        asking = onAnswer
        screen = activity
        // Android ignores a question for the exact one alone.
        activity.requestPermissions(
            arrayOf(
                Manifest.permission.ACCESS_COARSE_LOCATION,
                Manifest.permission.ACCESS_FINE_LOCATION,
            ),
            PERMISSION_REQUEST,
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != PERMISSION_REQUEST) return false
        // After a first "no", Android wants the app to explain itself. When it does
        // not want that, it will not show the question again. No answers at all mean
        // that the question was interrupted.
        val isBlocked = grantResults.isNotEmpty() &&
            screen?.shouldShowRequestPermissionRationale(
                Manifest.permission.ACCESS_COARSE_LOCATION,
            ) == false
        val now = access()
        answer(if (now == "needsPermission" && isBlocked) "blocked" else now)
        return true
    }

    /** The question cannot be answered any more. */
    fun screenIsGone() = answer(access())

    private fun answer(access: String) {
        val onAnswer = asking
        asking = null
        screen = null
        onAnswer?.invoke(access)
    }

    /** Other apps may have measured something better than the sources here. */
    @SuppressLint("MissingPermission")
    fun last(): List<Map<String, Any>> = if (!mayRoughly && !mayExactly) {
        emptyList()
    } else {
        manager.allProviders.mapNotNull {
            try {
                manager.getLastKnownLocation(it)
            } catch (_: SecurityException) {
                // It gives only exact positions, and the app may only know rough ones.
                null
            }
        }.mapNotNull(::describe)
    }

    @SuppressLint("MissingPermission")
    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        val sources = usable
        if (sources.isEmpty()) {
            events.endOfStream()
            return
        }
        this.events = events
        try {
            for (source in sources) {
                manager.requestLocationUpdates(
                    source,
                    EVERY_MILLISECONDS,
                    0f,
                    this,
                    Looper.getMainLooper(),
                )
            }
        } catch (_: SecurityException) {
            // The person took the permission away in this moment.
            onCancel(null)
            events.endOfStream()
        }
    }

    override fun onCancel(arguments: Any?) {
        if (events == null) return
        events = null
        manager.removeUpdates(this)
    }

    override fun onLocationChanged(location: Location) {
        describe(location)?.let { events?.success(it) }
    }

    /** Null when Android does not say how exact it is. Nobody could trust it. */
    private fun describe(location: Location): Map<String, Any>? {
        if (!location.hasAccuracy()) return null
        val age = SystemClock.elapsedRealtimeNanos() - location.elapsedRealtimeNanos
        return mapOf(
            "latitude" to location.latitude,
            "longitude" to location.longitude,
            "accuracyMeters" to location.accuracy.toDouble(),
            "ageMilliseconds" to maxOf(age, 0L) / 1_000_000,
            "isSatellite" to (location.provider == LocationManager.GPS_PROVIDER),
        )
    }

    // Up to Android 10, the app would crash without these three.
    override fun onProviderEnabled(provider: String) = Unit

    override fun onProviderDisabled(provider: String) = Unit

    @Deprecated("Android 10 was the last that calls it.")
    override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) = Unit
}
