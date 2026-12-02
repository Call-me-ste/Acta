package com.callmeste.planner

internal enum class StressMode { STANDARD, MAXIMUM }

internal data class StressPoint(
    val id: Int,
    val minute: Int,
    val block: Int,
    val mode: StressMode,
    val kind: String,
)

internal object BatteryStressPlan {
    const val blockMinutes = 30
    val modes = listOf(StressMode.STANDARD, StressMode.MAXIMUM, StressMode.MAXIMUM, StressMode.STANDARD)
    val totalMinutes = modes.size * blockMinutes

    val points: List<StressPoint> = modes.flatMapIndexed { index, mode ->
        val offset = index * blockMinutes
        listOf(
            StressPoint(index * 3 + 1, offset + 5, index + 1, mode, "alert"),
            StressPoint(index * 3 + 2, offset + 15, index + 1, mode, "alert"),
            StressPoint(index * 3 + 3, offset + blockMinutes, index + 1, mode, "boundary"),
        )
    }

    fun usesAlarmClock(point: StressPoint) =
        point.kind == "boundary" || point.mode == StressMode.MAXIMUM
}
