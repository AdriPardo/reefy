import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services") apply false
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}

fun signingValue(property: String, envName: String): String? {
    val fromFile = keystoreProperties.getProperty(property)?.trim()
    if (!fromFile.isNullOrEmpty()) {
        return fromFile
    }
    return System.getenv(envName)?.trim()?.takeIf { it.isNotEmpty() }
}

// These names must not match SigningConfig properties. Inside the
// signingConfigs lambda, an unqualified `storePassword` reads the property
// itself (still empty) and the assignment stores null. That reaches
// signReleaseBundle as a NullPointerException.
val releaseStoreFile = signingValue("storeFile", "ANDROID_KEYSTORE_PATH")
val releaseStorePassword = signingValue("storePassword", "ANDROID_KEYSTORE_PASSWORD")
val releaseKeyAlias = signingValue("keyAlias", "ANDROID_KEY_ALIAS")
val releaseKeyPassword = signingValue("keyPassword", "ANDROID_KEY_PASSWORD")
val releaseSigningInputs =
    mapOf(
        "storeFile (ANDROID_KEYSTORE_PATH or storeFile)" to releaseStoreFile,
        "storePassword (ANDROID_KEYSTORE_PASSWORD or storePassword)" to releaseStorePassword,
        "keyAlias (ANDROID_KEY_ALIAS or keyAlias)" to releaseKeyAlias,
        "keyPassword (ANDROID_KEY_PASSWORD or keyPassword)" to releaseKeyPassword,
    )
val missingReleaseSigning = releaseSigningInputs.filterValues { it.isNullOrEmpty() }.keys
val hasReleaseKeystore = missingReleaseSigning.isEmpty()
if (missingReleaseSigning.isNotEmpty() && missingReleaseSigning.size < releaseSigningInputs.size) {
    throw GradleException(
        "Release signing is incomplete. Missing: ${missingReleaseSigning.joinToString(", ")}."
    )
}

android {
    namespace = "com.reefyapp.game"
    // 37 satisfies flutter_local_notifications 23 / androidx.core 1.19.
    // The Play target stays 36.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications needs java.time on older Android.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.reefyapp.game"
        // 24 matches the launcher-icon config and the Flutter default.
        // 36 is the Play target required for updates after August 2026.
        minSdk = 24
        targetSdk = 36
        // `--build-number` sets flutter.versionCode. ANDROID_BUILD_NUMBER overrides it.
        versionCode = System.getenv("ANDROID_BUILD_NUMBER")?.toIntOrNull() ?: flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                storeFile = rootProject.file(releaseStoreFile!!)
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        release {
            // Debug signing keeps a local release build working before the upload key exists.
            signingConfig =
                if (hasReleaseKeystore) {
                    signingConfigs.getByName("release")
                } else {
                    signingConfigs.getByName("debug")
                }
        }
    }
}

if (hasReleaseKeystore) {
    val configuredRelease = android.signingConfigs.getByName("release")
    val missingApplied =
        listOf(
            "storeFile" to configuredRelease.storeFile?.path,
            "storePassword" to configuredRelease.storePassword,
            "keyAlias" to configuredRelease.keyAlias,
            "keyPassword" to configuredRelease.keyPassword,
        ).filter { it.second.isNullOrEmpty() }.map { it.first }
    if (missingApplied.isNotEmpty()) {
        throw GradleException(
            "Release signingConfig was not applied. Missing: ${missingApplied.joinToString(", ")}."
        )
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
