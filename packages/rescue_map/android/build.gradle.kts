plugins {
    id("com.android.library")
    id("org.jetbrains.kotlin.android")
}

group = "org.rescuemesh.map"

android {
    namespace = "org.rescuemesh.map"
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
    // OpenGL ES, because old and cheap phones draw with it most reliably.
    implementation("org.maplibre.gl:android-sdk-opengl:13.7.1")
}

/**
 * MapLibre asks for letters in files of 256. While one is missing, it leaves out
 * everything in that part of the map, also the streets. So every file is there, and
 * those of writings that the app does not show are empty.
 */
abstract class EmptyLetters : DefaultTask() {
    @get:InputDirectory
    @get:PathSensitive(PathSensitivity.RELATIVE)
    abstract val letters: DirectoryProperty

    @get:OutputDirectory
    abstract val assets: DirectoryProperty

    @TaskAction
    fun write() {
        val folder = assets.get().asFile
        folder.deleteRecursively()
        val fonts = letters.get().asFile.listFiles().orEmpty().filter { it.isDirectory }
        check(fonts.isNotEmpty())
        for (font in fonts) {
            val target = folder.resolve("rescue_map/letters/${font.name}").apply { mkdirs() }
            for (first in 0..0xFF00 step 256) {
                val name = "$first-${first + 255}"
                if (font.resolve("$name.pbf").exists()) continue
                val stack = field(1, font.name.toByteArray()) + field(2, name.toByteArray())
                target.resolve("$name.pbf").writeBytes(field(1, stack))
            }
        }
    }

    /** A field of a protocol buffer that is shorter than 128 bytes. */
    private fun field(number: Int, content: ByteArray): ByteArray {
        check(content.size < 128)
        return byteArrayOf((number * 8 + 2).toByte(), content.size.toByte()) + content
    }
}

val emptyLetters = tasks.register<EmptyLetters>("emptyLetters") {
    letters = layout.projectDirectory.dir("src/main/assets/rescue_map/letters")
}

androidComponents {
    onVariants { variant ->
        variant.sources.assets?.addGeneratedSourceDirectory(emptyLetters, EmptyLetters::assets)
    }
}
