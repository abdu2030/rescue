package org.rescuemesh.map

import android.app.Activity
import android.app.Application
import android.content.Context
import android.os.Bundle
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

internal const val NAME = "org.rescuemesh.map"

class RescueMapPlugin : FlutterPlugin, ActivityAware {
    private val screen = Screen()

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        binding.platformViewRegistry.registerViewFactory(
            NAME,
            Factory(binding.binaryMessenger, screen),
        )
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) = Unit

    override fun onAttachedToActivity(binding: ActivityPluginBinding) =
        screen.follow(binding.activity)

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        screen.follow(binding.activity)

    override fun onDetachedFromActivity() = screen.follow(null)

    override fun onDetachedFromActivityForConfigChanges() = screen.follow(null)
}

private class Factory(
    private val messenger: BinaryMessenger,
    private val screen: Screen,
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView =
        MapDrawing(context, messenger, viewId, screen, args as Map<*, *>)
}

/** Tells the maps when the app is hidden, so that they stop drawing. */
internal class Screen : Application.ActivityLifecycleCallbacks {
    interface Follower {
        fun onShown()

        fun onHidden()
    }

    private val followers = mutableSetOf<Follower>()
    private var activity: Activity? = null

    /** The maps are made while the app is shown. */
    private var isShown = true

    fun follow(next: Activity?) {
        activity?.application?.unregisterActivityLifecycleCallbacks(this)
        activity = next
        next?.application?.registerActivityLifecycleCallbacks(this)
    }

    fun add(follower: Follower) {
        followers += follower
        if (isShown) follower.onShown()
    }

    fun remove(follower: Follower) {
        if (followers.remove(follower) && isShown) follower.onHidden()
    }

    override fun onActivityStarted(activity: Activity) = show(activity, true)

    override fun onActivityStopped(activity: Activity) = show(activity, false)

    private fun show(activity: Activity, isNowShown: Boolean) {
        if (activity != this.activity || isShown == isNowShown) return
        isShown = isNowShown
        followers.toList().forEach { if (isShown) it.onShown() else it.onHidden() }
    }

    override fun onActivityCreated(activity: Activity, state: Bundle?) = Unit

    override fun onActivityResumed(activity: Activity) = Unit

    override fun onActivityPaused(activity: Activity) = Unit

    override fun onActivitySaveInstanceState(activity: Activity, state: Bundle) = Unit

    override fun onActivityDestroyed(activity: Activity) = Unit
}
