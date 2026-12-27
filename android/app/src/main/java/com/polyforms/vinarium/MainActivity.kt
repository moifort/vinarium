package com.polyforms.vinarium

import android.content.Intent
import android.content.res.Configuration
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.polyforms.vinarium.features.auth.AuthRoot
import com.polyforms.vinarium.shared.components.styles.VinariumTheme

/**
 * Kept through a rotation, a change of appearance or of text size (`configChanges` in the manifest):
 * Compose redraws, and neither the screens pushed nor a sign-in under way are lost.
 */
class MainActivity : ComponentActivity() {
    private var preview by mutableStateOf<String?>(null)
    private var appearance by mutableStateOf<String?>(null)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // The system splash is the curtain's bare charcoal: removed at once, so the opening is one piece.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) splashScreen.setOnExitAnimationListener { it.remove() }
        read(intent)
        setContent {
            VinariumTheme(dark = appearance?.let { it == "dark" } ?: isSystemInDarkTheme()) {
                preview?.let { DebugPreviews(it) } ?: AuthRoot()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        read(intent)
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        styleSystemBars()
    }

    /**
     * Debug only: `--es preview <page>` opens a page from its fixtures, without a session, and
     * `--es appearance light|dark` draws it in either mode, whatever the phone is set to.
     */
    private fun read(intent: Intent) {
        if (BuildConfig.DEBUG) {
            preview = intent.getStringExtra("preview")
            appearance = intent.getStringExtra("appearance")
        }
        styleSystemBars()
    }

    /** The icons of the system bars follow the appearance drawn under them. */
    private fun styleSystemBars() {
        val style = when (appearance) {
            "dark" -> SystemBarStyle.dark(Color.TRANSPARENT)
            "light" -> SystemBarStyle.light(Color.TRANSPARENT, Color.TRANSPARENT)
            else -> SystemBarStyle.auto(Color.TRANSPARENT, Color.TRANSPARENT)
        }
        enableEdgeToEdge(statusBarStyle = style, navigationBarStyle = style)
    }
}
