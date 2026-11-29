import java.util.Properties

plugins {
    id("com.android.application")

    // Firebase configuration.
    id("com.google.gms.google-services")

    // Flutter Gradle plugin.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.student_academic_planner"

    // The notification plugin requires Android compile SDK 36 or newer.
    compileSdk = maxOf(flutter.compileSdkVersion, 36)

    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Required for scheduled notifications.
        isCoreLibraryDesugaringEnabled = true

        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.example.student_academic_planner"

        // Notification plugin v21 requires Android API 24 or newer.
        minSdk = maxOf(flutter.minSdkVersion, 24)

        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        multiDexEnabled = true
    }

    val releaseKeyPropertiesFile = rootProject.file("key.properties")
    val releaseKeyProperties = Properties().apply {
        if (releaseKeyPropertiesFile.exists()) {
            releaseKeyPropertiesFile.inputStream().use(::load)
        }
    }

    if (releaseKeyPropertiesFile.exists()) {
        signingConfigs {
            create("release") {
                keyAlias = releaseKeyProperties.getProperty("keyAlias")
                keyPassword = releaseKeyProperties.getProperty("keyPassword")
                storeFile = rootProject.file(
                    releaseKeyProperties.getProperty("storeFile"),
                )
                storePassword = releaseKeyProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            // Never sign a release build with the public debug keystore.
            if (releaseKeyPropertiesFile.exists()) {
                signingConfig = signingConfigs.getByName("release")
            }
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
    // Java API desugaring required by the notification plugin.
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
