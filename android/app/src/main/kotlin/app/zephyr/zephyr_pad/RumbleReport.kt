package app.zephyr.zephyr_pad

/**
 * A rumble command from the host, already reduced to what a phone can play.
 *
 * Phones have one motor, so the two Xbox motors and the two trigger motors are folded
 * into a single [amplitude]. Kept free of Android classes so it can be unit-tested on the JVM.
 */
data class Rumble(
    /** Large (low-frequency) motor, 0..100. */
    val strong: Int,
    /** Small (high-frequency) motor, 0..100. */
    val weak: Int,
    val leftTrigger: Int,
    val rightTrigger: Int,
    /** Duration in 10 ms units as sent by the host; 0 means "until the next command". */
    val duration: Int,
) {
    /** 0 stops the motor, otherwise 1..255 (the Android amplitude range). */
    val amplitude: Int
        get() {
            val level = maxOf(strong, weak * 7 / 10, leftTrigger / 2, rightTrigger / 2)
            return if (level <= 0) 0 else (level * 255 / 100).coerceIn(1, 255)
        }

    val isStop: Boolean get() = amplitude == 0

    /** How long to vibrate. A command with no duration gets a short pulse; the host refreshes it. */
    val durationMs: Long
        get() = (if (duration == 0) DEFAULT_MS else duration * 10).coerceIn(MIN_MS, MAX_MS).toLong()

    companion object {
        const val DEFAULT_MS = 100
        const val MIN_MS = 20
        const val MAX_MS = 2550
    }
}

/** Parser for the Xbox One S rumble output report (report ID 3). */
object RumbleReport {
    const val REPORT_ID = 3

    /**
     * Payload: enable bits, left trigger, right trigger, strong, weak, duration (10 ms),
     * start delay, loop count. Windows may or may not include the leading report ID.
     * Returns null when the data is too short to be a rumble command.
     */
    fun parse(raw: ByteArray): Rumble? {
        val v = if (raw.size >= 9 && raw[0].toInt() == REPORT_ID) raw.copyOfRange(1, raw.size) else raw
        if (v.size < 6) return null
        fun magnitude(i: Int) = (v[i].toInt() and 0xFF).coerceIn(0, 100)
        return Rumble(
            strong = magnitude(3),
            weak = magnitude(4),
            leftTrigger = magnitude(1),
            rightTrigger = magnitude(2),
            duration = v[5].toInt() and 0xFF,
        )
    }
}
