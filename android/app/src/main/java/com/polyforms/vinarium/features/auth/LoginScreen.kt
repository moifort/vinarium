package com.polyforms.vinarium.features.auth

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import androidx.credentials.CredentialManager
import androidx.credentials.CustomCredential
import androidx.credentials.GetCredentialRequest
import androidx.credentials.exceptions.GetCredentialCancellationException
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import com.google.firebase.FirebaseApp
import com.google.firebase.auth.FirebaseAuth
import com.google.firebase.auth.GoogleAuthProvider
import com.polyforms.vinarium.BuildConfig
import com.polyforms.vinarium.features.auth.components.pages.LoginPage
import com.polyforms.vinarium.shared.AppContext
import com.polyforms.vinarium.shared.L
import com.polyforms.vinarium.shared.userMessage
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch
import kotlinx.coroutines.tasks.await

/** The sign-in: Google's account picker, its token handed to Firebase. Apple stays on iOS. */
@Composable
fun LoginScreen() {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var isSigningIn by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    // A build without its Firebase configuration opens, and says it cannot sign in.
    val isConfigured = BuildConfig.GOOGLE_WEB_CLIENT_ID.isNotBlank() && FirebaseApp.getApps(AppContext.get()).isNotEmpty()
    LoginPage(isSigningIn, error) {
        if (isSigningIn) return@LoginPage
        if (!isConfigured) {
            error = L("Connexion impossible")
            return@LoginPage
        }
        error = null
        isSigningIn = true
        scope.launch {
            try {
                val option = GetSignInWithGoogleOption.Builder(BuildConfig.GOOGLE_WEB_CLIENT_ID).build()
                val request = GetCredentialRequest.Builder().addCredentialOption(option).build()
                val credential = CredentialManager.create(context).getCredential(context, request).credential
                if (credential is CustomCredential && credential.type == GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL) {
                    val token = GoogleIdTokenCredential.createFrom(credential.data).idToken
                    FirebaseAuth.getInstance().signInWithCredential(GoogleAuthProvider.getCredential(token, null)).await()
                } else {
                    error = L("Google n'a pas renvoyé de jeton.")
                }
            } catch (_: GetCredentialCancellationException) {
                // Google's sheet was closed: nothing went wrong.
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (failure: Exception) {
                error = userMessage(failure)
            } finally {
                isSigningIn = false
            }
        }
    }
}
