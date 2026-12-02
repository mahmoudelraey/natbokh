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
subprojects {
    project.evaluationDependsOn(":app")
}

// Release builds run Android's "lint vital" check in the app AND in every plugin module
// (google_mobile_ads, audioplayers…). One of its detectors crashes on the Kotlin version
// Flutter now uses (LintDriver.handleDetectorError) and fails the whole build. Lint is
// only advice: skip those tasks everywhere. (Run lint by hand with: ./gradlew :app:lintDebug)
subprojects {
    tasks.configureEach {
        if (name.startsWith("lintVital")) {
            enabled = false
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
