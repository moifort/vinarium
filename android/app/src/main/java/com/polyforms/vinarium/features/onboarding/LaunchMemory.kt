package com.polyforms.vinarium.features.onboarding

import android.content.Context
import com.polyforms.vinarium.shared.AppContext
import kotlinx.coroutines.launch

/**
 * The last launch the server answered, so the next one opens at once and without a network. It
 * names the account it was read for, and is never handed to another.
 */
interface LaunchMemory {
    fun read(uid: String): LaunchState?
    fun write(uid: String, launch: LaunchState)
    fun clear()

    companion object {
        val live = object : LaunchMemory {
            private val store get() = AppContext.get().getSharedPreferences("launch", Context.MODE_PRIVATE)

            override fun read(uid: String): LaunchState? =
                if (store.getString("uid", null) != uid) {
                    null
                } else {
                    LaunchState(
                        store.getBoolean("onboardingCompleted", false),
                        store.getBoolean("hasPlan", false),
                        store.getBoolean("hasHeldPlan", false),
                    )
                }

            override fun write(uid: String, launch: LaunchState) {
                store.edit()
                    .putString("uid", uid)
                    .putBoolean("onboardingCompleted", launch.onboardingCompleted)
                    .putBoolean("hasPlan", launch.hasPlan)
                    .putBoolean("hasHeldPlan", launch.hasHeldPlan)
                    .apply()
            }

            override fun clear() = store.edit().clear().apply()
        }
    }
}
