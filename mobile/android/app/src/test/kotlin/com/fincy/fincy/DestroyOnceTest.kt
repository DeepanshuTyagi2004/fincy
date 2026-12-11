package com.fincy.fincy

import com.fincy.fincy.popup.DestroyOnce
import org.junit.Assert.assertEquals
import org.junit.Test

class DestroyOnceTest {
    @Test
    fun destroysWhenNobodyElseDid() {
        var calls = 0
        DestroyOnce().destroyUnlessDone { calls++ }
        assertEquals(1, calls)
    }

    @Test
    fun skipsWhenTheFragmentAlreadyDestroyedIt() {
        var calls = 0
        val once = DestroyOnce()
        once.markDestroyed()
        once.destroyUnlessDone { calls++ }
        assertEquals(0, calls)
    }

    @Test
    fun destroysOnlyOnceWhenAskedTwice() {
        var calls = 0
        val once = DestroyOnce()
        once.destroyUnlessDone { calls++ }
        once.destroyUnlessDone { calls++ }
        assertEquals(1, calls)
    }
}
