
import org.jetbrains.kotlin.gradle.dsl.JvmTarget
import org.jetbrains.kotlin.gradle.tasks.KotlinCompile

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()

rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}

// Установка compileSdk 36 для Android Library-модулей
subprojects {
    beforeEvaluate {
        plugins.withId("com.android.library") {
            val android =
                extensions.findByName("android")
                    as? com.android.build.api.dsl.LibraryExtension

            android?.compileSdk = 36
        }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

// Выравнивание AndroidX и JVM
subprojects {
    configurations.all {
        resolutionStrategy.eachDependency {
            if (requested.group == "androidx.core" &&
                requested.name.startsWith("core")
            ) {
                useVersion("1.13.1")
            }

            if (requested.group == "androidx.activity" &&
                requested.name.startsWith("activity")
            ) {
                useVersion("1.9.3")
            }
        }
    }

    // Java -> JVM 17
    tasks.withType(JavaCompile::class.java).configureEach {
        sourceCompatibility = "17"
        targetCompatibility = "17"
    }

    // Kotlin -> JVM 17
    tasks.withType(KotlinCompile::class.java).configureEach {
        compilerOptions {
            jvmTarget.set(JvmTarget.JVM_17)
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}

