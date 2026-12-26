package com.lensguide.lensguide_vision

import kotlin.test.*

class RollFilterTest {
    @Test fun filtersNoiseAndResets() {
        val f = RollFilter()
        assertEquals(0.0, f.update(0.0,9.8,0.0))
        assertTrue(f.update(1.7,9.65,0.0)!! in 2.4..2.6)
        assertNull(f.update(0.0,0.0,9.8))
        assertTrue(f.update(-1.7,9.65,0.0)!! in -10.1..-9.9)
        assertNull(f.update(0.0,14.0,0.0))
        assertNull(f.update(9.8,0.0,0.0))
    }
}
