package org.rescuemesh.device

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.os.StatFs
import android.os.storage.StorageManager
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Dark enough for a hiding place, and still readable there. */
private const val SILENT_BRIGHTNESS = 0.05f

class RescueDevicePlugin :
    FlutterPlugin,
    ActivityAware,
    MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var internetChannel: EventChannel
    private lateinit var internetChanges: InternetChanges
    private lateinit var compassChannel: EventChannel
    private lateinit var compass: Compass
    private lateinit var linksChannel: EventChannel
    private val links = PlaceLinks()
    private lateinit var positionsChannel: EventChannel
    private lateinit var positions: Positions
    private lateinit var context: Context
    private var activity: Activity? = null
    private var screen: ActivityPluginBinding? = null
    private var isSilent = false

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "org.rescuemesh.device")
        channel.setMethodCallHandler(this)
        internetChannel = EventChannel(binding.binaryMessenger, "org.rescuemesh.device/internet")
        internetChanges = InternetChanges(connectivity)
        internetChannel.setStreamHandler(internetChanges)
        compassChannel = EventChannel(binding.binaryMessenger, "org.rescuemesh.device/compass")
        compass = Compass(context)
        compassChannel.setStreamHandler(compass)
        linksChannel = EventChannel(binding.binaryMessenger, "org.rescuemesh.device/links")
        linksChannel.setStreamHandler(links)
        positionsChannel = EventChannel(binding.binaryMessenger, "org.rescuemesh.device/positions")
        positions = Positions(context)
        positionsChannel.setStreamHandler(positions)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        internetChannel.setStreamHandler(null)
        internetChanges.onCancel(null)
        compassChannel.setStreamHandler(null)
        compass.onCancel(null)
        linksChannel.setStreamHandler(null)
        positionsChannel.setStreamHandler(null)
        positions.onCancel(null)
        Worker.left(this)
    }

    /** [onEnd] gets the next plan. Without an answer the work is not done. */
    internal fun work(failures: Int, onEnd: (isDone: Boolean, plan: Plan?) -> Unit) {
        channel.invokeMethod(
            "work",
            failures,
            object : MethodChannel.Result {
                override fun success(result: Any?) = onEnd(true, result as Plan?)

                override fun error(code: String, message: String?, details: Any?) =
                    onEnd(false, null)

                override fun notImplemented() = onEnd(false, null)
            },
        )
    }

    internal fun stopWork() = channel.invokeMethod("stopWork", null)

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
        screen = binding
        applySilence()
        binding.addRequestPermissionsResultListener(positions)
        binding.addOnNewIntentListener(links)
        links.onNewIntent(binding.activity.intent)
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)

    override fun onDetachedFromActivityForConfigChanges() = onDetachedFromActivity()

    override fun onDetachedFromActivity() {
        screen?.removeRequestPermissionsResultListener(positions)
        positions.screenIsGone()
        screen = null
        activity = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "read" -> result.success(read())
            "positionAccess" -> result.success(positions.access())
            "askForPosition" -> positions.ask(activity) { result.success(it) }
            "lastPositions" -> result.success(positions.last())
            "openSettings" -> result.success(open(settingsPage(call.arguments as String)))
            "shareText" -> result.success(open(shareSheet(call.arguments as String)))
            // Only shows the number. Calling by itself would need a permission.
            "openDialer" -> result.success(
                open(Intent(Intent.ACTION_DIAL, Uri.fromParts("tel", call.arguments as String, null))),
            )
            "planWork" -> {
                // Android would stop the work that is under way. It ends with a
                // plan of its own.
                if (!Worker.isWorking) planWork(context, call.arguments as Plan?)
                result.success(true)
            }
            "takeWork" -> {
                result.success(true)
                Worker.take(this, hasScreen = call.arguments as Boolean)
            }
            "endWorkWithoutScreen" -> Worker.endWithoutScreen { result.success(true) }
            "setSilent" -> {
                isSilent = call.arguments as Boolean
                result.success(applySilence())
            }
            else -> result.notImplemented()
        }
    }

    /** Flutter plays its clicks and vibrations through this one view. */
    private fun applySilence(): Boolean {
        val window = activity?.window ?: return false
        window.decorView.isSoundEffectsEnabled = !isSilent
        window.decorView.isHapticFeedbackEnabled = !isSilent
        window.attributes = window.attributes.apply {
            screenBrightness = if (isSilent) {
                SILENT_BRIGHTNESS
            } else {
                WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
            }
        }
        return true
    }

    private fun read(): Map<String, Any?> {
        // Android keeps the latest battery state, so this returns at once.
        val battery = context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        val app = context.packageManager.getPackageInfo(context.packageName, 0)
        return mapOf(
            "freeBytes" to StatFs(context.filesDir.path).availableBytes,
            "batteryPercent" to battery?.let(::percent),
            "isCharging" to battery?.let { it.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0) != 0 },
            "internet" to internet(),
            "isMetered" to connectivity.isActiveNetworkMetered,
            "canRecordSound" to (
                context.checkSelfPermission(Manifest.permission.RECORD_AUDIO) ==
                    PackageManager.PERMISSION_GRANTED
            ),
            "position" to positions.access(),
            "appVersion" to app.versionName,
            "systemVersion" to "Android ${Build.VERSION.RELEASE}",
            "model" to Build.MODEL,
        )
    }

    private fun percent(battery: Intent): Int? {
        val level = battery.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
        val scale = battery.getIntExtra(BatteryManager.EXTRA_SCALE, -1)
        return if (level < 0 || scale <= 0) null else level * 100 / scale
    }

    private val connectivity: ConnectivityManager
        get() = context.getSystemService(ConnectivityManager::class.java)

    private fun internet(): String {
        val network = connectivity.getNetworkCapabilities(connectivity.activeNetwork)
        return when {
            network == null -> "none"
            network.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED) -> "working"
            else -> "unconfirmed"
        }
    }

    private fun settingsPage(name: String): Intent = when (name) {
        "internet" -> Intent(
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                Settings.Panel.ACTION_INTERNET_CONNECTIVITY
            } else {
                Settings.ACTION_WIRELESS_SETTINGS
            },
        )
        "storage" -> Intent(StorageManager.ACTION_MANAGE_STORAGE)
        "batterySaver" -> Intent(Settings.ACTION_BATTERY_SAVER_SETTINGS)
        "position" -> Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS)
        else -> Intent(
            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            Uri.fromParts("package", context.packageName, null),
        )
    }

    private fun shareSheet(text: String): Intent = Intent.createChooser(
        Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text),
        null,
    )

    private fun open(intent: Intent): Boolean = try {
        context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        true
    } catch (_: ActivityNotFoundException) {
        false
    }
}
