plugins {
    id("com.android.library")
    id("org.jetbrains.kotlin.android")
}

group = "org.rescuemesh.transport"

android {
    namespace = "org.rescuemesh.transport"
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

dependencies {
    implementation("com.google.android.gms:play-services-nearby:19.5.1")
}
