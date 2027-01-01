package com.ayus.rupolog

import android.Manifest
import android.app.UiModeManager
import android.content.BroadcastReceiver
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Parcelable
import android.os.SystemClock
import android.provider.Settings
import android.view.WindowManager.LayoutParams.FLAG_SECURE
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import androidx.core.content.pm.ShortcutInfoCompat
import androidx.core.content.pm.ShortcutManagerCompat
import androidx.core.graphics.drawable.IconCompat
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

    /** What a Home Screen widget or an app icon shortcut was tapped for. The last tap counts. */
    private var asked: String? = null
    private var channel: MethodChannel? = null

    /** Who waits for the answer to Android's question about notifications. */
    private var mayNotify: MethodChannel.Result? = null
    private val askToNotify = registerForActivityResult(ActivityResultContracts.RequestPermission()) { yes ->
        mayNotify?.success(yes)
        mayNotify = null
    }
    private var leavingAt = -LEAVING_MS

    /**
     * Android says when home or recent apps is asked for. A screenshot also takes
     * the focus for a moment, but without this, so it does not cover the records.
     */
    private val leaving = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            val why = intent.getStringExtra("reason") ?: return
            if (listOf("recent", "home", "gesture").none { it in why }) return
            leavingAt = SystemClock.uptimeMillis()
            if (!hasWindowFocus()) front(false)
        }
    }

    private fun front(inFront: Boolean) {
        channel?.invokeMethod("front", inFront)
    }
    private val pictures get() = File(cacheDir, "shared")

    override fun onCreate(savedInstanceState: Bundle?) {
        // Left behind if the app was stopped before reading them.
        pictures.deleteRecursively()
        File(cacheDir, "copy").deleteRecursively()
        // Android starts a stopped app with its first intent again, so what was
        // still waiting, perhaps for an unlock, comes from the saved state.
        @Suppress("DEPRECATION")
        if (savedInstanceState != null) {
            savedInstanceState.getParcelableArrayList<Intent>(WAITING)?.let(shared::addAll)
            asked = savedInstanceState.getString(ASKED)
        } else if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0) {
            keep(intent)
        }
        super.onCreate(savedInstanceState)
        setShortcuts()
        @Suppress("DEPRECATION")
        ContextCompat.registerReceiver(this, leaving, IntentFilter(Intent.ACTION_CLOSE_SYSTEM_DIALOGS), ContextCompat.RECEIVER_EXPORTED)
    }

    /**
     * What holding the app icon offers. Not in the manifest: Android opens those by
     * closing the app first, which would lose a form being filled in.
     */
    private fun setShortcuts() {
        fun shortcut(asked: String, label: Int, icon: Int) = ShortcutInfoCompat.Builder(this, asked)
            .setShortLabel(getString(label))
            .setIcon(IconCompat.createWithResource(this, icon))
            .setIntent(Intent(this, MainActivity::class.java).setAction(ADD).putExtra(ASKED, asked))
        val all = listOf(
            shortcut("out", R.string.shortcut_out, R.drawable.s_out),
            shortcut("in", R.string.shortcut_in, R.drawable.s_in),
            shortcut("lent", R.string.shortcut_lent, R.drawable.s_lent),
        )
        ShortcutManagerCompat.setDynamicShortcuts(this, all.mapIndexed { i, s -> s.setRank(i).build() })
    }

    override fun onDestroy() {
        unregisterReceiver(leaving)
        super.onDestroy()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) front(true) else if (SystemClock.uptimeMillis() - leavingAt < LEAVING_MS) front(false)
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        outState.putParcelableArrayList(WAITING, ArrayList(shared))
        outState.putString(ASKED, asked)
    }

    /**
     * Another app came in front, for example in split screen.
     */
    override fun onTopResumedActivityChanged(isTopResumedActivity: Boolean) {
        super.onTopResumedActivityChanged(isTopResumedActivity)
        front(isTopResumedActivity)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        keep(intent)
    }

    /** Keeps only what is needed, small enough for the saved state. */
    @Suppress("DEPRECATION")
    private fun keep(intent: Intent) {
        if (intent.action == ADD) asked = intent.getStringExtra(ASKED)
        if (intent.action != Intent.ACTION_SEND) return
        val text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT) ?: ""
        val picture = if (intent.type?.startsWith("image/") == true) intent.getParcelableExtra<Parcelable>(Intent.EXTRA_STREAM) as? Uri ?: Uri.EMPTY else null
        shared.add(Intent().putExtra(Intent.EXTRA_TEXT, text.take(10_000).toString()).putExtra(Intent.EXTRA_STREAM, picture))
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val device = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "expensetracker/device")
        channel = device
        device.setMethodCallHandler { call, result ->
            when (call.method) {
                "hidePreview" -> {
                    hidePreview(call.arguments as Boolean)
                    result.success(null)
                }
                "openSecuritySettings" -> {
                    startActivity(Intent(Settings.ACTION_SECURITY_SETTINGS))
                    result.success(null)
                }
                "appearance" -> {
                    // Kept by Android, which then opens the app in the same colour.
                    if (Build.VERSION.SDK_INT >= 31) {
                        getSystemService(UiModeManager::class.java).setApplicationNightMode(
                            when (call.arguments) {
                                "dark" -> UiModeManager.MODE_NIGHT_YES
                                "same" -> UiModeManager.MODE_NIGHT_AUTO
                                else -> UiModeManager.MODE_NIGHT_NO
                            },
                        )
                    }
                    result.success(null)
                }
                "hasShared" -> result.success(shared.isNotEmpty() || asked != null)
                "takeAsked" -> {
                    result.success(asked)
                    asked = null
                }
                "widgets" -> {
                    Widget.show(applicationContext, call.arguments<Map<String, Any>>()!!)
                    result.success(null)
                }
                "reminders" -> {
                    Reminders.run(applicationContext, call.arguments as String)
                    result.success(null)
                }
                "mayNotify" -> if (Build.VERSION.SDK_INT < 33 || NotificationManagerCompat.from(this).areNotificationsEnabled()) {
                    result.success(NotificationManagerCompat.from(this).areNotificationsEnabled())
                } else {
                    mayNotify?.success(false)
                    mayNotify = result
                    askToNotify.launch(Manifest.permission.POST_NOTIFICATIONS)
                }
                "takeShared" -> takeShared(result)
                "shareApp" -> share(result, "application/vnd.android.package-archive", "Share Rupolog") {
                    // The installed app file itself, under a name people recognise.
                    File(File(cacheDir, "apk").apply { mkdirs() }, "Rupolog.apk").also { File(applicationInfo.sourceDir).copyTo(it, overwrite = true) }
                }
                "saveCopy" -> {
                    val name = call.argument<String>("name")!!
                    share(result, if (name.endsWith(".pdf")) "application/pdf" else "text/csv", "Save or send") {
                        File(File(cacheDir, "copy").apply { mkdirs() }, name).also { it.writeBytes(call.argument<ByteArray>("bytes")!!) }
                    }
                }
                "leaveApp" -> {
                    moveTaskToBack(true)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /** Offers a file to other apps, such as Files, Drive or WhatsApp. */
    private fun share(result: MethodChannel.Result, type: String, title: String, make: () -> File) = thread {
        val sent = try {
            val uri = FileProvider.getUriForFile(this, "$packageName.share", make())
            val send = Intent(Intent.ACTION_SEND)
                .setType(type)
                .putExtra(Intent.EXTRA_STREAM, uri)
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            send.clipData = ClipData.newRawUri(title, uri)
            runOnUiThread { startActivity(Intent.createChooser(send, title)) }
            true
        } catch (e: Exception) {
            false
        }
        runOnUiThread { result.success(sent) }
    }

    private fun takeShared(result: MethodChannel.Result) {
        val next = shared.removeFirstOrNull() ?: return result.success(null)
        @Suppress("DEPRECATION")
        val picture = next.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
            ?: return result.success(mapOf("text" to next.getStringExtra(Intent.EXTRA_TEXT)))
        // The other app may have to fetch it first.
        thread {
            val path = copy(picture)
            runOnUiThread { result.success(mapOf("picture" to path)) }
        }
    }

    /** A private copy, as the other app's permission does not last. Empty if it cannot be had. */
    private fun copy(picture: Uri): String {
        // Only what another app hands over, never a path of our own files.
        if (picture.scheme != "content") return ""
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
        const val LEAVING_MS = 4000L
    }
}
