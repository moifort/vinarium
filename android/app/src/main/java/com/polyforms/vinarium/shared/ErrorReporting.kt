package com.polyforms.vinarium.shared

import com.google.firebase.FirebaseNetworkException
import io.sentry.Sentry
import kotlinx.coroutines.CancellationException
import java.io.EOFException
import java.net.SocketException
import java.net.SocketTimeoutException
import java.net.UnknownHostException

/** Reports an error to Sentry, unless it is a cancellation or a lost network, and returns what to show. */
fun reportError(error: Throwable): String {
    if (error !is CancellationException && !isConnectivityLoss(error) && Sentry.isEnabled()) {
        Sentry.captureException(error)
    }
    return userMessage(error)
}

/** What a person is told about a failure, in their language: a lost network is said in the app's words. */
fun userMessage(error: Throwable): String = when {
    isConnectivityLoss(error) -> L("Pas de connexion internet. Réessayez une fois en ligne.")
    else -> error.localizedMessage ?: L("Une erreur est survenue")
}

fun isConnectivityLoss(error: Throwable): Boolean = generateSequence(error) { it.cause }.any {
    it is FirebaseNetworkException || it is UnknownHostException || it is SocketTimeoutException ||
        // Refused, unreachable, or cut when the phone leaves the Wi-Fi.
        it is SocketException || it is EOFException
}
