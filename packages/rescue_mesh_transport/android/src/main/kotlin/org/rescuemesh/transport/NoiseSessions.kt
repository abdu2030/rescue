package org.rescuemesh.transport

import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.security.GeneralSecurityException

/** Lets the app hold several conversations. The secrets never leave this class. */
internal class NoiseSessions(messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {
    /** In the background, one call after the other: a new key takes a while. */
    private val channel = MethodChannel(
        messenger,
        "org.rescuemesh.session",
        StandardMethodCodec.INSTANCE,
        messenger.makeBackgroundTaskQueue(),
    )
    private val sessions = mutableMapOf<Int, NoiseSession>()
    private var lastId = 0

    init {
        channel.setMethodCallHandler(this)
    }

    fun stop() = channel.setMethodCallHandler(null)

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val answer = try {
            answer(call)
        } catch (_: GeneralSecurityException) {
            return result.error("broken", null, null)
        } catch (_: IllegalStateException) {
            // A message at the wrong time.
            return result.error("broken", null, null)
        }
        result.success(answer)
    }

    private fun answer(call: MethodCall): Any? {
        if (call.method == "open") {
            val session = NoiseSession(
                isFirst = call.argument<Boolean>("isFirst")!!,
                binding = call.argument<ByteArray>("binding")!!,
            )
            sessions[++lastId] = session
            return mapOf("id" to lastId, "key" to session.ownKey)
        }
        val id = call.argument<Int>("id")!!
        if (call.method == "close") {
            sessions.remove(id)?.close()
            return null
        }
        val session = checkNotNull(sessions[id])
        return when (call.method) {
            "write" -> session.write(call.argument<ByteArray>("data")!!)
            "read" -> session.read(call.argument<ByteArray>("data")!!)
            "facts" -> mapOf("otherKey" to session.otherKey, "fingerprint" to session.fingerprint)
            else -> error("Unknown: ${call.method}")
        }
    }
}
