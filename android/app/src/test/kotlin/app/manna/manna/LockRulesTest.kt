package app.manna.manna

import java.time.ZoneId
import java.time.ZonedDateTime
import org.junit.Assert.*
import org.junit.Test

class LockRulesTest {
    private val zone = ZoneId.of("Europe/Zurich")
    private fun at(day: Int, h: Int, m: Int = 0, month: Int = 1) =
        ZonedDateTime.of(2027, month, day, h, m, 0, 0, zone).toInstant().toEpochMilli()
    private val on = LockState(enabled = true, goalSec = 300)

    @Test fun ausgeschaltetSperrtNie() = assertFalse(LockRules.isLocked(LockState(), at(5, 12)))

    @Test fun fuenfMinutenGebenDenGanzenTagFrei() {
        var s = LockRules.addReading(on, 299, at(5, 7), zone)
        assertTrue(LockRules.isLocked(s, at(5, 7)))
        s = LockRules.addReading(s, 1, at(5, 7, 1), zone)
        assertFalse(LockRules.isLocked(s, at(5, 23, 59)))
        assertFalse(LockRules.isLocked(s, at(6, 3, 59)))
        assertTrue(LockRules.isLocked(s, at(6, 4)))
    }

    @Test fun nachMitternachtGelesenGiltNurBisVier() {
        val s = LockRules.addReading(on, 300, at(6, 1), zone)
        assertEquals(at(6, 4), s.freeUntil)
    }

    @Test fun kurzeFreigabeLaeuftAb() {
        val s = LockRules.addReading(on.copy(freeMinutes = 30), 300, at(5, 12), zone)
        assertFalse(LockRules.isLocked(s, at(5, 12, 29)))
        assertTrue(LockRules.isLocked(s, at(5, 12, 30)))
        assertEquals(0, s.readSec)
    }

    @Test fun gelesenesBleibtTagsueberUndVerfaelltAmMorgen() {
        val s = LockRules.addReading(on, 200, at(5, 7), zone)
        assertEquals(200, LockRules.roll(s, at(5, 22), zone).readSec)
        assertEquals(0, LockRules.roll(s, at(6, 5), zone).readSec)
    }

    @Test fun lesenInFreierZeitZaehltNichtVoraus() {
        val s = LockRules.addReading(on.copy(freeMinutes = 30), 300, at(5, 12), zone)
        assertEquals(s, LockRules.addReading(s, 100, at(5, 12, 5), zone))
    }

    @Test fun notausgangEinmalProTag() {
        val s = LockRules.useEmergency(on, at(5, 9), zone)
        assertFalse(LockRules.isLocked(s, at(5, 9, 4)))
        assertTrue(LockRules.isLocked(s, at(5, 9, 5)))
        assertEquals(s, LockRules.useEmergency(s, at(5, 20), zone))
        assertTrue(LockRules.emergencyLeft(s, at(6, 9), zone))
    }

    @Test fun lesenImNotausgangZaehlt() {
        val s = LockRules.addReading(LockRules.useEmergency(on, at(5, 9), zone), 300, at(5, 9, 3), zone)
        assertTrue(LockRules.isFree(s, at(5, 20)))
    }

    @Test fun sommerzeitVerschiebtDenMorgenNicht() {
        // 28. März 2027: Umstellung auf Sommerzeit
        assertEquals(at(28, 4, month = 3), LockRules.nextMorning(at(27, 20, month = 3), zone))
    }

    @Test fun geteilterBildschirmZeigtBeideApps() {
        val t = ForegroundTracker()
        t.resumed("a", "x"); t.resumed("b", "y")
        assertEquals(setOf("a", "b"), t.packages())
        t.resumed("a", "z"); t.gone("a", "x")
        assertEquals(setOf("a", "b"), t.packages())
        t.gone("a", "z")
        assertEquals(setOf("b"), t.packages())
    }

    @Test fun andereBibelAppZaehltNurWennGesperrtUndErlaubt() {
        val s = on.copy(readers = setOf("bibel", "insta"), blocked = setOf("insta"))
        assertTrue(LockRules.isReading(s, setOf("bibel"), at(5, 7)))
        assertFalse(LockRules.isReading(s, setOf("andere"), at(5, 7)))
        assertFalse("Gesperrte App zählt nie", LockRules.isReading(s, setOf("insta"), at(5, 7)))
        assertFalse(LockRules.isReading(s.copy(freeUntil = at(6, 4)), setOf("bibel"), at(5, 7)))
    }

    @Test fun uhrZaehltGanzeSekundenOhneLuecken() {
        val c = ReaderClock()
        assertEquals(0, c.tick(true, 10_000))
        var sum = 0
        for (i in 1..20) sum += c.tick(true, 10_000 + i * 550L)
        assertEquals(11, sum)
        assertEquals("Bildschirm war lange aus", 2, c.tick(true, 900_000))
        assertEquals(0, c.tick(false, 901_000))
        assertEquals("Zurück in der App beginnt neu", 0, c.tick(true, 950_000))
    }
}
