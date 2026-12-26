package com.lensguide.lensguide_vision

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

class InputPolicyTest {
    @Test fun preservesAspect() {
        assertEquals(800 to 512, InputPolicy.dimensions(800,512))
        assertEquals(800 to 1600, InputPolicy.dimensions(2000,4000))
        assertEquals(1600 to 800, InputPolicy.dimensions(4000,2000))
    }
    @Test fun rejectsUnsafeInputs() {
        assertFailsWith<IllegalArgumentException> { InputPolicy.checkSize(0) }
        assertFailsWith<IllegalArgumentException> { InputPolicy.checkSize(21 * 1024 * 1024) }
        assertFailsWith<IllegalArgumentException> { InputPolicy.dimensions(50000,50000) }
    }
}
