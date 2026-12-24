import java.util.Base64

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val requiredReleaseDefines = listOf("SUPABASE_URL", "SUPABASE_ANON_KEY")
val isReleaseBuild = gradle.startParameter.taskNames.any {
    it.contains("Release", ignoreCase = true)
}
if (isReleaseBuild) {
    val decodedDefines = (project.findProperty("dart-defines") as? String)
        ?.split(",")
        .orEmpty()
        .filter { it.isNotBlank() }
        .mapNotNull { encoded ->
            runCatching {
                String(
                    Base64.getDecoder().decode(encoded),
                    Charsets.UTF_8,
                )
            }.getOrNull()
        }
        .toList()
    val missingDefines = requiredReleaseDefines.filter { key ->
        decodedDefines.none { define ->
            define.startsWith("$key=") &&
                define.substringAfter("=", "").isNotBlank()
        }
    }
    if (missingDefines.isNotEmpty()) {
        throw GradleException(
            "Release builds require ${missingDefines.joinToString()} via " +
                "--dart-define-from-file=supabase.local.json. " +
                "Run: dart run tool/build_release.dart",
        )
    }
}

android {
    namespace = "com.example.ksn_stitch_design_12_06_2026"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.ksn_stitch_design_12_06_2026"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}
