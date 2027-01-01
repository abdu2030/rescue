package org.rescuemesh.transport

import android.Manifest
import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.content.ActivityNotFoundException
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry

private const val PERMISSION_REQUEST = 7301

class RescueMeshTransportPlugin :
    FlutterPlugin,
    ActivityAware,
    MethodChannel.MethodCallHandler,
    PluginRegistry.RequestPermissionsResultListener {
    private lateinit var channel: MethodChannel
    private lateinit var context: Context
    private lateinit var radio: NearbyRadio
    private lateinit var sessions: NoiseSessions
    private val main = Handler(Looper.getMainLooper())
    private var activity: ActivityPluginBinding? = null

    /** The app can also run without a screen, for other work. */
    private var startedService = false

    /** Waits for the answer of the person. */
    private var asking: MethodChannel.Result? = null

    private val bluetooth = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            val state = intent.getIntExtra(BluetoothAdapter.EXTRA_STATE, BluetoothAdapter.ERROR)
            if (state == BluetoothAdapter.STATE_ON || state == BluetoothAdapter.STATE_OFF) {
                tell("changed", emptyMap())
            }
        }
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "org.rescuemesh.transport")
        channel.setMethodCallHandler(this)
        radio = NearbyRadio(context, ::tell)
        sessions = NoiseSessions(binding.binaryMessenger)
        context.registerReceiver(bluetooth, IntentFilter(BluetoothAdapter.ACTION_STATE_CHANGED))
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        context.unregisterReceiver(bluetooth)
        // Nobody is left who could decide about other phones.
        radio.stop()
        sessions.stop()
        if (startedService) SearchService.stop()
    }

    private fun tell(event: String, about: Map<String, Any>) {
        main.post { channel.invokeMethod(event, about) }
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
            "startSearch" -> radio.start(
                network = call.argument<String>("network")!!,
                name = call.argument<String>("name")!!,
                isLowPower = call.argument<Boolean>("isLowPower")!!,
                answer = result::success,
            )
            "stopSearch" -> radio.stop().also { result.success(null) }
            "connect" -> radio.connect(call.arguments as String).also { result.success(null) }
            "accept" -> radio.accept(call.arguments as String).also { result.success(null) }
            "reject" -> radio.reject(call.arguments as String).also { result.success(null) }
            "send" -> radio.send(
                call.argument<String>("peer")!!,
                call.argument<ByteArray>("data")!!,
            ).also { result.success(null) }
            "disconnect" -> radio.disconnect(call.arguments as String).also { result.success(null) }
            "keepWorking" -> result.success(keepWorking(call))
            else -> result.notImplemented()
        }
    }

    private fun keepWorking(call: MethodCall): Boolean {
        if (call.arguments == null) {
            SearchService.stop()
            return true
        }
        startedService = true
        return SearchService.start(
            context,
            channel = call.argument<String>("channel")!!,
            title = call.argument<String>("title")!!,
            text = call.argument<String>("text")!!,
        )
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
}
