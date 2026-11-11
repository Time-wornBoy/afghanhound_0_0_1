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
    // AGP test configuration uses relative paths, which cannot cross Windows drives.
    // Keep external plugins on their source drive when the Pub cache is elsewhere.
    val bool_SameDrive = project.projectDir.toPath().root == newBuildDir.asFile.toPath().root
    val newSubprojectBuildDir: Directory = if (bool_SameDrive) {
        newBuildDir.dir(project.name)
    } else {
        project.layout.projectDirectory.dir("build")
    }
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
    // tflite_flutter 0.12.1 uses Java 11 but leaves Kotlin's JVM target unset.
    if (project.name == "tflite_flutter") {
        tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinJvmCompile>().configureEach {
            compilerOptions.jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_11)
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
