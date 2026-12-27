plugins {
    id("com.android.library")
    id("org.jetbrains.kotlin.android")
}

group = "org.rescuemesh.device"

android {
    namespace = "org.rescuemesh.device"
    compileSdk = 37

    defaultConfig {
        minSdk = 26
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}
