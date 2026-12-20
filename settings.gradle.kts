// https://developer.android.com/build#settings-file
pluginManagement {
    repositories {
        gradlePluginPortal()
        google()
        mavenCentral()
    }
}

dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.PREFER_PROJECT)
    repositories {
        google()
        mavenCentral()
        mavenLocal()
        maven("https://jitpack.io")
        maven("https://storage.googleapis.com/download.flutter.io")
    }
}

rootProject.name = "CloudStream"
include(":app", ":shared", ":library", ":docs", ":desktopApp")

val flutterInclude = File(settingsDir, "flutter_module/.android/include_flutter.groovy")
if (flutterInclude.exists()) {
    apply(from = flutterInclude)
}
