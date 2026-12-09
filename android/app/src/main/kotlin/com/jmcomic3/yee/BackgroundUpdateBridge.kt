package com.jmcomic3.yee

import android.app.Activity
import android.content.Intent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

class BackgroundUpdateBridge(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "jmcomic3/background_update")

    init {
        onIntent(activity.intent)
        channel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "start" -> {
                        val args = call.arguments as? Map<*, *> ?: error("Missing update metadata")
                        val spec = UpdatePackageSpec.parse(JSONObject(args))
                        result.success(BackgroundUpdateService.start(activity, spec, args["retry"] == true).platform(activity))
                    }
                    "status" -> result.success(BackgroundUpdateService.status(activity)?.platform(activity))
                    "cancel" -> {
                        BackgroundUpdateService.cancel(activity)
                        result.success(null)
                    }
                    "takeOpenRequest" -> {
                        val requested = BackgroundUpdateStore(activity).takeOpenRequest()
                        result.success(if (requested) BackgroundUpdateService.status(activity)?.platform(activity) else null)
                    }
                    else -> result.notImplemented()
                }
            } catch (_: Exception) {
                result.error("background_update", "Unable to access background update", null)
            }
        }
    }

    fun onIntent(intent: Intent?) {
        if (intent?.action == BackgroundUpdateService.OPEN_UPDATE) {
            BackgroundUpdateStore(activity).requestOpen()
            // A recreated Activity must not replay an already consumed tap.
            intent.action = Intent.ACTION_MAIN
            // Notify a mounted Flutter UI immediately when the Activity is
            // already in the foreground and onResume will not fire again.
            channel.invokeMethod("openRequested", null)
        }
    }

    fun dispose() { channel.setMethodCallHandler(null) }
}
