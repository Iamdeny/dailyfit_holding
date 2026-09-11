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

// Безопасная установка compileSdk 36 для всех Android Library-модулей под AGP 9.x
subprojects {
    plugins.withId("com.android.library") {
        val androidComponents = extensions.findByName("androidComponents") as? com.android.build.api.variant.LibraryAndroidComponentsExtension
        androidComponents?.finalizeDsl { dsl ->
            dsl.compileSdk = 36
        }
    }
}

// Зависимость оценки проектов (необходима для работы некоторых Flutter-плагинов)
subprojects {
    if (project.name != "app") {
        project.evaluationDependsOn(":app")
    }
}

// Выравнивание зависимостей AndroidX и принудительный таргетинг на JVM 17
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
