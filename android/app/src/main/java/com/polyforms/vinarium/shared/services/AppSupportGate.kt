package com.polyforms.vinarium.shared.services

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.polyforms.vinarium.BuildConfig
import com.polyforms.vinarium.shared.ApiEndpoint
import com.polyforms.vinarium.shared.ClientIdentity
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.net.HttpURLConnection
import java.net.URL

/**
 * Blocks a build older than the floor the server gives (`GET /app-config`), read at launch and on
 * every return to the front. Fails open: a check that fails never blocks the app.
 */
class AppSupportGate {
    sealed interface State {
        data object Supported : State
        data class UpdateRequired(val storeURL: String) : State
    }

    /** No default: an answer without the Android floor does not decode, and blocks nobody. */
    @Serializable
    private data class AppConfig(val minimumSupportedAndroidBuild: Int, val playStoreUrl: String)

    var state by mutableStateOf<State>(State.Supported)
        private set

    /** A debug build carries a placeholder number: it is never blocked. */
    suspend fun check() {
        if (BuildConfig.DEBUG) return
        val answer = withContext(Dispatchers.IO) {
            runCatching {
                val connection = URL(ApiEndpoint.baseURL.trimEnd('/') + "/app-config").openConnection() as HttpURLConnection
                connection.connectTimeout = 10_000
                connection.readTimeout = 10_000
                connection.useCaches = false
                connection.setRequestProperty("User-Agent", ClientIdentity.userAgent)
                connection.inputStream.bufferedReader().use { it.readText() }
            }.getOrNull()
        } ?: return
        state = stateFor(answer, BuildConfig.VERSION_CODE) ?: return
    }

    companion object {
        private val json = Json { ignoreUnknownKeys = true }

        /** What an answer of `/app-config` means for a build; null when it cannot be read. */
        fun stateFor(answer: String, build: Int): State? {
            val config = runCatching { json.decodeFromString(AppConfig.serializer(), answer) }.getOrNull() ?: return null
            if (!config.playStoreUrl.startsWith("https://")) return null
            return if (build < config.minimumSupportedAndroidBuild) State.UpdateRequired(config.playStoreUrl) else State.Supported
        }
    }
}
