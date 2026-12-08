import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing (docs/LIVE-ZETTEN.md): android/key.properties on the PC, or
// environment variables in the GitHub Action. Neither is in Git.
val keyProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}

fun signingValue(property: String, env: String): String? =
    System.getenv(env)?.takeIf { it.isNotBlank() } ?: keyProperties.getProperty(property)

val releaseStoreFile = signingValue("storeFile", "SKITRACKER_KEYSTORE_PATH")

android {
    namespace = "nl.skitracker.skitracker"
    // permission_handler_android needs compileSdk 37 or newer.
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "nl.skitracker.skitracker"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // maplibre_gl needs Android 7.0 (API 24) or newer.
        minSdk = maxOf(flutter.minSdkVersion, 24)
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (releaseStoreFile != null) {
            create("release") {
                storeFile = file(releaseStoreFile)
                storePassword = signingValue("storePassword", "SKITRACKER_KEYSTORE_PASSWORD")
                keyAlias = signingValue("keyAlias", "SKITRACKER_KEY_ALIAS") ?: "upload"
                keyPassword = signingValue("keyPassword", "SKITRACKER_KEY_PASSWORD")
                    ?: signingValue("storePassword", "SKITRACKER_KEYSTORE_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            // Without a release key (fresh clone) the debug key is used, so
            // `flutter run --release` still works. Such an APK cannot update a real one.
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
        }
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

dependencies {
    // NotificationCompat for the recording notification (RecordingService.kt).
    implementation("androidx.core:core-ktx:1.13.1")
    // Talks to the Galaxy Watch app (WatchLink.kt). Free, part of Google Play services.
    implementation("com.google.android.gms:play-services-wearable:19.0.0")
}
