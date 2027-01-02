package org.rescuemesh.device

import android.content.Intent
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.PluginRegistry

/** Hands over the `geo:` links with which somebody opened the app. */
internal class PlaceLinks :
    EventChannel.StreamHandler,
    PluginRegistry.NewIntentListener {
    private var events: EventChannel.EventSink? = null

    /** The app is not ready for it yet. */
    private var waiting: String? = null

    override fun onNewIntent(intent: Intent): Boolean {
        val link = intent.data
        if (intent.action != Intent.ACTION_VIEW || link?.scheme != "geo") return false
        // Android shows the same intent again when it makes a new screen.
        intent.data = null
        val text = link.toString()
        events?.success(text) ?: run { waiting = text }
        return true
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        this.events = events
        waiting?.let(events::success)
        waiting = null
    }

    override fun onCancel(arguments: Any?) {
        events = null
    }
}
