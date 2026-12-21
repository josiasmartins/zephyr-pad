package app.zephyr.zephyr_pad

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class RumbleReportTest {
    private fun bytes(vararg v: Int) = ByteArray(v.size) { v[it].toByte() }

    // Real writes captured from Windows' XInputSetState on the Zephyr Pad.
    @Test fun parsesStrongAndWeakMotorsFromWindows() {
        val r = RumbleReport.parse(bytes(0x0f, 0x00, 0x00, 0x3d, 0x1e, 0xff, 0x00, 0xeb))!!
        assertEquals(61, r.strong)
        assertEquals(30, r.weak)
        assertEquals(0, r.leftTrigger)
        assertEquals(255, r.duration)
        assertFalse(r.isStop)
    }

    @Test fun allZeroMeansStop() {
        val r = RumbleReport.parse(bytes(0x0f, 0, 0, 0, 0, 0xff, 0, 0xeb))!!
        assertTrue(r.isStop)
        assertEquals(0, r.amplitude)
    }

    @Test fun acceptsTheLeadingReportId() {
        val r = RumbleReport.parse(bytes(3, 0x0f, 0, 0, 100, 0, 50, 0, 0))!!
        assertEquals(100, r.strong)
        assertEquals(50, r.duration)
    }

    @Test fun ignoresTruncatedData() {
        assertNull(RumbleReport.parse(bytes(0x0f, 0, 0)))
        assertNull(RumbleReport.parse(ByteArray(0)))
    }

    @Test fun magnitudesAreClampedTo100() {
        val r = RumbleReport.parse(bytes(0x0f, 255, 255, 200, 200, 10, 0, 0))!!
        assertEquals(100, r.strong)
        assertEquals(100, r.weak)
        assertEquals(255, r.amplitude)
    }

    @Test fun twoMotorsFoldIntoTheStrongestFeel() {
        assertEquals(255 * 100 / 100, Rumble(100, 0, 0, 0, 10).amplitude)
        // the weak motor counts 70% so a light buzz stays light
        assertEquals(70 * 255 / 100, Rumble(0, 100, 0, 0, 10).amplitude)
        // trigger motors count half
        assertEquals(50 * 255 / 100, Rumble(0, 0, 100, 0, 10).amplitude)
        assertEquals(50 * 255 / 100, Rumble(0, 0, 0, 100, 10).amplitude)
        // the loudest motor wins, they do not add up
        assertEquals(60 * 255 / 100, Rumble(60, 40, 0, 0, 10).amplitude)
    }

    @Test fun tinyMagnitudesStillBuzz() {
        assertEquals(2, Rumble(1, 0, 0, 0, 10).amplitude)
    }

    @Test fun durationIsReadInTensOfMilliseconds() {
        assertEquals(500L, Rumble(10, 0, 0, 0, 50).durationMs)
        assertEquals(Rumble.DEFAULT_MS.toLong(), Rumble(10, 0, 0, 0, 0).durationMs)
        assertEquals(2550L, Rumble(10, 0, 0, 0, 255).durationMs)
        assertEquals(20L, Rumble(10, 0, 0, 0, 1).durationMs)
    }
}
