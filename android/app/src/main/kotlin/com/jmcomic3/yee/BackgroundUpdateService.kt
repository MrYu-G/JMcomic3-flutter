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
import java.util.concurrent.Executors

/** Owns the transfer, checksum and temporary file independently of Flutter UI. */
class BackgroundUpdateService : Service() {
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private lateinit var store: BackgroundUpdateStore
    private lateinit var state: BackgroundUpdateState
    @Volatile private var cancelled = false
    @Volatile private var timedOut = false
    private lateinit var transfer: UpdatePackageTransfer
    private var destroyed = false
    private var started = false

    override fun onCreate() {
        super.onCreate()
        instance = this
        store = BackgroundUpdateStore(this)
        DownloadNotifications.ensureChannels(this)
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun startForegroundCompat(notification: Notification) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
        } else {
            startForeground(ID, notification)
        }
    }

    private fun placeholderNotification(): Notification {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, DownloadNotifications.CHANNEL_UPDATES)
        } else {
            @Suppress("DEPRECATION") Notification.Builder(this)
        }
        return builder.setSmallIcon(android.R.drawable.stat_sys_download)
            .setContentTitle(DownloadNotifications.localized(this, "应用更新", "App update"))
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_PROGRESS)
            .build()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        starting = false
        if (started) return START_NOT_STICKY
        val pending = store.read()
        if (pending == null || !pending.active) {
            // Promote briefly before stopping when startForegroundService was
            // followed by an immediate cancel before onStartCommand ran.
            try {
                startForegroundCompat(placeholderNotification())
                stopForeground(STOP_FOREGROUND_REMOVE)
            } catch (_: Exception) {
                // Best-effort foreground acknowledgement on an already-cancelled start.
            }
            stopSelf(startId)
            return START_NOT_STICKY
        }
        started = true
        state = pending
        try {
            startForegroundCompat(notification(state))
        } catch (_: Exception) {
            state = state.copy(status = "failed")
            store.write(state)
            stopSelf(startId)
            return START_NOT_STICKY
        }
        val spec = state.spec
        transfer = UpdatePackageTransfer(spec, spec.directory(this))
        worker.execute {
            try {
                transfer.download(::publish)
                finish("ready", spec.size)
            } catch (_: Exception) {
                finish(if (cancelled && !timedOut) "cancelled" else "failed")
            }
        }
        return START_NOT_STICKY
    }

    private fun text(zh: String, en: String): String = if (state.spec.locale == "zh") zh else en

    private fun formatProgress(received: Long, total: Long): String {
        val percent = if (total > 0) ((received * 100) / total).toInt().coerceIn(0, 100) else 0
        return if (total >= 1024L * 1024L) {
            val receivedMb = received.toDouble() / (1024.0 * 1024.0)
            val totalMb = total.toDouble() / (1024.0 * 1024.0)
            String.format(java.util.Locale.US, "%d%% · %.1f / %.1f MB", percent, receivedMb, totalMb)
        } else {
            "$percent% · ${received / 1024} / ${total / 1024} KB"
        }
    }

    private fun notification(value: BackgroundUpdateState): Notification {
        val open = Intent(this, MainActivity::class.java).apply {
            action = OPEN_UPDATE
            addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        val click = PendingIntent.getActivity(this, ID, open,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, DownloadNotifications.CHANNEL_UPDATES)
        } else {
            @Suppress("DEPRECATION") Notification.Builder(this)
        }
        val content = when (value.status) {
            "verifying" -> text("正在校验安装包", "Verifying package")
            "ready" -> text("更新已就绪，点击安装", "Update ready. Tap to install")
            "failed" -> text("下载未完成，点击重试", "Download incomplete. Tap to retry")
            else -> formatProgress(value.received, value.spec.size)
        }
        val icon = if (value.active) {
            android.R.drawable.stat_sys_download
        } else {
            android.R.drawable.stat_sys_download_done
        }
        builder.setSmallIcon(icon)
            .setContentTitle(text("应用更新", "App update") + " ${value.spec.version}")
            .setContentText(content).setContentIntent(click).setOnlyAlertOnce(true)
            .setOngoing(value.active).setAutoCancel(!value.active)
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
        if (value.active) {
            val percent = if (value.spec.size > 0) {
                (value.received * 100 / value.spec.size).toInt().coerceIn(0, 100)
            } else 0
            builder.setProgress(100, percent, value.status == "verifying")
        }
        return builder.build()
    }

    private fun publish(status: String, received: Long) {
        main.post {
            if (destroyed || cancelled || timedOut) return@post
            state = state.copy(status = status, received = received)
            store.write(state)
            getSystemService(NotificationManager::class.java).notify(ID, notification(state))
        }
    }

    private fun finish(status: String, received: Long? = null) {
        main.post {
            if (destroyed) return@post
            val finalStatus = when {
                timedOut -> "failed"
                cancelled -> "cancelled"
                else -> status
            }
            if (finalStatus == "cancelled") {
                state.spec.file(this).delete()
                state.spec.directory(this).delete()
            }
            state = state.copy(status = finalStatus, received = received ?: state.received)
            store.write(state)
            stopForeground(STOP_FOREGROUND_DETACH)
            val notifications = getSystemService(NotificationManager::class.java)
            if (finalStatus == "cancelled") notifications.cancel(ID)
            else notifications.notify(ID, notification(state))
            stopSelf()
        }
    }

    private fun cancelTransfer() {
        cancelled = true
        if (::transfer.isInitialized) transfer.cancel()
    }

    override fun onTimeout(startId: Int, fgsType: Int) {
        timedOut = true
        if (::transfer.isInitialized) transfer.cancel()
        stopForeground(STOP_FOREGROUND_REMOVE)
        if (started) {
            state = state.copy(status = "failed")
            store.write(state)
            getSystemService(NotificationManager::class.java).notify(ID, notification(state))
        }
        stopSelf()
    }

    override fun onDestroy() {
        destroyed = true
        cancelTransfer()
        worker.shutdownNow()
        main.removeCallbacksAndMessages(null)
        if (started && state.active) store.write(state.copy(status = "failed"))
        instance = null
        starting = false
        super.onDestroy()
    }

    companion object {
        const val OPEN_UPDATE = "com.jmcomic3.yee.OPEN_UPDATE"
        private const val ID = 3202
        private var instance: BackgroundUpdateService? = null
        private var starting = false
        private val running: Boolean get() = instance != null || starting

        fun status(context: Context): BackgroundUpdateState? {
            val store = BackgroundUpdateStore(context)
            val state = store.read() ?: return null
            // Process death cannot turn a partial file into a verified update.
            if ((!running && state.active) ||
                (state.status == "ready" && !state.spec.file(context).isFile)) {
                return state.copy(status = "failed").also(store::write)
            }
            return state
        }

        fun start(context: Context, spec: UpdatePackageSpec, retry: Boolean): BackgroundUpdateState {
            val store = BackgroundUpdateStore(context)
            val previous = status(context)
            val same = previous?.spec?.sha256 == spec.sha256 && previous.spec.name == spec.name
            if (same && (previous.status == "ready" ||
                    (previous.active && running) || (previous.status == "failed" && !retry))) return previous
            check(!running) { "Another update is downloading" }
            if (previous != null) {
                // Only this updater's validated, task-owned cache directory is removed.
                previous.spec.directory(context).deleteRecursively()
            }
            val state = BackgroundUpdateState(spec, "downloading", 0)
            store.write(state)
            starting = true
            try {
                val intent = Intent(context, BackgroundUpdateService::class.java)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) context.startForegroundService(intent)
                else context.startService(intent)
            } catch (error: Exception) {
                starting = false
                store.write(state.copy(status = "failed"))
                throw error
            }
            return state
        }

        fun cancel(context: Context) {
            val store = BackgroundUpdateStore(context)
            store.read()?.let { store.write(it.copy(status = "cancelled")) }
            val active = instance
            if (active != null) {
                active.cancelTransfer()
            } else {
                store.read()?.let {
                    it.spec.directory(context).deleteRecursively()
                    store.write(it.copy(status = "cancelled"))
                }
                context.getSystemService(NotificationManager::class.java).cancel(ID)
            }
        }
    }
}
