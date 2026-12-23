package app.manna.manna

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.PowerManager
import android.os.SystemClock
import android.util.Log

/**
 * Läuft im Hintergrund und schaut, welche App vorne ist. Ist sie gesperrt,
 * kommt Manna nach vorne. Bei ausgeschaltetem Bildschirm macht er Pause.
 */
class LockService : Service() {
    private lateinit var thread: HandlerThread
    private lateinit var handler: Handler
    private val tracker = ForegroundTracker()
    private val reader = ReaderClock()
    private var shownLeft = 0
    private var seenUntil = 0L
    private var lastLaunch = 0L
    private var warnedFor = 0L
    private var shownReady: Boolean? = null

    private val screen = object : BroadcastReceiver() {
        override fun onReceive(c: Context, i: Intent) {
            handler.removeCallbacks(loop)
            if (i.action == Intent.ACTION_SCREEN_ON) handler.post(loop)
        }
    }

    private val loop = object : Runnable {
        override fun run() {
            val next = try { tick() } catch (e: Exception) { Log.w(TAG, "Prüfung fehlgeschlagen", e); 2000L }
            if (next > 0) handler.postDelayed(this, next)
        }
    }

    private fun tr(german: String, english: String) = LockStore.tr(this, german, english)

    override fun onBind(intent: Intent?) = null

    override fun onCreate() {
        super.onCreate()
        thread = HandlerThread("sperre").apply { start() }
        handler = Handler(thread.looper)
        registerReceiver(screen, IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_ON)
            addAction(Intent.ACTION_SCREEN_OFF)
        })
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // Hier und nicht in onCreate, damit die Namen einem Sprachwechsel folgen.
        val nm = getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(NotificationChannel(RUNNING, tr("Sperre läuft", "Lock is running"), NotificationManager.IMPORTANCE_LOW))
        nm.createNotificationChannel(NotificationChannel(WARNING, tr("Hinweise", "Reminders"), NotificationManager.IMPORTANCE_HIGH))
        // Android verlangt die Benachrichtigung sofort, auch wenn der Dienst gleich wieder endet.
        val n = running(Permissions.ready(this))
        if (Build.VERSION.SDK_INT >= 34) startForeground(1, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        else startForeground(1, n)
        handler.removeCallbacks(loop)
        if (getSystemService(PowerManager::class.java).isInteractive) handler.post(loop)
        return START_STICKY
    }

    override fun onDestroy() {
        unregisterReceiver(screen)
        thread.quitSafely()
        super.onDestroy()
    }

    /** Prüft einmal und sagt, in wie vielen Millisekunden wieder. 0 = aufhören. */
    private fun tick(): Long {
        var s = LockStore.load(this)
        if (!s.enabled) { stopSelf(); return 0 }

        val ready = Permissions.ready(this)
        if (ready != shownReady) {
            shownReady = ready
            getSystemService(NotificationManager::class.java).notify(1, running(ready))
        }
        if (!ready) return 5000

        readEvents()
        val now = System.currentTimeMillis()
        val visible = tracker.packages()
        val hit = visible.firstOrNull { it in s.blocked }
        s = countReader(s, visible, now)
        val until = LockRules.openUntil(s, now)

        if (LockRules.isLocked(s, now)) {
            if (hit != null) showLock(hit)
            return 500
        }
        val left = until - now
        if (hit != null && left in 1..LockRules.WARN_MS && warnedFor != until) {
            warnedFor = until
            warn()
        }
        return 1000
    }

    /** Zählt die Zeit in anderen Bibel-Apps und zeigt sie in der Benachrichtigung. */
    private fun countReader(state: LockState, visible: Set<String>, now: Long): LockState {
        val reading = LockRules.isReading(state, visible, now)
        val sec = reader.tick(reading, SystemClock.elapsedRealtime())
        val s = if (sec == 0) state else LockStore.update(this) { s, t, zone -> LockRules.addReading(s, sec, t, zone) }
        val left = if (reading && !LockRules.isFree(s, now)) (s.goalSec - s.readSec + 59) / 60 else 0
        val nm = getSystemService(NotificationManager::class.java)
        if (left != shownLeft) {
            shownLeft = left
            nm.notify(1, running(true))
        }
        if (reading && LockRules.isFree(s, now)) nm.notify(3, note(tr("Fertig gelesen", "Reading done"), tr("Deine Apps sind jetzt offen", "Your apps are open now"), 30_000))
        return s
    }

    private fun readEvents() {
        val now = System.currentTimeMillis()
        val boot = now - SystemClock.elapsedRealtime()
        // Etwas überlappen: Meldungen treffen manchmal verspätet ein.
        val from = if (seenUntil == 0L) maxOf(boot, now - 12 * 3600_000L) else minOf(seenUntil, now) - 3000
        if (seenUntil == 0L) tracker.clear()
        val events = getSystemService(UsageStatsManager::class.java).queryEvents(from, now + 1000) ?: return
        val e = UsageEvents.Event()
        while (events.hasNextEvent()) {
            events.getNextEvent(e)
            val pkg = e.packageName ?: continue
            val cls = e.className ?: ""
            when (e.eventType) {
                RESUMED -> tracker.resumed(pkg, cls)
                PAUSED, STOPPED -> tracker.gone(pkg, cls)
            }
        }
        seenUntil = now
    }

    private fun showLock(pkg: String) {
        val t = SystemClock.elapsedRealtime()
        if (t - lastLaunch < 1500) return
        lastLaunch = t
        startActivity(
            Intent(this, MainActivity::class.java)
                .putExtra(MainActivity.BLOCKED, pkg)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_NO_ANIMATION)
        )
    }

    private fun openManna(): PendingIntent = PendingIntent.getActivity(
        this, 0, Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        PendingIntent.FLAG_IMMUTABLE
    )

    private fun running(ready: Boolean): Notification = Notification.Builder(this, RUNNING)
        .setSmallIcon(R.drawable.ic_notify)
        .setContentTitle(when {
            !ready -> tr("Der Sperre fehlt eine Freigabe", "The lock is missing a permission")
            shownLeft > 0 -> tr("Lesezeit läuft: noch $shownLeft Min", "Reading: $shownLeft min to go")
            else -> tr("Sperre ist aktiv", "The lock is on")
        })
        .setContentText(if (ready) null else tr("Antippen, um sie wieder einzurichten", "Tap to set it up again"))
        .setContentIntent(openManna())
        .setOngoing(true)
        .setOnlyAlertOnce(true)
        .build()

    private fun warn() = getSystemService(NotificationManager::class.java)
        .notify(2, note(tr("Noch 1 Minute frei", "1 minute left"), tr("Danach öffnet sich Manna zum Lesen", "Then Manna opens for reading"), LockRules.WARN_MS))

    private fun note(title: String, text: String, ms: Long): Notification = Notification.Builder(this, WARNING)
        .setSmallIcon(R.drawable.ic_notify)
        .setContentTitle(title)
        .setContentText(text)
        .setContentIntent(openManna())
        .setAutoCancel(true)
        .setTimeoutAfter(ms)
        .build()

    companion object {
        private const val TAG = "Manna"
        private const val RUNNING = "laeuft"
        private const val WARNING = "hinweis"
        // Zahlenwerte von ACTIVITY_RESUMED, _PAUSED und _STOPPED (Namen erst ab Android 10)
        private const val RESUMED = 1
        private const val PAUSED = 2
        private const val STOPPED = 23

        fun start(c: Context) {
            if (!LockStore.load(c).enabled) return
            try { c.startForegroundService(Intent(c, LockService::class.java)) }
            catch (e: Exception) { Log.w(TAG, "Dienst startet nicht", e) }
        }
    }
}

/** Startet die Sperre nach dem Einschalten des Handys und nach einem Update wieder. */
class StartReceiver : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        if (i.action == Intent.ACTION_BOOT_COMPLETED || i.action == Intent.ACTION_MY_PACKAGE_REPLACED) LockService.start(c)
    }
}
