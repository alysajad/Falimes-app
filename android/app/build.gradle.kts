import java.util.Properties
import java.io.FileInputStream
import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val signingProperties = Properties()
val dartDefines = (project.findProperty("dart-defines") as? String).orEmpty()
    .split(',').filter { it.isNotBlank() }.associate {
        val entry = String(Base64.getDecoder().decode(it), Charsets.UTF_8).split('=', limit = 2)
        entry[0] to entry.getOrElse(1) { "" }
    }
// A separate, sample-data-only APK for client review; never a store release.
val clientPreview = dartDefines["APP_ENV"] == "preview"
val signingPropertiesFile = rootProject.file("key.properties")
if (signingPropertiesFile.exists()) signingProperties.load(FileInputStream(signingPropertiesFile))

android {
    namespace = "com.falimees.falimees"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Client-owned store identifier. Keep Firebase registration aligned.
        applicationId = "com.falimees.falimees"
        if (clientPreview) {
            applicationIdSuffix = ".preview"
            versionNameSuffix = "-preview"
        }
        manifestPlaceholders["appLabel"] = if (clientPreview) "Falimees Preview" else "Falimees"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (signingPropertiesFile.exists()) {
            create("release") {
                keyAlias = signingProperties.getProperty("keyAlias")
                keyPassword = signingProperties.getProperty("keyPassword")
                storeFile = file(signingProperties.getProperty("storeFile"))
                storePassword = signingProperties.getProperty("storePassword")
            }
        }
    }
    buildTypes {
        release {
            if (clientPreview) {
                signingConfig = signingConfigs.getByName("debug")
            } else if (signingPropertiesFile.exists()) {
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

gradle.taskGraph.whenReady {
    if (allTasks.any { it.name.contains("Release") }) {
        if (clientPreview) {
            if (allTasks.any { it.name == "bundleRelease" || it.name == "signReleaseBundle" } ||
                dartDefines["ENABLE_DEMO"] != "true" || dartDefines["ENABLE_PUSH"] != "false" ||
                !dartDefines["SUPABASE_URL"].isNullOrBlank() || !dartDefines["SUPABASE_ANON_KEY"].isNullOrBlank()) {
                throw GradleException("Client previews are sample-only APKs: enable demo, disable push, omit backend credentials, and do not build a store bundle.")
            }
        } else {
            if (!signingPropertiesFile.exists()) {
                throw GradleException("Configure client release signing in android/key.properties before building a release.")
            }
            if (dartDefines["APP_ENV"] != "production" || dartDefines["ENABLE_DEMO"] != "false" || dartDefines["LEGAL_APPROVED"] != "true") {
                throw GradleException("Production configuration required. Run release:preflight with config/release.local.json, then pass that file using --dart-define-from-file.")
            }
        }
    }
}
