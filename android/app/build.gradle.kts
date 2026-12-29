import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseKeystore = keystorePropertiesFile.exists()
if (hasReleaseKeystore) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

android {
    // Keep namespace as "com.example.sohba" so Kotlin packages (MainActivity,
    // SohbaWidgetProvider) and AndroidManifest relative class names stay intact,
    // while applicationId uses the production package ID "com.sohba.app".
    namespace = "com.example.sohba"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // مطلوب لـ flutter_local_notifications (Java 8+ APIs على Android < 8)
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.sohba.app"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        multiDexEnabled = true
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                val storeFilePath = keystoreProperties.getProperty("storeFile")
                    ?: error("Missing 'storeFile' property in android/key.properties")
                val resolvedStoreFile = file(storeFilePath).let { candidate ->
                    if (candidate.exists()) candidate else rootProject.file(storeFilePath)
                }
                require(resolvedStoreFile.exists()) {
                    "Release keystore file not found at: ${resolvedStoreFile.absolutePath}"
                }
                storeFile = resolvedStoreFile
                storePassword = keystoreProperties.getProperty("storePassword")
                    ?: error("Missing 'storePassword' property in android/key.properties")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                    ?: error("Missing 'keyAlias' property in android/key.properties")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                    ?: error("Missing 'keyPassword' property in android/key.properties")
            }
        }
    }

    buildTypes {
        release {
            if (hasReleaseKeystore) {
                signingConfig = signingConfigs.getByName("release")
            } else {
                logger.warn(
                    "WARNING: android/key.properties not found - falling back to debug signing for release build. " +
                        "Local builds remain usable, but CI/production releases require a real keystore."
                )
                signingConfig = signingConfigs.getByName("debug")
            }
            // ✅ تعطيل R8/ShrinkResources — الأسباب الرئيسية لـ "التطبيق بيقفل بعد التثبيت"
            isMinifyEnabled = false
            isShrinkResources = false
            // للتأكد من عدم حذف أي كلاس من المكتبات
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
        debug {
            isMinifyEnabled = false
            isShrinkResources = false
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}