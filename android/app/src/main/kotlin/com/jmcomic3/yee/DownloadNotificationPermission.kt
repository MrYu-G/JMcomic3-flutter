package com.jmcomic3.yee

import android.Manifest
import android.app.Activity
import android.app.NotificationManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

class DownloadNotificationPermission(
    private val activity: Activity,
    messenger: BinaryMessenger,
) {
    private val channel = MethodChannel(messenger, "jmcomic3/download_notifications")
    private val preferences = activity.getSharedPreferences("download_notifications", Context.MODE_PRIVATE)
    private val pending = mutableListOf<MethodChannel.Result>()

    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method == "requestPermission") {
                call.argument<String>("locale")?.let { preferences.edit().putString("locale", it).apply() }
                request(result)
            } else result.notImplemented()
        }
    }

    private fun granted(): Boolean {
        val notificationsEnabled = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            activity.getSystemService(NotificationManager::class.java).areNotificationsEnabled()
        } else {
            true
        }
        return (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) &&
            notificationsEnabled
    }

    private fun request(result: MethodChannel.Result) {
        DownloadNotifications.ensureChannels(activity)
        if (granted() || Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success(granted())
            return
        }
        if (pending.isNotEmpty()) {
            pending.add(result)
            return
        }
        if (preferences.getBoolean("requested", false) || activity.isFinishing || activity.isDestroyed) {
            result.success(false)
            return
        }
        preferences.edit().putBoolean("requested", true).apply()
        pending.add(result)
        try {
            activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQUEST_CODE)
        } catch (_: Exception) {
            pending.clear()
            result.error("notification_permission", "Unable to request notification permission", null)
        }
    }

    fun onRequestPermissionsResult(requestCode: Int): Boolean {
        if (requestCode != REQUEST_CODE) return false
        val allowed = granted()
        val results = pending.toList()
        pending.clear()
        results.forEach { it.success(allowed) }
        return true
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        pending.forEach { it.success(false) }
        pending.clear()
    }

    companion object { private const val REQUEST_CODE = 3812 }
}
