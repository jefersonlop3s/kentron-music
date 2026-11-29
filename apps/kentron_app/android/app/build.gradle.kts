plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.kentron.kentron_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.kentron.kentron_app"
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
        // Uma ABI só: o pacote Android nasce arm64-v8a (ADR-0021).
        // v7a e x86_64 ficam de fora — o `ort` não tem binário v7a e o
        // emulador da Apple Silicon é arm64.
        ndk {
            abiFilters += listOf("arm64-v8a")
        }
    }

    packaging {
        jniLibs {
            // O APK nasce arm64-v8a; os artefatos de engine para v7a/x86_64
            // não têm uso e só incham o pacote.
            excludes += listOf("lib/armeabi-v7a/**", "lib/x86_64/**")
        }
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

// O cdylib do Rust depende de libc++_shared.so; o NDK a fornece, mas o
// Flutter não a empacota. Copia a biblioteca do NDK para o jniLibs do APK.
val jniLibsGerados = layout.buildDirectory.dir("generated/jniLibs")
val copiarLibCppShared = tasks.register<Copy>("copiarLibCppShared") {
    from(
        fileTree("${android.ndkDirectory}/toolchains/llvm/prebuilt") {
            include("*/sysroot/usr/lib/aarch64-linux-android/libc++_shared.so")
        }
    ) {
        eachFile { path = name }
    }
    into(jniLibsGerados.get().asFile.resolve("arm64-v8a"))
}
android.sourceSets["main"].jniLibs.srcDir(jniLibsGerados.get().asFile)
tasks.matching { it.name.startsWith("merge") && it.name.endsWith("JniLibFolders") }
    .configureEach { dependsOn(copiarLibCppShared) }

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
