package app.manna.manna

import android.content.Context
import java.time.ZoneId

/** Speichert den Stand der Sperre. App und Dienst laufen im selben Prozess und teilen ihn. */
object LockStore {
    private fun prefs(c: Context) = c.applicationContext.getSharedPreferences("sperre", Context.MODE_PRIVATE)

    @Synchronized
    fun load(c: Context): LockState {
        val p = prefs(c)
        val d = LockState()
        return LockState(
            enabled = p.getBoolean("enabled", d.enabled),
            blocked = p.getStringSet("blocked", d.blocked)!!.toSet(),
            goalSec = p.getInt("goalSec", d.goalSec),
            freeMinutes = p.getInt("freeMinutes", d.freeMinutes),
            readSec = p.getInt("readSec", 0),
            readDay = p.getLong("readDay", 0),
            freeUntil = p.getLong("freeUntil", 0),
            emergencyUntil = p.getLong("emergencyUntil", 0),
            emergencyDay = p.getLong("emergencyDay", 0),
        )
    }

    @Synchronized
    fun update(c: Context, change: (LockState, Long, ZoneId) -> LockState): LockState {
        val s = change(load(c), System.currentTimeMillis(), ZoneId.systemDefault())
        prefs(c).edit()
            .putBoolean("enabled", s.enabled)
            .putStringSet("blocked", s.blocked)
            .putInt("goalSec", s.goalSec)
            .putInt("freeMinutes", s.freeMinutes)
            .putInt("readSec", s.readSec)
            .putLong("readDay", s.readDay)
            .putLong("freeUntil", s.freeUntil)
            .putLong("emergencyUntil", s.emergencyUntil)
            .putLong("emergencyDay", s.emergencyDay)
            .apply()
        return s
    }

    /** Darstellung beim Lesen. */
    fun look(c: Context): Map<String, Any> = prefs(c).let {
        mapOf(
            "wholeChapter" to it.getBoolean("wholeChapter", false),
            "textSize" to it.getInt("textSize", 1),
            "theme" to it.getInt("theme", 0),
        )
    }

    fun setLook(c: Context, wholeChapter: Boolean?, textSize: Int?, theme: Int?) = prefs(c).edit().apply {
        wholeChapter?.let { putBoolean("wholeChapter", it) }
        textSize?.let { putInt("textSize", it) }
        theme?.let { putInt("theme", it) }
    }.apply()

    /** Was gerade gelesen wird: Dateiname unter assets/bibel. */
    fun story(c: Context) = prefs(c).getString("story", JOSEF)!!
    fun setStory(c: Context, id: String) = prefs(c).edit().putString("story", id).apply()

    /** Leseplatz: der wievielte Vers. Jeder Text hat seinen eigenen. */
    fun position(c: Context) = prefs(c).getInt(positionKey(c), 0)
    fun setPosition(c: Context, value: Int) = prefs(c).edit().putInt(positionKey(c), value).apply()

    // Josef behält den Namen aus Version 0.1.2, damit der Leseplatz bleibt.
    private fun positionKey(c: Context) = story(c).let { if (it == JOSEF) "position" else "position/$it" }
    private const val JOSEF = "josef"
}
