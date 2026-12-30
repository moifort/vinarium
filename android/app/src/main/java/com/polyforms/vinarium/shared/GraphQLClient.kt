package com.polyforms.vinarium.shared

import com.apollographql.apollo.ApolloClient
import com.apollographql.apollo.api.ApolloResponse
import com.apollographql.apollo.api.Mutation
import com.apollographql.apollo.api.Operation
import com.apollographql.apollo.api.Optional
import com.apollographql.apollo.api.Query
import com.apollographql.apollo.api.http.HttpRequest
import com.apollographql.apollo.api.http.HttpResponse
import com.apollographql.apollo.network.http.HttpInterceptor
import com.apollographql.apollo.network.http.HttpInterceptorChain
import com.apollographql.apollo.network.okHttpClient
import com.google.firebase.FirebaseApp
import com.google.firebase.auth.FirebaseAuth
import com.polyforms.vinarium.BuildConfig
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.SharedFlow
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.tasks.await
import okhttp3.OkHttpClient

/** The GraphQL endpoint: the deployed server, unless the e2e build points at the local stack. */
object ApiEndpoint {
    @Volatile var override: String? = null
    val baseURL: String get() = override ?: BuildConfig.SERVER_URL
}

/** What a request that came back refused says: the counterpart of iOS's `APIError`. */
sealed class ApiError(message: String) : Exception(message) {
    class InvalidResponse : ApiError(L("Réponse invalide du serveur"))
    class GraphQL(messages: List<String>) : ApiError(messages.joinToString(" — "))

    /** A refusal the server named, e.g. `QUOTA_EXHAUSTED`: a screen acts on its code. */
    class Domain(val code: String, messages: List<String>) : ApiError(messages.joinToString(" — "))

    val domainCode: String? get() = (this as? Domain)?.code
}

/** `vinariumDataDidChange`: posted after every mutation that changed something. */
object DataChanges {
    private val flow = MutableSharedFlow<Unit>(extraBufferCapacity = 16)
    val notices: SharedFlow<Unit> get() = flow

    fun post() {
        flow.tryEmit(Unit)
    }
}

/** Sends the Firebase ID token of the signed-in account. */
private class FirebaseTokenInterceptor : HttpInterceptor {
    override suspend fun intercept(request: HttpRequest, chain: HttpInterceptorChain): HttpResponse {
        val user = if (FirebaseApp.getApps(AppContext.get()).isEmpty()) null else FirebaseAuth.getInstance().currentUser
        val token = user?.getIdToken(false)?.await()?.token ?: return chain.proceed(request)
        return chain.proceed(request.newBuilder().addHeader("Authorization", "Bearer $token").build())
    }
}

/** The app's language, so the server writes AI results in it. */
private class AcceptLanguageInterceptor : HttpInterceptor {
    override suspend fun intercept(request: HttpRequest, chain: HttpInterceptorChain): HttpResponse =
        chain.proceed(request.newBuilder().addHeader("Accept-Language", Strings.appLanguage).build())
}

object GraphQLClient {
    /** Built once, and network only: nothing is read from a normalized cache, as on iOS. */
    private val apollo: ApolloClient by lazy {
        ApolloClient.Builder()
            .serverUrl(ApiEndpoint.baseURL.trimEnd('/') + "/graphql")
            .okHttpClient(
                OkHttpClient.Builder()
                    .addInterceptor(ClientIdentity.interceptor)
                    .connectTimeout(30, TimeUnit.SECONDS)
                    // A label being read keeps the server silent; Cloud Run gives up at 60 s.
                    .readTimeout(70, TimeUnit.SECONDS)
                    .build(),
            )
            .addHttpInterceptor(FirebaseTokenInterceptor())
            .addHttpInterceptor(AcceptLanguageInterceptor())
            .build()
    }

    suspend fun <D : Query.Data> fetch(query: Query<D>): D = unwrap(apollo.query(query).execute())

    /** A mutation; `changesData` false for a write no open screen has to read again. */
    suspend fun <D : Mutation.Data> perform(
        mutation: Mutation<D>,
        changesData: Boolean = true,
        /** What an account without a plan may still change: its own existence, its household. */
        allowedWithoutPlan: Boolean = false,
    ): D {
        if (!allowedWithoutPlan) ReadOnlyCellar.refuseIfOn()
        val data = unwrap(apollo.mutation(mutation).execute())
        if (changesData) DataChanges.post()
        return data
    }

    internal fun <D : Operation.Data> unwrap(response: ApolloResponse<D>): D {
        val errors = response.errors
        if (!errors.isNullOrEmpty()) {
            val messages = errors.map { it.message }
            val code = errors.firstNotNullOfOrNull { it.extensions?.get("code") as? String }
            throw if (code != null) ApiError.Domain(code, messages) else ApiError.GraphQL(messages)
        }
        response.exception?.let { throw it }
        return response.data ?: throw ApiError.InvalidResponse()
    }
}

/** An optional argument: a blank string is absent, never sent as `""`, which the server refuses. */
fun String?.asOptional(): Optional<String?> =
    if (this.isNullOrBlank()) Optional.Absent else Optional.Present(this)

fun <T : Any> T?.asOptional(): Optional<T?> = if (this == null) Optional.Absent else Optional.Present(this)
