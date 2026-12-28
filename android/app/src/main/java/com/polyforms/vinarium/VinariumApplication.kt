package com.polyforms.vinarium

import android.app.Application
import com.google.firebase.FirebaseApp
import com.polyforms.vinarium.shared.AppContext
import com.polyforms.vinarium.shared.DistributionChannel
import com.polyforms.vinarium.shared.Strings
import com.polyforms.vinarium.shared.startAnalytics
import io.sentry.android.core.SentryAndroid

/** Open for the e2e build alone, which signs in on the local emulator first (`E2eApplication`). */
open class VinariumApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        AppContext.set(this)
        Strings.load(this)
        // Null without google-services.json: the app then opens on a sign-in that cannot complete.
        FirebaseApp.initializeApp(this)
        startAnalytics()
        startSentry()
    }

    private fun startSentry() {
        val installer = DistributionChannel.installerOf(this)
        if (!DistributionChannel.reportsToSentry(BuildConfig.DEBUG, BuildConfig.SENTRY_DSN, installer)) return
        SentryAndroid.init(this) { options ->
            options.dsn = BuildConfig.SENTRY_DSN
            options.tracesSampleRate = 0.1
            options.isEnableAutoSessionTracking = true
            options.setTracePropagationTargets(listOf(BuildConfig.SERVER_URL))
        }
    }
}
