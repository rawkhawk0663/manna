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

    /** Leseplatz: wievielter Vers der Geschichte. */
    fun position(c: Context) = prefs(c).getInt("position", 0)
    fun setPosition(c: Context, value: Int) = prefs(c).edit().putInt("position", value).apply()
}
