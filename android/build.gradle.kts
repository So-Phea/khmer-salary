allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val isWindows = System.getProperty("os.name").lowercase().contains("win")
val isCi = System.getenv("CI") != null
val newBuildDir: Directory =
    if (isWindows && !isCi && rootProject.projectDir.absolutePath.any { it.code > 127 }) {
        rootProject.layout.buildDirectory
            .dir("C:/Users/khmer/.gemini/antigravity/brain/6c3d9274-0557-4b68-bf78-6dcfbaf9dfeb/scratch/gradle_build")
            .get()
    } else {
        rootProject.layout.buildDirectory.dir("../../build").get()
    }
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
