package com.easydeals.app

import android.Manifest
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    private var permResult: MethodChannel.Result? = null
    private var fileResult: MethodChannel.Result? = null

    private val needed = buildList {
        add(Manifest.permission.READ_CALL_LOG)
        add(Manifest.permission.READ_PHONE_STATE)
        if (Build.VERSION.SDK_INT >= 33) add(Manifest.permission.POST_NOTIFICATIONS)
    }

    private fun missing() = needed.filter { checkSelfPermission(it) != PackageManager.PERMISSION_GRANTED }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "easydeals/phone").setMethodCallHandler { c, r ->
            when (c.method) {
                "hasPermission" -> r.success(missing().isEmpty())
                "requestPermission" -> askPermission(r)
                "sync" -> sync(c, r)
                "saveFile" -> saveFile(c, r)
                "pickFiles" -> pickFiles(c.argument<Boolean>("many") == true, r)
                "logout" -> {
                    CallSync.logout(this)
                    r.success(null)
                }
                else -> r.notImplemented()
            }
        }
    }

    private fun askPermission(r: MethodChannel.Result) {
        val m = missing()
        if (m.isEmpty()) return r.success(true)
        permResult?.success(false)
        permResult = r
        val sp = getSharedPreferences("app", 0)
        if (sp.getBoolean("asked", false) && m.none { shouldShowRequestPermissionRationale(it) }) {
            // Android does not ask again after two refusals: open the app's settings page instead.
            startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null)))
            permResult = null
            return r.success(false)
        }
        sp.edit().putBoolean("asked", true).apply()
        requestPermissions(m.toTypedArray(), 7)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 7) {
            permResult?.success(missing().isEmpty())
            permResult = null
        }
    }

    private fun sync(c: MethodCall, r: MethodChannel.Result) {
        if (checkSelfPermission(Manifest.permission.READ_CALL_LOG) != PackageManager.PERMISSION_GRANTED) return r.success(null)
        val token = c.argument<String>("token")!!
        val uid = c.argument<String>("uid")!!
        val url = c.argument<String>("url")!!
        val key = c.argument<String>("key")!!
        val app = applicationContext
        thread {
            try {
                CallSync.run(app, token, uid, url, key)
                runOnUiThread { r.success(null) }
            } catch (e: Exception) {
                runOnUiThread { r.error("sync", e.message, null) }
            }
        }
    }

    private fun saveFile(c: MethodCall, r: MethodChannel.Result) {
        val name = c.argument<String>("name")!!.replace(Regex("[/\\\\]"), "_")
        val mime = c.argument<String>("mime")!!
        val data = c.argument<ByteArray>("data")!!
        thread {
            val ok = try {
                if (Build.VERSION.SDK_INT >= 29) {
                    val cv = ContentValues()
                    cv.put(MediaStore.Downloads.DISPLAY_NAME, name)
                    cv.put(MediaStore.Downloads.MIME_TYPE, mime)
                    cv.put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
                    val u = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, cv)!!
                    contentResolver.openOutputStream(u)!!.use { it.write(data) }
                } else {
                    File(getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS), name).writeBytes(data)
                }
                true
            } catch (_: Exception) {
                false
            }
            runOnUiThread { r.success(ok) }
        }
    }

    private fun pickFiles(many: Boolean, r: MethodChannel.Result) {
        fileResult?.success(emptyList<String>())
        fileResult = r
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(
                Intent(Intent.ACTION_GET_CONTENT).setType("*/*").addCategory(Intent.CATEGORY_OPENABLE).putExtra(Intent.EXTRA_ALLOW_MULTIPLE, many), 9
            )
        } catch (_: Exception) {
            fileResult = null
            r.success(emptyList<String>())
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != 9) {
            @Suppress("DEPRECATION")
            return super.onActivityResult(requestCode, resultCode, data)
        }
        val out = ArrayList<String>()
        if (resultCode == RESULT_OK && data != null) {
            val clip = data.clipData
            if (clip != null) for (i in 0 until clip.itemCount) out.add(clip.getItemAt(i).uri.toString())
            else data.data?.let { out.add(it.toString()) }
        }
        fileResult?.success(out)
        fileResult = null
    }
}
