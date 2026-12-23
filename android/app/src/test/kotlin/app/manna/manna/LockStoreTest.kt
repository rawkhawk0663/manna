package app.manna.manna

import org.junit.Assert.assertEquals
import org.junit.Test

class LockStoreTest {
    @Test
    fun `alter Leseplatz wird zu gelesenen Teilen`() {
        assertEquals(emptySet<String>(), LockStore.josefParts(35))
        assertEquals(setOf("josef/0", "josef/1"), LockStore.josefParts(60))
        assertEquals(6, LockStore.josefParts(272).size)
    }
}
