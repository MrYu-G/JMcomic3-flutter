package com.jmcomic3.yee

import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import opensource.jenny.Jni
import org.json.JSONObject
import java.util.UUID
import java.util.concurrent.ScheduledFuture
import java.util.concurrent.ScheduledThreadPoolExecutor
import java.util.concurrent.TimeUnit

class ComicDownloadService : Service() {
    private val main = Handler(Looper.getMainLooper())
    private val worker = ScheduledThreadPoolExecutor(1)
    private var polling: ScheduledFuture<*>? = null
    private var foregroundStarted = false
    private val trackedIds = mutableSetOf<Long>() // Worker thread only.
    @Volatile private var latestStartId = 0
    @Volatile private var processedStartId = 0
    @Volatile private var timedOut = false
    @Volatile private var destroyed = false
    private var commandFailed = false // Worker thread only.

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        Jni.init(filesDir.absolutePath)
        DownloadNotifications.ensureChannels(this)
        worker.removeOnCancelPolicy = true
    }

    private fun promoteForeground(): Boolean {
        if (foregroundStarted) return true
        return try {
            val initial = notification(text("正在准备下载", "Preparing downloads"), ongoing = true)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(NOTIFICATION_ID, initial, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
            } else startForeground(NOTIFICATION_ID, initial)
            foregroundStarted = true
            true
        } catch (_: Exception) {
            false
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val request = intent?.getStringExtra(EXTRA_REQUEST)
        val callback = intent?.getStringExtra(EXTRA_CALLBACK)
        if (!promoteForeground()) {
            callback?.let { complete(it, failure("Unable to start background downloads")) }
            stopSelf(startId)
            return START_NOT_STICKY
        }
        if (intent?.action != ACTION_INVOKE || request == null || callback == null || timedOut) {
            callback?.let { complete(it, failure("Download service is stopping")) }
            stopForeground(STOP_FOREGROUND_REMOVE)
            foregroundStarted = false
            stopSelf(startId)
            return START_NOT_STICKY
        }
        latestStartId = startId
        worker.execute {
            if (timedOut || destroyed) {
                complete(callback, failure("Download service is stopping"))
                return@execute
            }
            try {
                val before = ComicDownloadSummary.read()
                track(before)
                val response = Jni.invoke(request)
                commandFailed = JSONObject(response).getString("error_message").isNotEmpty()
                processedStartId = startId
                complete(callback, response)
                refresh(startId, before.tasks)
            } catch (_: Exception) {
                commandFailed = true
                complete(callback, failure("Unable to start background downloads"))
                finishAfterReadFailure(startId)
            }
        }
        if (polling == null) {
            polling = worker.scheduleWithFixedDelay({
                if (!timedOut && !destroyed) {
                    val observedStartId = processedStartId
                    try { refresh(observedStartId) } catch (_: Exception) { finishAfterReadFailure(observedStartId) }
                }
            }, 2, 2, TimeUnit.SECONDS)
        }
        return START_NOT_STICKY
    }

    private fun track(summary: ComicDownloadSummary) {
        summary.tasks.filter { it.unfinished }.forEach { trackedIds.add(it.id) }
    }

    private fun refresh(observedStartId: Int, previousTasks: List<ComicDownloadTask>? = null) {
        val summary = ComicDownloadSummary.read()
        track(summary)
        if (previousTasks != null) {
            val previous = previousTasks.associateBy { it.id }
            summary.tasks.filter { previous[it.id] != it }.forEach { trackedIds.add(it.id) }
        }
        val tasks = summary.tasks.filter { it.id in trackedIds }
        val active = summary.workerRunning && tasks.any { it.unfinished }
        val downloaded = tasks.sumOf { it.downloadedPages }
        val total = tasks.sumOf { it.totalPages }
        val known = tasks.isNotEmpty() && tasks.all { it.totalKnown }
        val message = when {
            active && !known -> text("正在获取章节 · 已下载 $downloaded 页", "Loading chapter details · $downloaded pages downloaded")
            active -> text("已下载 $downloaded / $total 页", "$downloaded / $total pages downloaded")
            commandFailed || tasks.any { it.hasError || it.unfinished } -> text("部分下载未完成，请在应用内重试", "Some downloads are unfinished. Retry in the app.")
            tasks.any { it.status == 4 } -> text("下载已暂停", "Downloads paused")
            tasks.isEmpty() -> text("下载任务已结束", "Download tasks ended")
            else -> text("下载完成 · $downloaded 页", "Downloads complete · $downloaded pages")
        }
        val progress = if (known && total > 0) ((downloaded.toDouble() / total) * 1000).toInt().coerceIn(0, 1000) else null
        val update = notification(message, active, progress)
        main.post {
            if (timedOut || destroyed || observedStartId != latestStartId) return@post
            if (active) publish(update) else finish(observedStartId, update)
        }
    }

    private fun notification(message: String, ongoing: Boolean, progress: Int? = null): Notification {
        val open = PendingIntent.getActivity(this, 3201, Intent(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, DownloadNotifications.CHANNEL_COMICS)
        } else {
            @Suppress("DEPRECATION") Notification.Builder(this)
        }
        builder.setSmallIcon(if (ongoing) android.R.drawable.stat_sys_download else android.R.drawable.stat_sys_download_done)
            .setContentTitle(text("漫画下载", "Comic downloads"))
            .setContentText(message).setContentIntent(open)
            .setOnlyAlertOnce(true).setOngoing(ongoing).setAutoCancel(!ongoing)
            .setCategory(Notification.CATEGORY_PROGRESS)
        if (ongoing) builder.setProgress(1000, progress ?: 0, progress == null)
        return builder.build()
    }

    private fun publish(notification: Notification) {
        val manager = getSystemService(NotificationManager::class.java)
        val enabled = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) manager.areNotificationsEnabled() else true
        if (enabled) manager.notify(NOTIFICATION_ID, notification)
    }

    private fun finish(observedStartId: Int, notification: Notification) {
        if (observedStartId != latestStartId) return
        polling?.cancel(false)
        polling = null
        stopForeground(STOP_FOREGROUND_REMOVE)
        foregroundStarted = false
        publish(notification)
        stopSelfResult(observedStartId)
    }

    private fun finishAfterReadFailure(observedStartId: Int) {
        pauseUnfinished()
        main.post {
            if (!timedOut && !destroyed && observedStartId == latestStartId) {
                finish(observedStartId, notification(text("无法读取下载状态，请返回应用查看", "Unable to read download status. Open the app to check."), false))
            }
        }
    }

    private fun pauseUnfinished(): Boolean {
        // Query again after queued commands finish, so a task created just
        // before a timeout is included. No retries or new work are scheduled.
        try {
            var succeeded = true
            ComicDownloadSummary.read().tasks.filter { it.unfinished }.forEach {
                val result = JSONObject(Jni.invoke(JSONObject().put("method", "pause_download").put("params", it.id).toString()))
                if (result.getString("error_message").isNotEmpty()) succeeded = false
            }
            return succeeded
        } catch (_: Exception) {
            // The service must still stop within Android's timeout even if
            // storage is unavailable; the caller reports that pause failed.
            return false
        }
    }

    override fun onTimeout(startId: Int, fgsType: Int) {
        timedOut = true
        timeoutPauseInProgress = true
        polling?.cancel(false)
        polling = null
        worker.execute {
            val paused = pauseUnfinished()
            main.post {
                timeoutPauseInProgress = false
                publish(notification(if (paused) text("后台下载已暂停，请返回应用继续", "Background downloads paused. Open the app to resume.")
                    else text("后台服务已结束，未能暂停下载，请返回应用检查", "Background service ended; downloads could not be paused. Open the app to check."), false))
            }
        }
        stopForeground(STOP_FOREGROUND_REMOVE)
        foregroundStarted = false
        stopSelf()
    }

    override fun onDestroy() {
        destroyed = true
        polling?.cancel(false)
        polling = null
        worker.shutdown()
        super.onDestroy()
    }

    private fun text(zh: String, en: String) = DownloadNotifications.localized(this, zh, en)

    companion object {
        private const val NOTIFICATION_ID = 3201
        private const val ACTION_INVOKE = "com.jmcomic3.yee.COMIC_DOWNLOAD"
        private const val EXTRA_REQUEST = "request"
        private const val EXTRA_CALLBACK = "callback"
        // Accessed only on the main thread; cleanup detaches Activity callbacks
        // while the service and Rust work continue without that Activity.
        private val callbacks = mutableMapOf<String, (String) -> Unit>()
        private val main = Handler(Looper.getMainLooper())
        private var timeoutPauseInProgress = false

        fun enqueue(context: Context, request: String, callback: (String) -> Unit): String {
            // A timed-out service stops immediately, but its disk-backed pause
            // finishes on a worker. Do not let that older pause stop a new run.
            check(!timeoutPauseInProgress) { "Previous downloads are still pausing" }
            val token = UUID.randomUUID().toString()
            callbacks[token] = callback
            val intent = Intent(context, ComicDownloadService::class.java).setAction(ACTION_INVOKE)
                .putExtra(EXTRA_REQUEST, request).putExtra(EXTRA_CALLBACK, token)
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) context.startForegroundService(intent) else context.startService(intent)
            } catch (error: Exception) {
                callbacks.remove(token)
                throw error
            }
            return token
        }

        fun forgetCallback(token: String) { callbacks.remove(token) }

        private fun complete(token: String, response: String) {
            main.post { callbacks.remove(token)?.invoke(response) }
        }

        private fun failure(message: String): String = JSONObject().put("error_message", message).put("response_data", "").toString()
    }
}
