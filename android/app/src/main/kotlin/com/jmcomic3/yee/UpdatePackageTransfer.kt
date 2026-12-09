package com.jmcomic3.yee

import java.io.File
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URI
import java.security.MessageDigest

/** One transfer owns its connection and partial file until verification succeeds. */
internal class UpdatePackageTransfer(
    private val spec: UpdatePackageSpec,
    private val directory: File,
    private val open: (URI) -> HttpURLConnection = { it.toURL().openConnection() as HttpURLConnection },
) {
    @Volatile private var cancelled = false
    @Volatile private var connection: HttpURLConnection? = null

    fun cancel() {
        cancelled = true
        connection?.disconnect()
    }

    private fun checkCancelled() {
        if (cancelled || Thread.currentThread().isInterrupted) throw IOException("Cancelled")
    }

    fun download(progress: (String, Long) -> Unit): File {
        check(directory.isDirectory || directory.mkdirs()) { "Cannot create update directory" }
        // A timed-out service may still be unwinding while a new attempt starts.
        // Each attempt removes only its own partial file.
        val partial = File.createTempFile("${spec.name}.", ".part", directory)
        var complete = false
        try {
            var uri = URI(spec.url)
            var response: HttpURLConnection? = null
            for (redirect in 0..3) {
                checkCancelled()
                val request = open(uri)
                connection = request
                checkCancelled()
                request.instanceFollowRedirects = false
                request.connectTimeout = 15000
                request.readTimeout = 30000
                request.setRequestProperty("Accept-Encoding", "identity")
                request.setRequestProperty("User-Agent", "JMcomic3-Updater")
                val status = request.responseCode
                if (status in listOf(301, 302, 303, 307, 308)) {
                    val location = request.getHeaderField("Location") ?: throw IOException("Missing redirect")
                    val next = uri.resolve(location)
                    request.disconnect()
                    require(redirect < 3 && UpdatePackageSpec.allowedRedirect(next)) { "Untrusted redirect" }
                    uri = next
                } else {
                    require(status == HttpURLConnection.HTTP_OK) { "Download failed" }
                    response = request
                    break
                }
            }
            val request = response ?: throw IOException("No package response")
            val length = request.contentLengthLong
            require(length < 0 || length == spec.size) { "Package size mismatch" }
            var received = 0L
            var lastProgress = System.nanoTime() - 500_000_000L
            val digest = MessageDigest.getInstance("SHA-256")
            request.inputStream.use { input ->
                partial.outputStream().use { output ->
                    val buffer = ByteArray(64 * 1024)
                    while (true) {
                        checkCancelled()
                        val count = input.read(buffer)
                        if (count < 0) break
                        received += count
                        require(received <= spec.size) { "Package larger than expected" }
                        output.write(buffer, 0, count)
                        digest.update(buffer, 0, count)
                        val now = System.nanoTime()
                        if (now - lastProgress >= 500_000_000L) {
                            progress("downloading", received)
                            lastProgress = now
                        }
                    }
                    output.fd.sync()
                }
            }
            checkCancelled()
            require(received == spec.size) { "Incomplete package" }
            progress("verifying", received)
            val actual = digest.digest().joinToString("") { "%02x".format(it.toInt() and 0xff) }
            require(actual == spec.sha256) { "Package checksum mismatch" }
            checkCancelled()
            val file = File(directory, spec.name)
            check(partial.renameTo(file)) { "Cannot finish package" }
            complete = true
            return file
        } finally {
            connection?.disconnect()
            connection = null
            if (!complete) partial.delete()
        }
    }
}
