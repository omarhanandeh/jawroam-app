import java.util.Properties

plugins {
    id("com.android.application")
    // Firebase (T-6.1): reads android/app/google-services.json.
    id("com.google.gms.google-services")
    // Crashlytics: uploads the R8 mapping file of release builds, so Java and
    // Kotlin stack traces are readable in the console.
    id("com.google.firebase.crashlytics")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing: the upload keystore, from android/key.properties (never
// committed; see README "Release signing"). Without the file, release builds
// are signed with the debug key so `flutter run --release` still works, and
// the build says so: such a bundle can't be uploaded to Play.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties().apply {
    if (keystorePropertiesFile.exists()) {
        keystorePropertiesFile.inputStream().use { load(it) }
    }
}
val hasReleaseKeystore = keystorePropertiesFile.exists()

fun keystoreProperty(name: String): String =
    keystoreProperties.getProperty(name)?.takeIf { it.isNotBlank() }
        ?: throw GradleException("android/key.properties has no $name")

android {
    namespace = "com.jawroam.app"
    // flutter_local_notifications 23 and androidx.core 1.19 compile against
    // API 37 (only the compile SDK; targetSdk stays Flutter's default).
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications needs java.time on older Android.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.jawroam.app"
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
        if (hasReleaseKeystore) {
            create("release") {
                keyAlias = keystoreProperty("keyAlias")
                keyPassword = keystoreProperty("keyPassword")
                storeFile = file(keystoreProperty("storeFile"))
                storePassword = keystoreProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseKeystore) {
                signingConfigs.getByName("release")
            } else {
                // `quiet`: Flutter runs Gradle with -q, which hides `warn`.
                // Only when a release task runs, so debug builds stay quiet.
                val buildsRelease = gradle.startParameter.taskNames.any {
                    it.contains("release", ignoreCase = true)
                }
                if (buildsRelease) {
                    logger.quiet(
                        "WARNING: android/key.properties not found: this release " +
                            "build is signed with the DEBUG key and can't be " +
                            "uploaded to Google Play. See README, \"Release signing\".",
                    )
                }
                signingConfigs.getByName("debug")
            }
            // Flutter minifies release builds with R8; send its mapping.txt
            // to Crashlytics (the uploadCrashlyticsMappingFileRelease task
            // runs as part of the build, and needs network).
            configure<com.google.firebase.crashlytics.buildtools.gradle.CrashlyticsExtension> {
                mappingFileUploadEnabled = true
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

