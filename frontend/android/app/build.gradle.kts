import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val signingPropertiesFile = rootProject.file("key.properties")
val signingProperties = Properties().apply {
    if (signingPropertiesFile.isFile) {
        signingPropertiesFile.inputStream().use { load(it) }
    }
}

android {
    namespace = "com.example.banjir_sumbar"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.banjir_sumbar"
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

    buildTypes {
        release {
            val releaseStoreFile = signingProperties.getProperty("storeFile")
            val releaseStorePassword = signingProperties.getProperty("storePassword")
            val releaseKeyAlias = signingProperties.getProperty("keyAlias")
            val releaseKeyPassword = signingProperties.getProperty("keyPassword")
            val releaseSigningConfigured = listOf(releaseStoreFile, releaseStorePassword, releaseKeyAlias, releaseKeyPassword)
                .all { !it.isNullOrBlank() }
            if (releaseSigningConfigured) {
                val releaseKeystore = rootProject.file(releaseStoreFile!!)
                if (releaseKeystore.isFile) {
                    signingConfig = signingConfigs.create("releaseLocal") {
                        storeFile = releaseKeystore
                        storePassword = releaseStorePassword
                        keyAlias = releaseKeyAlias
                        keyPassword = releaseKeyPassword
                    }
                }
            }
        }
    }
}

gradle.taskGraph.whenReady {
    val releaseRequested = allTasks.any { it.name == "assembleRelease" || it.name == "bundleRelease" }
    if (releaseRequested) {
        val required = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
        if (required.any { signingProperties.getProperty(it).isNullOrBlank() }) {
            throw GradleException("Release signing is not configured. Fill android/key.properties using android/key.properties.example.")
        }
        val configuredKeystore = rootProject.file(signingProperties.getProperty("storeFile"))
        if (!configuredKeystore.isFile) {
            throw GradleException("Release keystore is missing at the path configured in android/key.properties.")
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
