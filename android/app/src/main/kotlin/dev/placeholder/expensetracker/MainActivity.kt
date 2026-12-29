package dev.placeholder.expensetracker

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.WindowManager.LayoutParams.FLAG_SECURE
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.util.UUID
import kotlin.concurrent.thread

// A FragmentActivity, because the system fingerprint prompt needs one.
class MainActivity : FlutterFragmentActivity() {
    private val shared = mutableListOf<Intent>()
    private val pictures get() = File(cacheDir, "shared")

    override fun onCreate(savedInstanceState: Bundle?) {
        // Left behind if the app was stopped before reading them.
        pictures.deleteRecursively()
        // Opening the app from recent apps, or Android restoring it, repeats the
        // last share. Only one still waiting, perhaps for an unlock, counts.
        val again = savedInstanceState != null || intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (!again || savedInstanceState?.getBoolean(WAITING) == true) keep(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        outState.putBoolean(WAITING, shared.isNotEmpty())
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.action == Intent.ACTION_SEND) setIntent(intent)
        keep(intent)
    }

    private fun keep(intent: Intent) {
        if (intent.action == Intent.ACTION_SEND) shared.add(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "expensetracker/device").setMethodCallHandler { call, result ->
            when (call.method) {
                "hidePreview" -> {
                    hidePreview(call.arguments as Boolean)
                    result.success(null)
                }
                "openSecuritySettings" -> {
                    startActivity(Intent(Settings.ACTION_SECURITY_SETTINGS))
                    result.success(null)
                }
                "hasShared" -> result.success(shared.isNotEmpty())
                "takeShared" -> takeShared(result)
                "leaveApp" -> {
                    moveTaskToBack(true)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun takeShared(result: MethodChannel.Result) {
        val intent = shared.removeFirstOrNull() ?: return result.success(null)
        if (intent.type?.startsWith("image/") != true) {
            val text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT) ?: ""
            return result.success(mapOf("text" to text.take(10_000).toString()))
        }
        @Suppress("DEPRECATION")
        val picture = intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
        // The other app may have to fetch it first.
        thread {
            val path = copy(picture)
            runOnUiThread { result.success(mapOf("picture" to path)) }
        }
    }

    /** A private copy, as the other app's permission does not last. Empty if it cannot be had. */
    private fun copy(picture: Uri?): String {
        // Only what another app hands over, never a path of our own files.
        if (picture?.scheme != "content") return ""
        val file = File(pictures, UUID.randomUUID().toString())
        return try {
            pictures.mkdirs()
            contentResolver.openInputStream(picture)!!.use { from ->
                file.outputStream().use { to ->
                    val part = ByteArray(64 * 1024)
                    var size = 0L
                    while (true) {
                        val n = from.read(part)
                        if (n < 0) break
                        size += n
                        if (size > 25_000_000) throw IOException("too large")
                        to.write(part, 0, n)
                    }
                }
            }
            file.path
        } catch (e: Exception) {
            file.delete()
            ""
        }
    }

    /** Older phones can only do this by also blocking screenshots. */
    private fun hidePreview(hide: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            setRecentsScreenshotEnabled(!hide)
        } else if (hide) {
            window.addFlags(FLAG_SECURE)
        } else {
            window.clearFlags(FLAG_SECURE)
        }
    }

    private companion object {
        const val WAITING = "sharedWaiting"
    }
}
