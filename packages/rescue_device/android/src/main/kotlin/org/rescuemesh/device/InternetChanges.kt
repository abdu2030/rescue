package org.rescuemesh.device

import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

/** Says when the network that the phone uses comes, goes, or begins to reach the internet. */
internal class InternetChanges(private val manager: ConnectivityManager) :
    ConnectivityManager.NetworkCallback(),
    EventChannel.StreamHandler {
    private val main = Handler(Looper.getMainLooper())
    private var events: EventChannel.EventSink? = null
    private var last: Pair<Network?, Boolean>? = null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        this.events = events
        manager.registerDefaultNetworkCallback(this, main)
    }

    override fun onCancel(arguments: Any?) {
        if (events == null) return
        events = null
        last = null
        manager.unregisterNetworkCallback(this)
    }

    override fun onLost(network: Network) = tell(null, isWorking = false)

    /** Comes often, for example with every change of the signal. */
    override fun onCapabilitiesChanged(network: Network, capabilities: NetworkCapabilities) =
        tell(network, capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED))

    private fun tell(network: Network?, isWorking: Boolean) {
        val now = network to isWorking
        if (now == last) return
        last = now
        events?.success(null)
    }
}
