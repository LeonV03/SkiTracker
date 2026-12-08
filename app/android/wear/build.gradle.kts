import java.util.Properties

// The Galaxy Watch (Wear OS) app: a tile and a screen that show the recording
// running on the phone, with a pause button. Docs: docs/HORLOGE.md.
plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

// Same release key as the phone app (app/build.gradle.kts): the Wear OS Data
// Layer only connects apps with the same applicationId and signing key.
val keyProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}

fun signingValue(property: String, env: String): String? =
    System.getenv(env)?.takeIf { it.isNotBlank() } ?: keyProperties.getProperty(property)

val releaseStoreFile = signingValue("storeFile", "SKITRACKER_KEYSTORE_PATH")?.let {
    // Relative paths in key.properties are relative to the app module, as there.
    val f = File(it)
    if (f.isAbsolute) f else rootProject.file("app/$it")
}

android {
    namespace = "nl.skitracker.skitracker.wear"
    compileSdk = 37

    defaultConfig {
        applicationId = "nl.skitracker.skitracker"
        // Wear OS 3 or newer (Galaxy Watch 4 and later).
        minSdk = 30
        targetSdk = 35
        // The release workflow passes the tag and run number, like the phone app.
        versionCode = (project.findProperty("wearVersionCode") as String?)?.toInt() ?: 1
        versionName = project.findProperty("wearVersionName") as String? ?: "1.0.0"
    }

    signingConfigs {
        if (releaseStoreFile != null) {
            create("release") {
                storeFile = releaseStoreFile
                storePassword = signingValue("storePassword", "SKITRACKER_KEYSTORE_PASSWORD")
                keyAlias = signingValue("keyAlias", "SKITRACKER_KEY_ALIAS") ?: "upload"
                keyPassword = signingValue("keyPassword", "SKITRACKER_KEY_PASSWORD")
                    ?: signingValue("storePassword", "SKITRACKER_KEYSTORE_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    implementation("androidx.core:core-ktx:1.13.1")
    implementation("com.google.android.gms:play-services-wearable:19.0.0")
    implementation("androidx.wear.tiles:tiles:1.4.1")
    implementation("androidx.wear.protolayout:protolayout:1.2.1")
    implementation("com.google.guava:guava:33.3.1-android")
}
