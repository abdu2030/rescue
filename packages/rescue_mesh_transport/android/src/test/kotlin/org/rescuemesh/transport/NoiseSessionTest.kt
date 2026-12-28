package org.rescuemesh.transport

import java.security.GeneralSecurityException
import java.util.Properties
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Test

class NoiseSessionTest {
    private val binding = "test".toByteArray()

    private fun pair() = NoiseSession(true, binding) to NoiseSession(false, binding)

    private fun NoiseSession.tell(other: NoiseSession, text: String = "") =
        String(other.read(write(text.toByteArray())))

    private fun agree(first: NoiseSession, second: NoiseSession) {
        first.tell(second)
        second.tell(first)
        first.tell(second)
    }

    @Test
    fun `writes exactly what the published example says`() {
        val example = Properties()
        javaClass.getResourceAsStream("/noise-xx.properties").use(example::load)
        fun bytes(name: String) =
            example.getProperty(name).chunked(2).map { it.toInt(16).toByte() }.toByteArray()

        fun phone(isFirst: Boolean, name: String) = NoiseSession(isFirst, bytes("prologue")) {
            it.localKeyPair.setPrivateKey(bytes("${name}_static"), 0)
            it.fixedEphemeralKey.setPrivateKey(bytes("${name}_ephemeral"), 0)
        }

        val phones = listOf(phone(true, "init"), phone(false, "resp"))
        repeat(6) {
            val text = bytes("payload.$it")
            val message = phones[it % 2].write(text)
            assertArrayEquals("message $it", bytes("ciphertext.$it"), message)
            assertArrayEquals("text $it", text, phones[(it + 1) % 2].read(message))
        }
        phones.forEach { assertArrayEquals(bytes("handshake_hash"), it.fingerprint) }
    }

    @Test
    fun `both phones know the same, and the next conversation is different`() {
        val (first, second) = pair()
        assertNull(first.otherKey)
        assertNull(first.fingerprint)
        agree(first, second)
        assertArrayEquals(first.ownKey, second.otherKey)
        assertArrayEquals(second.ownKey, first.otherKey)
        assertArrayEquals(first.fingerprint, second.fingerprint)

        val (nextFirst, nextSecond) = pair()
        agree(nextFirst, nextSecond)
        assertFalse(first.ownKey.contentEquals(nextFirst.ownKey))
        assertFalse(first.fingerprint.contentEquals(nextFirst.fingerprint))
    }

    @Test
    fun `refuses a message that was changed, repeated, cut or never sent`() {
        val (first, second) = pair()
        agree(first, second)
        val message = first.write("Help".toByteArray())
        val changed = message.copyOf().also { it[2] = (it[2] + 1).toByte() }
        assertThrows(GeneralSecurityException::class.java) { second.read(changed) }
        assertArrayEquals("Help".toByteArray(), second.read(message))
        for (wrong in listOf(message, message.copyOf(5), ByteArray(0), ByteArray(300))) {
            assertThrows(GeneralSecurityException::class.java) { second.read(wrong) }
        }
    }

    @Test
    fun `refuses a phone of another network, and nonsense instead of a key`() {
        val first = NoiseSession(true, binding)
        val second = NoiseSession(false, "other".toByteArray())
        first.tell(second)
        assertThrows(GeneralSecurityException::class.java) { second.tell(first) }

        // 32 zeros are a key, but the secret would be known to everybody.
        for (size in listOf(0, 5, 31, 32)) {
            assertThrows(GeneralSecurityException::class.java) {
                NoiseSession(false, binding).read(ByteArray(size))
            }
        }
    }

    @Test
    fun `refuses to speak out of turn`() {
        val (first, second) = pair()
        assertThrows(IllegalStateException::class.java) { second.write(ByteArray(0)) }
        first.write(ByteArray(0))
        assertThrows(IllegalStateException::class.java) { first.write(ByteArray(0)) }
    }
}
