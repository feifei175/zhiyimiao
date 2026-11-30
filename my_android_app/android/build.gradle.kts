// android/build.gradle.kts
buildscript {
    repositories {
        google()
        mavenCentral()
    }
    dependencies {
        // 使用一个广泛兼容的 Android Gradle 插件版本
        // 注意：这个版本需要与你的 Flutter 版本匹配，通常 7.4.x / 8.1.x 是安全的选择
        classpath("com.android.tools.build:gradle:8.1.0")
        // 如果你的项目使用 Kotlin，请取消下面这行的注释并设置合适的版本
        // classpath("org.jetbrains.kotlin:kotlin-gradle-plugin:1.9.0")
    }
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

// 以下是你原有的自定义构建目录代码，可以暂时保留，
// 但如果替换后构建成功，建议你注释掉这些自定义代码，因为它们可能是问题的另一来源。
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

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}        