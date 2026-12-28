package org.rescuemesh.transport

import android.content.Context
import android.os.Handler
import android.os.Looper
import com.google.android.gms.common.api.ApiException
import com.google.android.gms.common.api.CommonStatusCodes
import com.google.android.gms.nearby.Nearby
import com.google.android.gms.nearby.connection.AdvertisingOptions
import com.google.android.gms.nearby.connection.ConnectionInfo
import com.google.android.gms.nearby.connection.ConnectionLifecycleCallback
import com.google.android.gms.nearby.connection.ConnectionOptions
import com.google.android.gms.nearby.connection.ConnectionResolution
import com.google.android.gms.nearby.connection.ConnectionType
import com.google.android.gms.nearby.connection.DiscoveredEndpointInfo
import com.google.android.gms.nearby.connection.DiscoveryOptions
import com.google.android.gms.nearby.connection.EndpointDiscoveryCallback
import com.google.android.gms.nearby.connection.Payload
import com.google.android.gms.nearby.connection.PayloadCallback
import com.google.android.gms.nearby.connection.PayloadTransferUpdate
import com.google.android.gms.nearby.connection.Strategy

private const val START_LIMIT_MS = 10_000L

/** Nearby Connections with the few settings that RescueMesh needs. */
internal class NearbyRadio(
    context: Context,
    /** The name of an event, and what it says. */
    private val tell: (String, Map<String, Any>) -> Unit,
) {
    /** Late, so that a phone without Google Play services does not need it. */
    private val client by lazy { Nearby.getConnectionsClient(context) }
    private val main = Handler(Looper.getMainLooper())
    private var name = ByteArray(0)
    private var isLowPower = false

    private var isWanted = false

    /** Counts the searches, so that news from an earlier one is dropped. */
    private var search = 0

    fun start(network: String, name: String, isLowPower: Boolean, answer: (Int?) -> Unit) {
        stop()
        search++
        isWanted = true
        this.name = name.toByteArray()
        this.isLowPower = isLowPower
        val own = search

        var isAnswered = false
        fun finish(problem: Int?) {
            if (isAnswered) return
            isAnswered = true
            if (problem != null && own == search) stop()
            answer(problem)
        }
        main.postDelayed({ finish(CommonStatusCodes.TIMEOUT) }, START_LIMIT_MS)

        client.startAdvertising(
            this.name,
            network,
            connections(own),
            AdvertisingOptions.Builder()
                .setStrategy(Strategy.P2P_CLUSTER)
                .setLowPower(isLowPower)
                // Anything else may cut the phone off from the internet.
                .setConnectionType(ConnectionType.NON_DISRUPTIVE)
                .build(),
        ).onSuccessTask {
            check(own == search) { "Stopped meanwhile" }
            client.startDiscovery(
                network,
                finds(own),
                DiscoveryOptions.Builder()
                    .setStrategy(Strategy.P2P_CLUSTER)
                    .setLowPower(isLowPower)
                    .build(),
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
            // It may have started after the limit, or after it was stopped.
            if (!isWanted) stopRadio()
        }
    }

    fun stop() {
        isWanted = false
        if (search == 0) return
        search++
        stopRadio()
    }

    private fun stopRadio() {
        client.stopAdvertising()
        client.stopDiscovery()
        client.stopAllEndpoints()
    }

    fun connect(peer: String) {
        val own = search
        client.requestConnection(
            name,
            peer,
            connections(own),
            ConnectionOptions.Builder()
                .setLowPower(isLowPower)
                .setConnectionType(ConnectionType.NON_DISRUPTIVE)
                .build(),
        ).addOnFailureListener { about(own, "failed", peer) }
    }

    fun accept(peer: String) {
        client.acceptConnection(peer, words(search))
    }

    fun reject(peer: String) {
        client.rejectConnection(peer)
    }

    fun send(peer: String, data: ByteArray) {
        client.sendPayload(peer, Payload.fromBytes(data))
    }

    fun disconnect(peer: String) = client.disconnectFromEndpoint(peer)

    private fun finds(own: Int) = object : EndpointDiscoveryCallback() {
        override fun onEndpointFound(endpointId: String, info: DiscoveredEndpointInfo) =
            about(own, "found", endpointId, info.endpointInfo)

        override fun onEndpointLost(endpointId: String) = about(own, "lost", endpointId)
    }

    private fun connections(own: Int) = object : ConnectionLifecycleCallback() {
        override fun onConnectionInitiated(endpointId: String, info: ConnectionInfo) =
            about(own, "asks", endpointId, info.endpointInfo)

        override fun onConnectionResult(endpointId: String, result: ConnectionResolution) =
            about(own, if (result.status.isSuccess) "connected" else "failed", endpointId)

        override fun onDisconnected(endpointId: String) = about(own, "left", endpointId)
    }

    private fun about(own: Int, event: String, peer: String, name: ByteArray? = null) {
        if (own != search) return
        tell(event, if (name == null) mapOf("peer" to peer) else mapOf("peer" to peer, "name" to String(name)))
    }

    private fun words(own: Int) = object : PayloadCallback() {
        override fun onPayloadReceived(endpointId: String, payload: Payload) {
            val data = payload.asBytes()
            if (data == null) {
                // A file or a stream could fill this phone. RescueMesh never sends one.
                client.cancelPayload(payload.id)
                client.disconnectFromEndpoint(endpointId)
                about(own, "left", endpointId)
            } else if (own == search) {
                tell("wrote", mapOf("peer" to endpointId, "data" to data))
            }
        }

        override fun onPayloadTransferUpdate(endpointId: String, update: PayloadTransferUpdate) = Unit
    }
}
