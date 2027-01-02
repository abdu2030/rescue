package org.rescuemesh.map

import android.content.Context
import android.graphics.BitmapFactory
import android.graphics.PointF
import android.graphics.RectF
import android.view.View
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.platform.PlatformView
import org.maplibre.android.MapLibre
import org.maplibre.android.camera.CameraPosition
import org.maplibre.android.camera.CameraUpdateFactory
import org.maplibre.android.geometry.LatLng
import org.maplibre.android.geometry.LatLngBounds
import org.maplibre.android.maps.MapLibreMap
import org.maplibre.android.maps.MapLibreMapOptions
import org.maplibre.android.maps.MapView
import org.maplibre.android.maps.Style
import org.maplibre.android.style.sources.GeoJsonSource

/** A finger covers about this much around the point that it means. */
private const val FINGER_DP = 22f
private const val MOVE_MILLISECONDS = 400

/**
 * One map on the screen. What it shows, and every colour of it, comes from the app.
 */
internal class MapDrawing(
    context: Context,
    messenger: BinaryMessenger,
    id: Int,
    private val screen: Screen,
    begin: Map<*, *>,
) : PlatformView, MethodChannel.MethodCallHandler, Screen.Follower {
    private val channel = MethodChannel(messenger, "$NAME/$id")
    private val metrics = context.resources.displayMetrics
    private val view: MapView
    private var map: MapLibreMap? = null
    private var style: Style? = null
    private var isGone = false

    /** The layers with something that can be pressed, the topmost first. */
    private var pressable = emptyArray<String>()

    init {
        MapLibre.getInstance(context)
        // Everything that a map needs is on the phone. It must never ask the internet.
        MapLibre.setConnected(false)
        val options = MapLibreMapOptions.createFromAttributes(context)
            .camera(cameraIn(begin.part("camera")))
            // Flutter cannot put anything above the other kind of view.
            .textureMode(true)
            .tiltGesturesEnabled(false)
            // The app has its own signs for these.
            .compassEnabled(false)
            .logoEnabled(false)
            .attributionEnabled(false)
        view = MapView(context, options)
        view.onCreate(null)
        channel.setMethodCallHandler(this)
        screen.add(this)
        view.addOnDidFailLoadingMapListener { tell("failed", it) }
        view.getMapAsync { map ->
            if (isGone) return@getMapAsync
            this.map = map
            val limits = begin.part("limits")
            map.setMinZoomPreference(limits.number("minZoom"))
            map.setMaxZoomPreference(limits.number("maxZoom"))
            map.setLatLngBoundsForCameraTarget(
                LatLngBounds.from(
                    limits.number("north"),
                    limits.number("east"),
                    limits.number("south"),
                    limits.number("west"),
                ),
            )
            map.addOnCameraIdleListener { tell("moved", told(map.cameraPosition)) }
            // Whoever does not move it chooses this point.
            tell("moved", told(map.cameraPosition))
            map.addOnMapClickListener { press(map, it) }
            draw(map, begin)
        }
    }

    override fun getView(): View = view

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val content = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
        val map = map
        when (call.method) {
            "draw" -> if (map != null) draw(map, content)
            "fill" -> fill(content)
            "move" -> map?.animateCamera(
                CameraUpdateFactory.newCameraPosition(cameraIn(content)),
                MOVE_MILLISECONDS,
            )
            else -> return result.notImplemented()
        }
        result.success(null)
    }

    private fun draw(map: MapLibreMap, content: Map<*, *>) {
        style = null
        pressable = (content["pressable"] as List<*>).map { it as String }.toTypedArray()
        val builder = Style.Builder().fromJson(content["style"] as String)
        for ((name, picture) in content.part("signs")) {
            val bytes = picture as ByteArray
            val bitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.size) ?: continue
            // The app drew it for exactly this screen.
            bitmap.density = metrics.densityDpi
            builder.withImage(name as String, bitmap)
        }
        map.setStyle(builder) {
            if (isGone) return@setStyle
            style = it
            tell("drawn", null)
        }
    }

    /** Changes what is on the map, by the names of its sources. */
    private fun fill(content: Map<*, *>) {
        for ((source, places) in content) {
            style?.getSourceAs<GeoJsonSource>(source as String)?.setGeoJson(places as String)
        }
    }

    private fun press(map: MapLibreMap, at: LatLng): Boolean {
        val point = map.projection.toScreenLocation(at)
        val finger = FINGER_DP * metrics.density
        val area = RectF(point.x - finger, point.y - finger, point.x + finger, point.y + finger)
        val found = map.queryRenderedFeatures(area, *pressable)
            .mapNotNull { feature ->
                val center = feature.geometry() as? org.maplibre.geojson.Point
                    ?: return@mapNotNull null
                val there = LatLng(center.latitude(), center.longitude())
                Triple(feature, there, distance(map.projection.toScreenLocation(there), point))
            }
            .minByOrNull { it.third }
        val pressed = found?.second ?: at
        tell(
            "pressed",
            mapOf(
                "latitude" to pressed.latitude,
                "longitude" to pressed.longitude,
                "id" to found?.first?.takeIf { it.hasProperty("id") }?.getStringProperty("id"),
                "isGroup" to (found?.first?.hasProperty("point_count") == true),
            ),
        )
        return true
    }

    private fun distance(a: PointF, b: PointF) =
        (a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y)

    private fun tell(what: String, content: Any?) {
        if (!isGone) channel.invokeMethod(what, content)
    }

    override fun onShown() {
        view.onStart()
        view.onResume()
    }

    override fun onHidden() {
        view.onPause()
        view.onStop()
    }

    override fun dispose() {
        isGone = true
        channel.setMethodCallHandler(null)
        screen.remove(this)
        view.onDestroy()
    }
}

private fun Map<*, *>.part(name: String) = this[name] as Map<*, *>

private fun Map<*, *>.number(name: String) = (this[name] as Number).toDouble()

private fun cameraIn(content: Map<*, *>): CameraPosition = CameraPosition.Builder()
    .target(LatLng(content.number("latitude"), content.number("longitude")))
    .zoom(content.number("zoom"))
    .bearing(content.number("turn"))
    .build()

private fun told(camera: CameraPosition) = mapOf(
    "latitude" to camera.target?.latitude,
    "longitude" to camera.target?.longitude,
    "zoom" to camera.zoom,
    "turn" to camera.bearing,
)
