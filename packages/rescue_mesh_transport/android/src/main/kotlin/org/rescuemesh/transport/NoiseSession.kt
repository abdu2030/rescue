package org.rescuemesh.transport

import com.southernstorm.noise.protocol.CipherStatePair
import com.southernstorm.noise.protocol.DHState
import com.southernstorm.noise.protocol.HandshakeState

private const val PROTOCOL = "Noise_XX_25519_ChaChaPoly_SHA256"

/** The most that a message is longer than what it says: two keys and two seals. */
private const val OVERHEAD = 32 + 32 + 16 + 16

/**
 * One conversation that nobody else can read or change.
 *
 * It says nothing about who the other phone is. Both keys are new for each
 * conversation, so nobody can read an old one with what is on the phone later.
 */
internal class NoiseSession(
    isFirst: Boolean,
    /** What both phones must know already, or they do not understand each other. */
    binding: ByteArray,
    chooseKeys: (HandshakeState) -> Unit = { it.localKeyPair.generateKeyPair() },
) {
    private val handshake = HandshakeState(
        PROTOCOL,
        if (isFirst) HandshakeState.INITIATOR else HandshakeState.RESPONDER,
    ).apply {
        setPrologue(binding, 0, binding.size)
        chooseKeys(this)
        start()
    }

    /** Null until both phones have agreed on the keys. */
    private var ciphers: CipherStatePair? = null

    val ownKey: ByteArray get() = handshake.localKeyPair.publicKey()

    /** Null until the other phone has sent it. */
    val otherKey: ByteArray?
        get() = handshake.remotePublicKey.takeIf { it.hasPublicKey() }?.publicKey()

    /** Only these two phones have it, and only for this conversation. */
    val fingerprint: ByteArray? get() = ciphers?.let { handshake.handshakeHash }

    fun write(text: ByteArray): ByteArray {
        val message = ByteArray(text.size + OVERHEAD)
        val length = when (val ciphers = ciphers) {
            null -> handshake.writeMessage(message, 0, text, 0, text.size)
            else -> ciphers.sender.encryptWithAd(null, text, 0, message, 0, text.size)
        }
        return finish(message, length)
    }

    fun read(message: ByteArray): ByteArray {
        val text = ByteArray(message.size)
        val length = when (val ciphers = ciphers) {
            null -> handshake.readMessage(message, 0, message.size, text, 0)
            else -> ciphers.receiver.decryptWithAd(null, message, 0, text, 0, message.size)
        }
        return finish(text, length)
    }

    fun close() {
        handshake.destroy()
        ciphers?.destroy()
    }

    private fun finish(buffer: ByteArray, length: Int): ByteArray {
        if (handshake.action == HandshakeState.SPLIT) ciphers = handshake.split()
        return buffer.copyOf(length)
    }
}

private fun DHState.publicKey() = ByteArray(publicKeyLength).also { getPublicKey(it, 0) }
