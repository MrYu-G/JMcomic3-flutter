package com.jmcomic3.yee

import org.junit.Assert.*
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.ByteArrayInputStream
import java.io.File
import java.io.IOException
import java.io.InputStream
import java.net.HttpURLConnection
import java.net.URI
import java.security.MessageDigest

class UpdatePackageTransferTest {
    @get:Rule val temporary = TemporaryFolder()
    private val bytes = byteArrayOf(1, 2, 3)
    private val spec = UpdatePackageSpec(
        "v1.8.24+153", "Jmcomic3-arm64-v8a-v1.8.24+153.apk",
        "https://github.com/MrYu-G/JMcomic3-flutter/releases/download/v1.8.24%2B153/Jmcomic3-arm64-v8a-v1.8.24%2B153.apk",
        3, MessageDigest.getInstance("SHA-256").digest(bytes).joinToString("") { "%02x".format(it) }, "en",
    )

    private class Response(
        val body: ByteArray,
        val code: Int = 200,
        val length: Long = body.size.toLong(),
        val location: String? = null,
        val onRead: (() -> Unit)? = null,
    ) : HttpURLConnection(URI("https://release-assets.githubusercontent.com/test").toURL()) {
        var disconnected = false
        var inputClosed = false
        override fun connect() {}
        override fun disconnect() { disconnected = true }
        override fun usingProxy() = false
        override fun getResponseCode() = code
        override fun getContentLengthLong() = length
        override fun getHeaderField(name: String) = if (name == "Location") location else null
        override fun getInputStream(): InputStream = object : ByteArrayInputStream(body) {
            override fun read(target: ByteArray, offset: Int, size: Int): Int {
                onRead?.invoke()
                return super.read(target, offset, size)
            }
            override fun close() { inputClosed = true; super.close() }
        }
    }

    @Test fun verifiedFileSurvivesAndResourcesClose() {
        val directory = temporary.newFolder()
        val response = Response(bytes)
        val phases = mutableListOf<String>()
        val result = UpdatePackageTransfer(spec, directory) { response }.download { phase, _ -> phases.add(phase) }
        assertArrayEquals(bytes, result.readBytes())
        assertEquals(listOf(spec.name), directory.listFiles()!!.map { it.name })
        assertEquals("verifying", phases.last())
        assertTrue(response.disconnected)
        assertTrue(response.inputClosed)
    }

    @Test fun corruptAndIncompletePackagesNeverBecomeReady() {
        for (body in listOf(byteArrayOf(3, 2, 1), byteArrayOf(1, 2), byteArrayOf(1, 2, 3, 4))) {
            val directory = temporary.newFolder()
            val response = Response(body, length = -1)
            assertThrows(IllegalArgumentException::class.java) {
                UpdatePackageTransfer(spec, directory) { response }.download { _, _ -> }
            }
            assertEquals(0, directory.listFiles()!!.size)
            assertTrue(response.disconnected)
            assertTrue(response.inputClosed)
        }
    }

    @Test fun rejectsResponseWithWrongDeclaredLength() {
        val directory = temporary.newFolder()
        val response = Response(bytes, length = 30)
        assertThrows(IllegalArgumentException::class.java) {
            UpdatePackageTransfer(spec, directory) { response }.download { _, _ -> }
        }
        assertEquals(0, directory.listFiles()!!.size)
        assertTrue(response.disconnected)
    }

    @Test fun onlyTrustedHttpsRedirectsAreFollowed() {
        for (location in listOf("https://evil.example/a", "http://release-assets.githubusercontent.com/a",
            "https://release-assets.githubusercontent.com.evil.example/a", "https://user@release-assets.githubusercontent.com/a")) {
            val directory = temporary.newFolder()
            val response = Response(byteArrayOf(), 302, location = location)
            var opens = 0
            assertThrows(IllegalArgumentException::class.java) {
                UpdatePackageTransfer(spec, directory) { opens++; response }.download { _, _ -> }
            }
            assertEquals(1, opens)
            assertTrue(response.disconnected)
            assertEquals(0, directory.listFiles()!!.size)
        }
    }

    @Test fun trustedRedirectRetainsVerification() {
        val redirect = Response(byteArrayOf(), 302, location = "https://release-assets.githubusercontent.com/a?signature=fixture")
        val body = Response(bytes)
        val opened = mutableListOf<URI>()
        val result = UpdatePackageTransfer(spec, temporary.newFolder()) { uri ->
            opened.add(uri)
            if (opened.size == 1) redirect else body
        }.download { _, _ -> }
        assertEquals(listOf("github.com", "release-assets.githubusercontent.com"), opened.map { it.host })
        assertArrayEquals(bytes, result.readBytes())
        assertTrue(redirect.disconnected && body.disconnected)
    }

    @Test fun redirectLoopsAreBounded() {
        var opens = 0
        val directory = temporary.newFolder()
        assertThrows(IllegalArgumentException::class.java) {
            UpdatePackageTransfer(spec, directory) {
                opens++
                Response(byteArrayOf(), 302, location = "https://release-assets.githubusercontent.com/a")
            }.download { _, _ -> }
        }
        assertEquals(4, opens)
        assertEquals(0, directory.listFiles()!!.size)
    }

    @Test fun cancellationClosesStreamAndPreservesOtherAttemptFiles() {
        val directory = temporary.newFolder()
        val otherAttempt = File(directory, "another-attempt.part").apply { writeBytes(byteArrayOf(9)) }
        lateinit var transfer: UpdatePackageTransfer
        val response = Response(bytes, onRead = { transfer.cancel() })
        transfer = UpdatePackageTransfer(spec, directory) { response }
        assertThrows(IOException::class.java) { transfer.download { _, _ -> } }
        assertTrue(response.disconnected && response.inputClosed)
        assertEquals(listOf(otherAttempt), directory.listFiles()!!.toList())
        assertArrayEquals(byteArrayOf(9), otherAttempt.readBytes())
    }

    @Test fun cancelBeforeStartDoesNotOpenConnection() {
        val directory = temporary.newFolder()
        val transfer = UpdatePackageTransfer(spec, directory) { error("Must not open connection") }
        transfer.cancel()
        assertThrows(IOException::class.java) { transfer.download { _, _ -> } }
        assertEquals(0, directory.listFiles()!!.size)
    }

    @Test fun packageSpecValidatesOfficialMetadataAndRejectsTampering() {
        val parsed = UpdatePackageSpec.validated(
            spec.version, spec.name, spec.url, spec.size, spec.sha256, "zh",
        )
        assertEquals(spec.version, parsed.version)
        assertEquals("zh", parsed.locale)

        val arm32 = UpdatePackageSpec.validated(
            "v1.8.24+153",
            "Jmcomic3-armeabi-v7a-v1.8.24+153.apk",
            "https://github.com/MrYu-G/JMcomic3-flutter/releases/download/v1.8.24%2B153/Jmcomic3-armeabi-v7a-v1.8.24%2B153.apk",
            123L,
            spec.sha256,
            "en",
        )
        assertEquals("Jmcomic3-armeabi-v7a-v1.8.24+153.apk", arm32.name)

        val invalidChecks = listOf<() -> UpdatePackageSpec>(
            { UpdatePackageSpec.validated(spec.version, spec.name, "https://evil.example/MrYu-G/JMcomic3-flutter/releases/download/v1.8.24+153/${spec.name}", spec.size, spec.sha256, "en") },
            { UpdatePackageSpec.validated(spec.version, spec.name, "${spec.url}?token=1", spec.size, spec.sha256, "en") },
            { UpdatePackageSpec.validated(spec.version, "Jmcomic3-windows-x64-${spec.version}.zip", spec.url, spec.size, spec.sha256, "en") },
            { UpdatePackageSpec.validated(spec.version, spec.name, spec.url, spec.size, "not-a-hash", "en") },
            { UpdatePackageSpec.validated(spec.version, spec.name, spec.url, 0L, spec.sha256, "en") },
            { UpdatePackageSpec.validated(spec.version, spec.name, spec.url, spec.size, spec.sha256, "fr") },
        )
        for (check in invalidChecks) {
            assertThrows(IllegalArgumentException::class.java) { check() }
        }
    }
}
