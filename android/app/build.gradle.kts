plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    // =========================================================================
    // PLAY STORE RELEASE CHECKLIST (Before public Play Store distribution):
    // 1. Replace placeholder `applicationId` ("com.example.sohba") below with a
    //    unique reverse-domain ID (e.g. "com.sohba.app") — Google Play rejects
    //    the "com.example.*" prefix. Update `namespace` and Kotlin package
    //    names (MainActivity.kt, SohbaWidgetProvider.kt) to match if renaming.
    // 2. Configure a release upload keystore via `android/key.properties`
    //    (keep `key.properties` and `.jks` files OUT of Git) and add a
    //    `signingConfigs { create("release") { ... } }` block, then switch
    //    `buildTypes.release.signingConfig` from debug to release.
    // 3. Build Play Store bundle via: `flutter build appbundle --release`.
    // =========================================================================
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
        // RELEASE CHECKLIST: Change from "com.example.sohba" before Play Store upload.
        applicationId = "com.example.sohba"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        multiDexEnabled = true
    }

    buildTypes {
        release {
            // RELEASE CHECKLIST: Replace with `signingConfigs.getByName("release")`
            // backed by your Play Store upload keystore (`android/key.properties`)
            // before publishing. Kept on debug signing for local APK builds.
            signingConfig = signingConfigs.getByName("debug")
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