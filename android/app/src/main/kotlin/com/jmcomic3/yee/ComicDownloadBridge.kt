package com.jmcomic3.yee

import android.app.Activity
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodChannel
import opensource.jenny.Jni
import org.json.JSONObject
import java.util.concurrent.Executors

/** Activity lifecycle and channel replies stay separate from the download service. */
class ComicDownloadBridge(private val activity: Activity, private val visible: () -> Boolean) {
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private val callbacks = mutableSetOf<String>()
    private var disposed = false

    fun tryInvoke(request: String, result: MethodChannel.Result): Boolean {
        val method = try { JSONObject(request).getString("method") } catch (_: Exception) { return false }
        if (method !in METHODS) return false
        if (method == "all_downloads" || method == "set_download_thread") {
            worker.execute {
                try {
                    val summary = ComicDownloadSummary.read()
                    if (summary.tasks.any { it.unfinished || (it.status != 4 && !it.totalKnown) }) {
                        main.post { if (!disposed) start(request, result) }
                    } else {
                        val response = Jni.invoke(request)
                        main.post { if (!disposed) result.success(response) }
                    }
                } catch (_: Exception) {
                    main.post { if (!disposed) result.error("download_status", "Unable to read download status", null) }
                }
            }
        } else {
            start(request, result)
        }
        return true
    }

    private fun start(request: String, result: MethodChannel.Result) {
        if (!visible()) {
            result.error("download_background", "Return to the app to start downloads", null)
            return
        }
        try {
            lateinit var token: String
            token = ComicDownloadService.enqueue(activity, request) { response ->
                callbacks.remove(token)
                if (!disposed) result.success(response)
            }
            callbacks.add(token)
        } catch (_: Exception) {
            result.error("download_service", "Unable to start background downloads", null)
        }
    }

    fun dispose() {
        disposed = true
        callbacks.forEach(ComicDownloadService::forgetCallback)
        callbacks.clear()
        worker.shutdown()
    }

    companion object {
        private val METHODS = setOf("create_download", "resume_download", "renew_all_downloads", "retry_failed_downloads", "all_downloads", "set_download_thread")
    }
}
