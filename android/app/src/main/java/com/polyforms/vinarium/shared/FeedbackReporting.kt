package com.polyforms.vinarium.shared

import android.util.Log
import com.polyforms.vinarium.BuildConfig
import io.sentry.Sentry
import io.sentry.protocol.Feedback

/** What a message is about: a Sentry tag, as on iOS, to filter the inbox on. */
enum class FeedbackKind { BUG, IDEA }

/**
 * Sends a message to the Sentry feedback inbox: the message alone, without a name or an email. The SDK
 * queues it and retries by itself. A debug build has no Sentry, and logs it instead.
 */
fun sendFeedback(kind: FeedbackKind, message: String) {
    if (BuildConfig.DEBUG) Log.i("feedback", "${kind.name.lowercase()}: $message")
    if (!Sentry.isEnabled()) return
    // The tag goes with this message alone, never with a crash reported meanwhile.
    Sentry.withScope {
        it.setTag("feedback.kind", kind.name.lowercase()) // not a symbol
        Sentry.captureFeedback(Feedback(message))
    }
}
