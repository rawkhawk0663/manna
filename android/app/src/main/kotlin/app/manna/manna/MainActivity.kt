package app.manna.manna

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Telephony
import android.telecom.TelecomManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.time.ZoneId
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    /** Die App, die gerade geöffnet werden sollte. */
    private var blockedApp: String? = null
    private var askedNotify = false

    override fun onCreate(savedInstanceState: Bundle?) {
        blockedApp = intent?.getStringExtra(BLOCKED)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        blockedApp = intent.getStringExtra(BLOCKED)
        channel?.invokeMethod("changed", state())
    }

    override fun onResume() {
        super.onResume()
        LockService.start(this)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "manna/lock").also { ch ->
            ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    "state" -> result.success(state())
                    "save" -> {
                        LockStore.update(this) { s, _, _ ->
                            s.copy(
                                enabled = call.argument<Boolean>("enabled") ?: s.enabled,
                                blocked = call.argument<List<String>>("blocked")?.toSet() ?: s.blocked,
                                readers = call.argument<List<String>>("readers")?.toSet() ?: s.readers,
                                goalSec = call.argument<Int>("goalSec") ?: s.goalSec,
                                freeMinutes = call.argument<Int>("freeMinutes") ?: s.freeMinutes,
                            )
                        }
                        LockService.start(this)
                        result.success(state())
                    }
                    "read" -> {
                        LockStore.update(this) { s, now, zone -> LockRules.addReading(s, call.arguments as Int, now, zone) }
                        result.success(state())
                    }
                    "emergency" -> {
                        LockStore.update(this) { s, now, zone -> LockRules.useEmergency(s, now, zone) }
                        result.success(state())
                    }
                    "look" -> {
                        LockStore.setLook(
                            this, call.argument("wholeChapter"), call.argument("textSize"), call.argument("theme"),
                            call.argument("motion"), call.argument("language"),
                        )
                        // Damit die Benachrichtigung die Sprache gleich mitwechselt.
                        if (call.hasArgument("language")) LockService.start(this)
                        result.success(state())
                    }
                    "story" -> {
                        LockStore.setStory(this, call.argument<String>("story")!!)
                        call.argument<Int>("verse")?.let { LockStore.setPosition(this, it) }
                        result.success(state())
                    }
                    "position" -> { LockStore.setPosition(this, call.arguments as Int); result.success(state()) }
                    "part" -> { LockStore.setDone(this, call.arguments as String); result.success(state()) }
                    "marks" -> { LockStore.setMarks(this, call.arguments<List<String>>()!!); result.success(state()) }
                    "openReader" -> {
                        val id = call.arguments as String
                        if (id in LockStore.load(this).readers) packageManager.getLaunchIntentForPackage(id)?.let { startActivity(it) }
                        result.success(null)
                    }
                    "ask" -> { ask(call.arguments as String); result.success(null) }
                    "openBlocked" -> {
                        val open = blockedApp?.let { packageManager.getLaunchIntentForPackage(it) }
                        blockedApp = null
                        if (open != null) startActivity(open) else moveTaskToBack(true)
                        result.success(null)
                    }
                    "goHome" -> {
                        blockedApp = null
                        startActivity(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                        result.success(null)
                    }
                    "apps" -> thread {
                        val list = try { apps() } catch (e: Exception) { null }
                        runOnUiThread {
                            if (list != null) result.success(list) else result.error("apps", "Apps nicht lesbar", null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun label(pkg: String): String? = try {
        packageManager.getApplicationLabel(packageManager.getApplicationInfo(pkg, 0)).toString()
    } catch (e: PackageManager.NameNotFoundException) { null }

    private fun state(): Map<String, Any?> {
        val now = System.currentTimeMillis()
        val zone = ZoneId.systemDefault()
        val s = LockRules.roll(LockStore.load(this), now, zone)
        return mapOf(
            "enabled" to s.enabled,
            "blocked" to s.blocked.toList(),
            "readers" to (s.readers - s.blocked).mapNotNull { id -> label(id)?.let { mapOf("id" to id, "name" to it) } },
            "goalSec" to s.goalSec,
            "freeMinutes" to s.freeMinutes,
            "readSec" to s.readSec,
            "locked" to LockRules.isLocked(s, now),
            "free" to LockRules.isFree(s, now),
            "openUntil" to LockRules.openUntil(s, now),
            "emergencyLeft" to LockRules.emergencyLeft(s, now, zone),
            "blockedApp" to blockedApp?.let { label(it) },
            "story" to LockStore.story(this),
            "position" to LockStore.position(this),
            "places" to LockStore.places(this),
            "marks" to LockStore.marks(this),
            "done" to LockStore.done(this).toList(),
            "usage" to Permissions.usage(this),
            "overlay" to Permissions.overlay(this),
            "notify" to Permissions.notify(this),
            "battery" to Permissions.battery(this),
            "powerSave" to getSystemService(PowerManager::class.java).isPowerSaveMode,
        ) + LockStore.look(this)
    }

    private fun ask(kind: String) {
        // Beim ersten Mal fragt Android direkt, danach geht es nur noch über die Einstellungen.
        if (kind == "notify" && Build.VERSION.SDK_INT >= 33 && !askedNotify) {
            askedNotify = true
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1)
            return
        }
        try { startActivity(Permissions.settingsFor(this, kind)) }
        catch (e: Exception) { startActivity(Permissions.settingsFor(this, "app")) }
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, permissions, results)
        channel?.invokeMethod("changed", state())
    }

    /** Alle Apps mit Symbol. Telefon, SMS, Einstellungen und Startbildschirm fehlen: Sie bleiben immer frei. */
    private fun apps(): List<Map<String, Any?>> {
        val pm = packageManager
        val home = pm.queryIntentActivities(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME), 0)
            .map { it.activityInfo.packageName }
        val always = home.toMutableSet().apply {
            add(packageName)
            add("com.android.settings")
            getSystemService(TelecomManager::class.java)?.defaultDialerPackage?.let { add(it) }
            Telephony.Sms.getDefaultSmsPackage(this@MainActivity)?.let { add(it) }
        }
        return pm.queryIntentActivities(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER), 0)
            .distinctBy { it.activityInfo.packageName }
            .filter { it.activityInfo.packageName !in always }
            .map {
                val size = 96
                val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
                it.loadIcon(pm).apply { setBounds(0, 0, size, size) }.draw(Canvas(bmp))
                val png = ByteArrayOutputStream().also { o -> bmp.compress(Bitmap.CompressFormat.PNG, 100, o) }
                mapOf("id" to it.activityInfo.packageName, "name" to it.loadLabel(pm).toString(), "icon" to png.toByteArray())
            }
    }

    companion object { const val BLOCKED = "gesperrt" }
}
