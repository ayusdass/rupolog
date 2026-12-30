plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The permanent key stays outside the project. See docs/set-up-firebase.md.
val keyFolder = File(System.getProperty("user.home"), "Rupolog-signing-key")

android {
    namespace = "com.ayus.rupolog"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.ayus.rupolog"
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

    // Packs the native parts tighter, so the file is easier to send to friends.
    packaging {
        jniLibs.useLegacyPackaging = true
    }

    signingConfigs {
        if (File(keyFolder, "rupolog.p12").exists()) {
            create("permanent") {
                storeFile = File(keyFolder, "rupolog.p12")
                storePassword = File(keyFolder, "password.txt").readText().trim()
                keyAlias = "rupolog"
                keyPassword = storePassword
            }
        }
    }

    buildTypes {
        release {
            // Without the permanent key, as in someone else's copy, the test key
            // is used. Such a build cannot update the real app.
            signingConfig = signingConfigs.findByName("permanent") ?: signingConfigs.getByName("debug").also {
                logger.warn("WARNING: no permanent key in $keyFolder. A release built now cannot update the real app.")
            }
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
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
