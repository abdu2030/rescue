package org.rescuemesh.transport

import android.Manifest
import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import com.google.android.gms.common.api.ApiException
import com.google.android.gms.common.api.CommonStatusCodes
import com.google.android.gms.nearby.Nearby
import com.google.android.gms.nearby.connection.AdvertisingOptions
import com.google.android.gms.nearby.connection.ConnectionInfo
import com.google.android.gms.nearby.connection.ConnectionLifecycleCallback
import com.google.android.gms.nearby.connection.ConnectionResolution
import com.google.android.gms.nearby.connection.DiscoveredEndpointInfo
import com.google.android.gms.nearby.connection.DiscoveryOptions
import com.google.android.gms.nearby.connection.EndpointDiscoveryCallback
import com.google.android.gms.nearby.connection.Strategy
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import java.security.SecureRandom

private const val PERMISSION_REQUEST = 7301

/** Phones look for this name, so another one makes a separate network. */
private const val RADIO_CHECK_SERVICE = "org.rescuemesh.radio-check"
private const val RADIO_CHECK_LIMIT_MS = 10_000L

class RescueMeshTransportPlugin :
    FlutterPlugin,
    ActivityAware,
    MethodChannel.MethodCallHandler,
    PluginRegistry.RequestPermissionsResultListener {
    private lateinit var channel: MethodChannel
    private lateinit var context: Context
    private val main = Handler(Looper.getMainLooper())
    private var activity: ActivityPluginBinding? = null

    /** Waits for the answer of the person. */
    private var asking: MethodChannel.Result? = null
    private var isChecking = false

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "org.rescuemesh.transport")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding
        binding.addRequestPermissionsResultListener(this)
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)

    override fun onDetachedFromActivityForConfigChanges() = onDetachedFromActivity()

    override fun onDetachedFromActivity() {
        activity?.removeRequestPermissionsResultListener(this)
        activity = null
        answer(read())
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "read" -> result.success(read())
            "askPermission" -> askPermission(result)
            "askForBluetooth" -> result.success(askForBluetooth())
            "checkRadio" -> checkRadio(result)
            else -> result.notImplemented()
        }
    }

    private val permissions: List<String>
        get() = when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU ->
                bluetoothPermissions + Manifest.permission.NEARBY_WIFI_DEVICES
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S ->
                bluetoothPermissions + locationPermissions
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q -> locationPermissions
            else -> listOf(Manifest.permission.ACCESS_COARSE_LOCATION)
        }

    private val bluetoothPermissions
        get() = listOf(
            Manifest.permission.BLUETOOTH_ADVERTISE,
            Manifest.permission.BLUETOOTH_CONNECT,
            Manifest.permission.BLUETOOTH_SCAN,
        )

    /** Android ignores a question for the exact one alone. */
    private val locationPermissions
        get() = listOf(
            Manifest.permission.ACCESS_COARSE_LOCATION,
            Manifest.permission.ACCESS_FINE_LOCATION,
        )

    private fun missingPermissions() = permissions.filter {
        context.checkSelfPermission(it) != PackageManager.PERMISSION_GRANTED
    }

    private fun read(isBlocked: Boolean = false): Map<String, Any> {
        val google = GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(context)
        val bluetooth = context.getSystemService(BluetoothManager::class.java)?.adapter
        return mapOf(
            "state" to when {
                google != ConnectionResult.SUCCESS || bluetooth == null -> "missingService"
                missingPermissions().isNotEmpty() ->
                    if (isBlocked) "permissionBlocked" else "needsPermission"
                !bluetooth.isEnabled -> "bluetoothOff"
                else -> "ready"
            },
            "asksForLocation" to (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU),
        )
    }

    private fun askPermission(result: MethodChannel.Result) {
        val missing = missingPermissions()
        val current = activity?.activity
        if (current == null || asking != null || missing.isEmpty()) {
            result.success(read())
            return
        }
        asking = result
        current.requestPermissions(missing.toTypedArray(), PERMISSION_REQUEST)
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
        val isBlocked = grantResults.isNotEmpty() && missingPermissions().any {
            activity?.activity?.shouldShowRequestPermissionRationale(it) == false
        }
        answer(read(isBlocked))
        return true
    }

    private fun answer(reading: Map<String, Any>) {
        asking?.success(reading)
        asking = null
    }

    private fun askForBluetooth(): Boolean = try {
        activity?.activity?.startActivity(Intent(BluetoothAdapter.ACTION_REQUEST_ENABLE)) != null
    } catch (_: ActivityNotFoundException) {
        false
    } catch (_: SecurityException) {
        false
    }

    /**
     * Whether the permissions are the right ones and the radio starts, Android
     * tells only when somebody tries.
     */
    private fun checkRadio(result: MethodChannel.Result) {
        if (isChecking) {
            result.success(CommonStatusCodes.ERROR)
            return
        }
        isChecking = true
        val client = Nearby.getConnectionsClient(context)
        var isAnswered = false
        // Runs again when the radio starts after the limit, so that it never
        // stays on.
        fun finish(problem: Int?) {
            client.stopAdvertising()
            client.stopDiscovery()
            if (isAnswered) return
            isAnswered = true
            isChecking = false
            main.removeCallbacksAndMessages(null)
            result.success(problem)
        }
        main.postDelayed({ finish(CommonStatusCodes.TIMEOUT) }, RADIO_CHECK_LIMIT_MS)

        // Random, so that nobody learns anything about this phone.
        val name = ByteArray(8).also { SecureRandom().nextBytes(it) }
        client.startAdvertising(
            name,
            RADIO_CHECK_SERVICE,
            object : ConnectionLifecycleCallback() {
                override fun onConnectionInitiated(endpointId: String, info: ConnectionInfo) {
                    client.rejectConnection(endpointId)
                }

                override fun onConnectionResult(endpointId: String, result: ConnectionResolution) = Unit

                override fun onDisconnected(endpointId: String) = Unit
            },
            AdvertisingOptions.Builder().setStrategy(Strategy.P2P_CLUSTER).build(),
        ).onSuccessTask {
            client.startDiscovery(
                RADIO_CHECK_SERVICE,
                object : EndpointDiscoveryCallback() {
                    override fun onEndpointFound(endpointId: String, info: DiscoveredEndpointInfo) = Unit

                    override fun onEndpointLost(endpointId: String) = Unit
                },
                DiscoveryOptions.Builder().setStrategy(Strategy.P2P_CLUSTER).build(),
            )
        }.addOnCompleteListener { started ->
            val problem = started.exception
            finish(
                when (problem) {
                    null -> null
                    is ApiException -> problem.statusCode
                    else -> CommonStatusCodes.ERROR
                },
            )
        }
    }
}
