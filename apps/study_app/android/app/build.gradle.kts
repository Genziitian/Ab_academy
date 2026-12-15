import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// App name and package, in one place: android/app_identity.properties.
val identity = Properties().apply {
    load(FileInputStream(rootProject.file("app_identity.properties")))
}
val appId = identity["applicationId"] as String
val appName = identity["appName"] as String
val placeholderIdentity = appId.startsWith("com.yourcompany") || appName == "Study App"

// Upload keystore. `android/key.properties` is gitignored. Use a NEW key for
// this app on the client's account; never reuse another app's upload key.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasKeystore = keystorePropertiesFile.exists()
if (hasKeystore) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    // Internal code namespace only; the store identity is applicationId.
    namespace = "app.study"
    // Google Play requires target API 35+ for new apps; 36 from 31 Aug 2026.
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        applicationId = appId
        // Supabase Auth and Play Billing both work from 24.
        minSdk = 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        resValue("string", "app_name", appName)
    }

    signingConfigs {
        if (hasKeystore) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // Unsigned rather than debug-signed without key.properties: Play
            // rejects debug-signed bundles.
            signingConfig = if (hasKeystore) signingConfigs.getByName("release") else null
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

// Stop a store build that still carries the placeholder name or package.
gradle.taskGraph.whenReady {
    if (placeholderIdentity && allTasks.any { it.name.contains("Release") }) {
        throw GradleException(
            "Set applicationId and appName in android/app_identity.properties before a release build.",
        )
    }
}

flutter {
    source = "../.."
}
