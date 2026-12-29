package com.polyforms.vinarium.shared.platform

/** A refusal, with whether Android would explain the permission before the request and after it. */
data class PermissionRefusal(val wasExplainable: Boolean, val isExplainable: Boolean) {
    /** A dialog closed without a choice, or a refusal made for good before this launch: nothing tells them apart. */
    internal val isUnclear get() = !wasExplainable && !isExplainable
}

enum class PermissionStep { ASK, OPEN_SETTINGS }

/**
 * What a button that needs a permission does next, from the last refusals of this launch, oldest
 * first. After two refusals Android draws no question any more: asking again would do nothing.
 */
fun permissionStep(refusals: List<PermissionRefusal>): PermissionStep {
    val last = refusals.lastOrNull() ?: return PermissionStep.ASK
    val isRefusedForGood = last.wasExplainable && !last.isExplainable
    val isUnclearTwice = refusals.size > 1 && refusals.takeLast(2).all { it.isUnclear }
    return if (isRefusedForGood || isUnclearTwice) PermissionStep.OPEN_SETTINGS else PermissionStep.ASK
}
