package app.manna.manna

import android.content.Context
import java.time.ZoneId
import java.util.Locale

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
            readers = p.getStringSet("readers", d.readers)!!.toSet(),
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
            .putStringSet("readers", s.readers)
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
            "motion" to it.getInt("motion", 0),
            "language" to language(c),
        )
    }

    /** 0 wie das Handy, 1 Deutsch, 2 Englisch. */
    private fun language(c: Context) = prefs(c).getInt("language", 0)

    /** Text für die Benachrichtigungen, in der Sprache der App (dieselbe Regel wie isEnglish in l10n.dart). */
    fun tr(c: Context, german: String, english: String): String = when (language(c)) {
        1 -> german
        2 -> english
        else -> if (Locale.getDefault().language == "de") german else english
    }

    fun setLook(c: Context, wholeChapter: Boolean?, textSize: Int?, theme: Int?, motion: Int?, language: Int?) = prefs(c).edit().apply {
        wholeChapter?.let { putBoolean("wholeChapter", it) }
        textSize?.let { putInt("textSize", it) }
        theme?.let { putInt("theme", it) }
        motion?.let { putInt("motion", it) }
        language?.let { putInt("language", it) }
    }.apply()

    /** Lesezeichen, neueste zuerst, eines pro Zeile (Aufbau siehe marks.dart). */
    fun marks(c: Context): List<String> = prefs(c).getString("marks", "")!!.lines().filter { it.isNotEmpty() }
    fun setMarks(c: Context, marks: List<String>) = prefs(c).edit().putString("marks", marks.joinToString("\n")).apply()

    /** Was gerade gelesen wird: ein Buch («l12/43») oder eine Geschichte («jona», «jona@l12»). */
    fun story(c: Context) = prefs(c).getString("story", JOSEF)!!
    fun setStory(c: Context, id: String) = prefs(c).edit().putString("story", id).apply {
        if (!id.contains('/')) putString("text/${slug(id)}", id)
    }.apply()

    /** Leseplatz: der wievielte Vers. Jeder Text hat seinen eigenen. */
    fun position(c: Context) = prefs(c).getInt(positionKey(story(c)), 0)
    fun setPosition(c: Context, value: Int) = prefs(c).edit().putInt(positionKey(story(c)), value).apply {
        // Den Stand aus Version 0.2 festhalten, bevor sich der Leseplatz ändert.
        putStringSet("done", done(c))
    }.apply()

    /** Wo man in jeder Geschichte zuletzt war, nach Geschichte. */
    fun places(c: Context): Map<String, Map<String, Any>> {
        val p = prefs(c)
        val ids = p.all.filterKeys { it.startsWith("text/") }.map { (k, v) -> k.removePrefix("text/") to v as String }.toMap()
        // Bis Version 0.2 gab es nur Josef, und er stand nicht in dieser Liste.
        val all = if (p.contains("position")) mapOf(JOSEF to JOSEF) + ids else ids
        return all.mapValues { (_, id) -> mapOf("id" to id, "verse" to p.getInt(positionKey(id), 0)) }
    }

    /** Gelesene Teile der Geschichten, z. B. «josef/0». */
    fun done(c: Context): Set<String> = prefs(c).let {
        it.getStringSet("done", null)?.toSet() ?: josefParts(it.getInt("position", 0))
    }

    fun setDone(c: Context, part: String) = prefs(c).edit().putStringSet("done", done(c) + part).apply()

    /** Bis Version 0.2 zählte nur der Leseplatz: Alles davor gilt als gelesen. */
    internal fun josefParts(position: Int): Set<String> =
        listOf(36, 59, 82, 139, 177, 245).withIndex().filter { position >= it.value }.map { "$JOSEF/${it.index}" }.toSet()

    private fun slug(id: String) = id.substringBefore('@')

    // Josef behält den Namen aus Version 0.1.2, damit der Leseplatz bleibt.
    private fun positionKey(id: String) = if (id == JOSEF) "position" else "position/$id"
    private const val JOSEF = "josef"
}
