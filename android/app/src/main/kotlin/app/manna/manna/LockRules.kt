package app.manna.manna

import java.time.Instant
import java.time.LocalTime
import java.time.ZoneId

/** Alles, was die Sperre weiss. Zeiten in Millisekunden seit 1970. */
data class LockState(
    val enabled: Boolean = false,
    val blocked: Set<String> = emptySet(),
    /** Andere Bibel-Apps, deren Zeit mitzählt. */
    val readers: Set<String> = LockRules.BIBLE_APPS,
    /** So lange muss man lesen, in Sekunden. */
    val goalSec: Int = 300,
    /** So lange ist danach frei, in Minuten. 0 = der ganze Tag. */
    val freeMinutes: Int = 0,
    /** Schon gelesen, seit die Apps zuletzt zugingen. */
    val readSec: Int = 0,
    val readDay: Long = 0,
    val freeUntil: Long = 0,
    val emergencyUntil: Long = 0,
    val emergencyDay: Long = 0,
)

/** Die Regeln der Sperre, ohne Android, damit man sie testen kann. */
object LockRules {
    /** Ein neuer Tag beginnt um 4 Uhr früh, nicht um Mitternacht. */
    const val DAY_STARTS_AT = 4
    const val EMERGENCY_MS = 5 * 60_000L
    const val WARN_MS = 60_000L

    /** Zählen von Anfang an mit, falls sie installiert sind. */
    val BIBLE_APPS = setOf(
        "com.sirma.mobile.bible.android", // Bibel-App von YouVersion
        "org.bb.app", // Die Bibel. Begleiter im Alltag (Deutsche Bibelgesellschaft)
        "com.biblica.german", // Hoffnung für alle
        "net.bible.android.activity", // AndBible
        "biblereader.olivetree",
    )

    /** Ob gerade in einer anderen Bibel-App gelesen wird. Eine gesperrte App zählt nie. */
    fun isReading(s: LockState, visible: Set<String>, now: Long) =
        s.enabled && !isFree(s, now) && visible.any { it in s.readers && it !in s.blocked }

    fun day(now: Long, zone: ZoneId): Long {
        val t = Instant.ofEpochMilli(now).atZone(zone)
        val date = t.toLocalDate()
        return (if (t.hour < DAY_STARTS_AT) date.minusDays(1) else date).toEpochDay()
    }

    fun nextMorning(now: Long, zone: ZoneId): Long =
        java.time.LocalDate.ofEpochDay(day(now, zone) + 1)
            .atTime(LocalTime.of(DAY_STARTS_AT, 0)).atZone(zone).toInstant().toEpochMilli()

    fun isFree(s: LockState, now: Long) = now < s.freeUntil

    fun isLocked(s: LockState, now: Long) =
        s.enabled && !isFree(s, now) && now >= s.emergencyUntil

    /** Ende der offenen Zeit, 0 wenn gerade gesperrt. */
    fun openUntil(s: LockState, now: Long): Long =
        maxOf(s.freeUntil, s.emergencyUntil).let { if (it > now) it else 0 }

    /** Gelesenes von gestern zählt nicht mehr. */
    fun roll(s: LockState, now: Long, zone: ZoneId): LockState {
        val today = day(now, zone)
        return if (s.readDay == today) s else s.copy(readSec = 0, readDay = today)
    }

    fun addReading(state: LockState, seconds: Int, now: Long, zone: ZoneId): LockState {
        val s = roll(state, now, zone)
        if (isFree(s, now) || seconds <= 0) return s
        val read = s.readSec + seconds
        if (read < s.goalSec) return s.copy(readSec = read)
        val until = if (s.freeMinutes == 0) nextMorning(now, zone) else now + s.freeMinutes * 60_000L
        return s.copy(readSec = 0, freeUntil = until)
    }

    fun emergencyLeft(s: LockState, now: Long, zone: ZoneId) = s.emergencyDay != day(now, zone)

    fun useEmergency(s: LockState, now: Long, zone: ZoneId): LockState =
        if (!emergencyLeft(s, now, zone)) s
        else s.copy(emergencyDay = day(now, zone), emergencyUntil = now + EMERGENCY_MS)
}

/** Zählt die Zeit in anderen Bibel-Apps, in ganzen Sekunden. */
class ReaderClock {
    private var last = 0L
    private var rest = 0L

    /** Bei jeder Prüfung aufrufen. [t] läuft gleichmässig und kennt keine Uhrzeit. */
    fun tick(reading: Boolean, t: Long): Int {
        // Nach einer Pause (Bildschirm aus) zählt die Lücke nicht mit.
        val passed = (t - last).coerceIn(0, 2000)
        val before = last
        last = if (reading) t else 0
        if (!reading || before == 0L) return 0
        rest += passed
        return (rest / 1000).toInt().also { rest %= 1000 }
    }
}

/** Merkt sich, welche Apps gerade zu sehen sind (bei geteiltem Bildschirm mehrere). */
class ForegroundTracker {
    private val resumed = LinkedHashMap<String, String>()

    fun resumed(pkg: String, screen: String) { resumed["$pkg/$screen"] = pkg }
    fun gone(pkg: String, screen: String) { resumed.remove("$pkg/$screen") }
    fun clear() = resumed.clear()
    fun packages(): Set<String> = resumed.values.toSet()
}
