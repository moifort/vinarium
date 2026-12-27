package com.polyforms.vinarium.shared

import android.os.Build
import com.polyforms.vinarium.BuildConfig
import okhttp3.Interceptor

/**
 * The user agent every request of the app carries: the GraphQL calls, the version check and the
 * images. Its first token names the app and its build, `Vinarium/1690` as iOS sends it, which the
 * server's operation lines read to tell readers from development runs; the end-to-end build is
 * `Vinarium-E2E/…`. Image hosts need it too: Wikimedia answers 403 to OkHttp's default `okhttp/x`.
 */
object ClientIdentity {
    val userAgent: String by lazy {
        userAgent(BuildConfig.USER_AGENT_PRODUCT, BuildConfig.VERSION_CODE, Build.VERSION.RELEASE, BuildConfig.APPLICATION_ID)
    }

    fun userAgent(product: String, versionCode: Int, androidRelease: String?, applicationId: String): String =
        "$product/$versionCode (Android ${androidRelease ?: "?"}; $applicationId)"

    /** Sets the user agent on every request of an OkHttp client, in place of OkHttp's own. */
    val interceptor = Interceptor { chain ->
        chain.proceed(chain.request().newBuilder().header("User-Agent", userAgent).build())
    }
}
