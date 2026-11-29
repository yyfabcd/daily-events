package dev.local.daily_events

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer

class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private var contents: ByteArray? = null
    private val limit = 32 * 1024 * 1024

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "daily_events/links")
            .setMethodCallHandler { call, result ->
                if (call.method != "open") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                try {
                    val uri = Uri.parse(call.arguments as String)
                    require(uri.scheme?.lowercase() in setOf("http", "https") && !uri.host.isNullOrBlank())
                    startActivity(Intent(Intent.ACTION_VIEW, uri).addCategory(Intent.CATEGORY_BROWSABLE))
                    result.success(null)
                } catch (e: Exception) {
                    result.error("open", "无法打开此网址", null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "daily_events/maps")
            .setMethodCallHandler { call, result ->
                if (call.method != "open") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val query = (call.arguments as? String)?.trim()
                if (query.isNullOrEmpty()) {
                    result.error("invalid", "地点不能为空", null)
                    return@setMethodCallHandler
                }
                try {
                    val uri = Uri.parse("geo:0,0?q=" + Uri.encode(query))
                    startActivity(Intent(Intent.ACTION_VIEW, uri))
                    result.success(null)
                } catch (e: ActivityNotFoundException) {
                    result.error("no_map", "未找到可用的地图应用", null)
                } catch (e: Exception) {
                    result.error("open", "无法打开地图应用", null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "daily_events/backup")
            .setMethodCallHandler { call, result ->
                if (pending != null) {
                    result.error("busy", "文件选择器已打开", null)
                    return@setMethodCallHandler
                }
                val saving = call.method == "save"
                if (!saving && call.method != "open") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                contents = if (saving) (call.arguments as String).toByteArray(Charsets.UTF_8) else null
                if ((contents?.size ?: 0) > limit) {
                    contents = null
                    result.error("size", "备份超过 32 MiB", null)
                    return@setMethodCallHandler
                }
                val intent = Intent(if (saving) Intent.ACTION_CREATE_DOCUMENT else Intent.ACTION_OPEN_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE)
                    .setType(if (saving) "application/json" else "*/*")
                if (saving) intent.putExtra(Intent.EXTRA_TITLE, "日常备份-" + System.currentTimeMillis() + ".json")
                pending = result
                try {
                    startActivityForResult(intent, if (saving) 6101 else 6102)
                } catch (e: Exception) {
                    pending = null
                    contents = null
                    result.error("picker", "无法打开系统文件选择器", null)
                }
            }
    }

    @Deprecated("Android activity result API")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != 6101 && requestCode != 6102) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = pending ?: return
        val bytes = contents
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            pending = null
            contents = null
            result.success(null)
            return
        }
        Thread {
            try {
                val value: Any = if (requestCode == 6101) {
                    requireNotNull(contentResolver.openOutputStream(uri, "wt")).use { it.write(requireNotNull(bytes)) }
                    true
                } else {
                    requireNotNull(contentResolver.openInputStream(uri)).use { input ->
                        val output = ByteArrayOutputStream()
                        val buffer = ByteArray(8192)
                        while (true) {
                            val read = input.read(buffer)
                            if (read < 0) break
                            require(output.size() + read <= limit) { "备份超过 32 MiB" }
                            output.write(buffer, 0, read)
                        }
                        Charsets.UTF_8.newDecoder().decode(ByteBuffer.wrap(output.toByteArray())).toString()
                    }
                }
                runOnUiThread { pending = null; contents = null; result.success(value) }
            } catch (e: Exception) {
                runOnUiThread { pending = null; contents = null; result.error("file", e.message, null) }
            }
        }.start()
    }
}
