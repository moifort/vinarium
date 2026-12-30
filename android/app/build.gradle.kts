plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.compose)
    alias(libs.plugins.kotlin.serialization)
    alias(libs.plugins.apollo)
}

// Firebase is configured from google-services.json, written by Terraform and kept out of git.
// Without it the app still builds, and opens its pages from their fixtures.
if (file("google-services.json").exists()) {
    apply(plugin = libs.plugins.google.services.get().pluginId)
    // When src/e2e/google-services.json is absent (local-only builds and PRs), disable the e2e
    // Google Services task so the build succeeds without Firebase prod credentials.
    if (!file("src/e2e/google-services.json").exists()) {
        tasks.matching { it.name == "processE2eGoogleServices" }.configureEach { enabled = false }
    }
}

android {
    namespace = "com.polyforms.vinarium"
    compileSdk {
        version = release(37) { minorApiLevel = 1 }
    }

    defaultConfig {
        applicationId = "com.polyforms.vinarium.app"
        minSdk = 29
        targetSdk = 37
        versionCode = (project.findProperty("versionCode") as String?)?.toInt() ?: 1
        versionName = (project.findProperty("versionName") as String?) ?: "1.0"

        buildConfigField("String", "SERVER_URL", "\"https://vinarium-server-okw6e376wq-ey.a.run.app\"")
        // The first token of every request's user agent (`ClientIdentity`).
        buildConfigField("String", "USER_AGENT_PRODUCT", "\"Vinarium\"")
        buildConfigField("String", "SENTRY_DSN", "\"${System.getenv("ANDROID_SENTRY_DSN") ?: ""}\"")
        buildConfigField(
            "String",
            "GOOGLE_WEB_CLIENT_ID",
            "\"${System.getenv("ANDROID_GOOGLE_WEB_CLIENT_ID") ?: (project.findProperty("googleWebClientId") as String? ?: "")}\"",
        )
    }

    // The photographs of the bottles and of the vineyards are the iOS app's own files.
    sourceSets["main"].assets.directories += listOf("BeverageArtwork", "Glassware", "Landscapes").map { "../../ios/Vinarium/Resources/$it" }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
        // The nightly journeys (android/e2e/): the debug build beside the owner's own Vinarium on the
        // test phone. E2eApplication routes all local journeys and the monkey to http://127.0.0.1:3000
        // + Auth emulator :9099 by default, and uses BuildConfig.SERVER_URL + real Firebase only when
        // files/e2e-target == "prod" for the short (< 3 min) production smoke flow.
        create("e2e") {
            initWith(getByName("debug"))
            applicationIdSuffix = ".e2e"
            matchingFallbacks += "debug"
        }
    }

    buildFeatures {
        compose = true
        buildConfig = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_21
        targetCompatibility = JavaVersion.VERSION_21
    }

    // An error fails the build. No baseline: an error is fixed at its cause, and a check wrong for
    // this app is disabled alone, with why.
    lint {
        // Compose does not recompose on Locale.getDefault(), but the activity leaves
        // the locale out of its configChanges: a language change recreates it, and every screen reads the new locale.
        disable += "NonObservableLocale"
    }
}

kotlin {
    jvmToolchain(21)
}

apollo {
    service("vinarium") {
        packageName.set("com.polyforms.vinarium.graphql")
        // The schema and the operation documents are the iOS app's own: a query changed for iOS
        // is changed for Android too.
        schemaFiles.from(file("../../shared/schema.graphql"))
        srcDir(file("../../ios/Vinarium/Features"))
        generateKotlinModels.set(true)
        // As in ios/Vinarium/Generated/GraphQL/Schema/CustomScalars.
        listOf(
            "Appellation", "AttachmentId", "BeverageId", "BeverageName", "BottleDescription", "CellarId",
            "CellarName", "Classification", "CommentText", "ContentType", "Country", "Cuvee", "DateTime",
            "FileName", "GrapeVariety", "HexColor", "HouseholdId", "JournalEntryId", "Notes", "PersonName",
            "PlaceName", "Producer", "Region", "SignedUrl", "UserId",
        ).forEach { mapScalarToKotlinString(it) }
        listOf("ByteSize", "Rating", "Year").forEach { mapScalarToKotlinInt(it) }
        listOf("Celsius", "Eur", "Latitude", "Longitude", "Percentage").forEach { mapScalarToKotlinDouble(it) }
    }
}

dependencies {
    implementation(platform(libs.compose.bom))
    implementation(libs.compose.ui)
    implementation(libs.compose.ui.graphics)
    implementation(libs.compose.ui.tooling.preview)
    implementation(libs.compose.foundation)
    implementation(libs.compose.material3)
    implementation(libs.compose.material.icons)
    debugImplementation(libs.compose.ui.tooling)
    "e2eImplementation"(libs.compose.ui.tooling)

    implementation(libs.androidx.core.ktx)
    implementation(libs.androidx.activity.compose)
    implementation(libs.androidx.lifecycle.runtime.compose)
    implementation(libs.androidx.camera.camera2)
    implementation(libs.androidx.camera.lifecycle)
    implementation(libs.androidx.camera.view)
    implementation(libs.androidx.credentials)
    implementation(libs.androidx.credentials.play)
    implementation(libs.googleid)

    implementation(libs.kotlinx.coroutines.android)
    implementation(libs.kotlinx.coroutines.play)
    implementation(libs.kotlinx.serialization.json)
    implementation(libs.apollo.runtime)

    implementation(platform(libs.firebase.bom))
    implementation(libs.firebase.analytics)
    implementation(libs.firebase.auth)
    implementation(libs.sentry.android)

    testImplementation(libs.junit)
    testImplementation(libs.kotlinx.coroutines.test)
}
