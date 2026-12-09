package com.jmcomic3.yee

import android.content.Context
import org.json.JSONObject
import java.io.File
import java.net.URI

/** Only canonical release metadata crosses this persisted native boundary. */
data class UpdatePackageSpec(
    val version: String,
    val name: String,
    val url: String,
    val size: Long,
    val sha256: String,
    val locale: String,
) {
    fun json(): JSONObject = JSONObject().apply {
        put("version", version)
        put("name", name)
        put("url", url)
        put("size", size)
        put("sha256", sha256)
        put("locale", locale)
    }

    fun directory(context: Context) = File(context.cacheDir, "jmcomic3-update-$sha256")
    fun file(context: Context) = File(directory(context), name)

    companion object {
        private const val REPOSITORY = "MrYu-G/JMcomic3-flutter"
        fun parse(value: JSONObject): UpdatePackageSpec = validated(
            version = value.getString("version"),
            name = value.getString("name"),
            url = value.getString("url"),
            size = value.getLong("size"),
            sha256 = value.getString("sha256"),
            locale = value.getString("locale"),
        )

        fun validated(
            version: String,
            name: String,
            url: String,
            size: Long,
            sha256: String,
            locale: String,
        ): UpdatePackageSpec {
            require(version.matches(Regex("v[0-9]+\\.[0-9]+\\.[0-9]+(?:\\+[0-9]+)?")))
            require(name in listOf("Jmcomic3-arm64-v8a-$version.apk", "Jmcomic3-armeabi-v7a-$version.apk"))
            require(size > 0 && sha256.matches(Regex("[a-f0-9]{64}")))
            val uri = URI(url)
            require(isHttpsHost(uri, "github.com") && uri.rawQuery == null &&
                uri.path == "/$REPOSITORY/releases/download/$version/$name")
            require(locale == "zh" || locale == "en")
            return UpdatePackageSpec(version, name, url, size, sha256, locale)
        }

        fun allowedRedirect(uri: URI): Boolean =
            isHttpsHost(uri, "release-assets.githubusercontent.com") ||
                isHttpsHost(uri, "objects.githubusercontent.com")

        private fun isHttpsHost(uri: URI, host: String): Boolean =
            uri.scheme == "https" && uri.host == host && uri.rawUserInfo == null &&
                (uri.port == -1 || uri.port == 443) && uri.rawFragment == null
    }
}

data class BackgroundUpdateState(
    val spec: UpdatePackageSpec,
    val status: String,
    val received: Long,
) {
    val active: Boolean get() = status == "downloading" || status == "verifying"
    fun json(): JSONObject = spec.json().apply {
        put("status", status)
        put("received", received)
    }
    fun platform(context: Context): Map<String, Any> = mutableMapOf<String, Any>(
        "version" to spec.version, "name" to spec.name, "url" to spec.url,
        "size" to spec.size, "sha256" to spec.sha256, "locale" to spec.locale,
        "status" to status, "received" to received,
    ).apply {
        if (status == "ready") put("path", spec.file(context).absolutePath)
    }
}

class BackgroundUpdateStore(context: Context) {
    private val preferences = context.getSharedPreferences("background_update", Context.MODE_PRIVATE)

    fun read(): BackgroundUpdateState? {
        val raw = preferences.getString("task", null) ?: return null
        val json = JSONObject(raw)
        val status = json.getString("status")
        require(status in listOf("downloading", "verifying", "ready", "failed", "cancelled"))
        val spec = UpdatePackageSpec.parse(json)
        val received = json.getLong("received")
        require(received in 0..spec.size)
        return BackgroundUpdateState(spec, status, received)
    }

    fun write(value: BackgroundUpdateState) {
        preferences.edit().putString("task", value.json().toString()).apply()
    }

    fun requestOpen() { preferences.edit().putBoolean("open_requested", true).apply() }
    fun takeOpenRequest(): Boolean {
        val value = preferences.getBoolean("open_requested", false)
        if (value) preferences.edit().putBoolean("open_requested", false).apply()
        return value
    }
}
