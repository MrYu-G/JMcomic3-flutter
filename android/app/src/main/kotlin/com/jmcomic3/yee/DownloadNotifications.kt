package com.jmcomic3.yee

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.os.Build

object DownloadNotifications {
    const val CHANNEL_COMICS = "comic_downloads"
    const val CHANNEL_UPDATES = "app_updates"

    fun localized(context: Context, zh: String, en: String, localeCode: String? = null): String {
        val systemLanguage = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            context.resources.configuration.locales[0].language
        } else {
            @Suppress("DEPRECATION")
            context.resources.configuration.locale.language
        }
        val language = localeCode ?: context.getSharedPreferences("download_notifications", Context.MODE_PRIVATE)
            .getString("locale", null) ?: systemLanguage
        return if (language.startsWith("zh")) zh else en
    }

    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannels(listOf(
            NotificationChannel(CHANNEL_COMICS, localized(context, "漫画下载", "Comic downloads"), NotificationManager.IMPORTANCE_LOW),
            NotificationChannel(CHANNEL_UPDATES, localized(context, "应用更新", "App updates"), NotificationManager.IMPORTANCE_LOW),
        ))
    }
}
