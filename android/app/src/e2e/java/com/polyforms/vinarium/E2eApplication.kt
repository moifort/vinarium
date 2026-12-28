package com.polyforms.vinarium

import android.app.Activity
import android.app.Application
import android.net.Uri
import android.os.Bundle
import android.util.Log
import com.google.firebase.FirebaseApp
import com.google.firebase.FirebaseOptions
import com.google.firebase.auth.FirebaseAuth
import com.polyforms.vinarium.shared.appScope
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch
import kotlinx.coroutines.tasks.await

/**
 * The app the nightly journeys drive (`android/e2e/`): Google's account picker is a system sheet a
 * flow should not depend on, so the account comes from the launch and is created on the Firebase
 * emulator the run started, as `UITestEnvironment.swift` does on iOS. This class is in the e2e
 * source set alone: no other build contains it.
 *
 *     am start -n <package>/com.polyforms.vinarium.MainActivity --es e2eAccount <address>
 */
class E2eApplication : VinariumApplication() {
    override fun onCreate() {
        // No google-services.json: the emulator checks neither the key nor the app, only the project,
        // which is the audience the server verifies.
        FirebaseApp.initializeApp(
            this,
            FirebaseOptions.Builder().setProjectId(PROJECT).setApplicationId("1:1:android:e2e").setApiKey("e2e").build(),
        )
        FirebaseAuth.getInstance().useEmulator("127.0.0.1", AUTH_PORT)
        super.onCreate()
        registerActivityLifecycleCallbacks(SignIn)
    }

    private object SignIn : ActivityLifecycleCallbacks {
        override fun onActivityPreCreated(activity: Activity, savedInstanceState: Bundle?) {
            if (savedInstanceState != null) return
            // The owner's own app answers the same links: opened by the system, an invitation could go to
            // it. Handed to this launch, it can only come here.
            activity.intent.getStringExtra("e2eLink")?.let { activity.intent.data = Uri.parse(it) }
            val account = activity.intent.getStringExtra("e2eAccount") ?: return
            val auth = FirebaseAuth.getInstance()
            // Launched again in the middle of a journey: its account is still signed in.
            if (auth.currentUser?.email == account) return
            auth.signOut()
            appScope.launch {
                try {
                    runCatching { auth.createUserWithEmailAndPassword(account, PASSWORD).await() }
                        .onFailure { if (it is CancellationException) throw it }
                        .getOrElse { auth.signInWithEmailAndPassword(account, PASSWORD).await() }
                } catch (cancelled: CancellationException) {
                    throw cancelled
                } catch (failure: Exception) {
                    // The flow fails by itself on the login screen, and this line says why.
                    Log.e("E2eApplication", "sign-in failed for $account", failure)
                }
            }
        }

        override fun onActivityCreated(activity: Activity, savedInstanceState: Bundle?) = Unit
        override fun onActivityStarted(activity: Activity) = Unit
        override fun onActivityResumed(activity: Activity) = Unit
        override fun onActivityPaused(activity: Activity) = Unit
        override fun onActivityStopped(activity: Activity) = Unit
        override fun onActivitySaveInstanceState(activity: Activity, outState: Bundle) = Unit
        override fun onActivityDestroyed(activity: Activity) = Unit
    }

    private companion object {
        /** The project of `scripts/e2e.sh`: no real one bears this name, and `demo-` keeps the emulators off them all. */
        const val PROJECT = "demo-vinarium"
        const val AUTH_PORT = 9099

        /** Any password satisfies the emulator. */
        const val PASSWORD = "e2e-password"
    }
}
