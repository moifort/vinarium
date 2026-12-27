package com.polyforms.vinarium.features.auth

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.google.firebase.FirebaseApp
import com.google.firebase.auth.FirebaseAuth
import com.google.firebase.auth.FirebaseUser
import com.polyforms.vinarium.shared.AppContext
import io.sentry.Sentry
import io.sentry.protocol.User

/** Who is signed in, as Firebase says. */
class AuthSession {
    private val auth: FirebaseAuth? =
        if (FirebaseApp.getApps(AppContext.get()).isEmpty()) null else FirebaseAuth.getInstance()

    var user by mutableStateOf<FirebaseUser?>(auth?.currentUser)
        private set

    private val listener = FirebaseAuth.AuthStateListener {
        user = it.currentUser
        report(user)
    }

    fun start() {
        auth?.addAuthStateListener(listener)
    }

    fun stop() {
        auth?.removeAuthStateListener(listener)
    }

    /** Names the account behind a crash report: its uid alone, never an email nor a name. */
    private fun report(user: FirebaseUser?) {
        if (Sentry.isEnabled()) Sentry.setUser(user?.let { User().apply { id = it.uid } })
    }
}
