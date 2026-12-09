package com.jmcomic3.yee

import opensource.jenny.Jni
import org.json.JSONObject

data class ComicDownloadTask(
    val id: Long,
    val status: Int,
    val downloadedPages: Long,
    val totalPages: Long,
    val totalKnown: Boolean,
    val hasError: Boolean,
) {
    val unfinished: Boolean get() = status == 0 || status == 2
}

data class ComicDownloadSummary(val workerRunning: Boolean, val tasks: List<ComicDownloadTask>) {
    companion object {
        fun read(): ComicDownloadSummary {
            val response = JSONObject(Jni.invoke("{\"method\":\"download_notification_summary\",\"params\":\"\"}"))
            val error = response.getString("error_message")
            check(error.isEmpty()) { error }
            val data = JSONObject(response.getString("response_data"))
            val tasks = data.getJSONArray("tasks")
            return ComicDownloadSummary(data.getBoolean("worker_running"), List(tasks.length()) { index ->
                val task = tasks.getJSONObject(index)
                ComicDownloadTask(
                    task.getLong("id"), task.getInt("status"), task.getLong("downloaded_pages"),
                    task.getLong("total_pages"), task.getBoolean("total_known"), task.getBoolean("has_error"),
                )
            })
        }
    }
}
