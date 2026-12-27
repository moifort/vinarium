package com.polyforms.vinarium.features.auth

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.credentials.ClearCredentialStateRequest
import androidx.credentials.CredentialManager
import androidx.credentials.exceptions.ClearCredentialException
import com.google.firebase.FirebaseApp
import com.google.firebase.auth.FirebaseAuth
import com.google.firebase.auth.FirebaseUser
import com.polyforms.vinarium.features.onboarding.LaunchMemory
import com.polyforms.vinarium.shared.AccountScope
import com.polyforms.vinarium.shared.AppContext
import com.polyforms.vinarium.shared.SnapshotCaches
import com.polyforms.vinarium.shared.reportError
import io.sentry.Sentry
import io.sentry.protocol.User

/** Who is signed in, as Firebase says. */
class AuthSession {
    private val auth: FirebaseAuth? =
        if (FirebaseApp.getApps(AppContext.get()).isEmpty()) null else FirebaseAuth.getInstance()

    var user by mutableStateOf<FirebaseUser?>(auth?.currentUser)
        private set

    private val listener = FirebaseAuth.AuthStateListener {
        val previous = user?.uid
        user = it.currentUser
        // A session may also end by itself, when Firebase revokes it: what is kept belongs to who left.
        if (previous != null && previous != user?.uid) {
            LaunchMemory.live.clear()
            AccountScope.renew()
            SnapshotCaches.clear()
        }
        report(user)
    }

    fun start() {
        auth?.addAuthStateListener(listener)
    }

    fun stop() {
        auth?.removeAuthStateListener(listener)
    }

    /** Leaves the session, and Google's own memory of it, so the next sign-in asks which account. */
    suspend fun signOut() {
        auth?.signOut()
        try {
            CredentialManager.create(AppContext.get()).clearCredentialState(ClearCredentialStateRequest())
        } catch (failure: ClearCredentialException) {
            // Signed out all the same: only the account picker may open on the last account.
            reportError(failure)
        }
    }

    /** Names the account behind a crash report: its uid alone, never an email nor a name. */
    private fun report(user: FirebaseUser?) {
        if (Sentry.isEnabled()) Sentry.setUser(user?.let { User().apply { id = it.uid } })
    }
}

/** The session of the app, for the few screens that say who is signed in. */
val LocalAuthSession = staticCompositionLocalOf<AuthSession?> { null }
