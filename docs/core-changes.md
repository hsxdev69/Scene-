# Core Changes Log (SCENE)

Per `docs/SCENE-PRD-Antigravity.md` Section 5, every touch to the existing CloudStream Kotlin core is documented here so upstream merges remain straightforward.

## Phase 0 — Flutter Module Setup
- `settings.gradle.kts`: switched `RepositoriesMode` to `PREFER_PROJECT`, added Flutter Maven repository, and conditionally applied `flutter_module/.android/include_flutter.groovy`.
- `build.gradle.kts`: added `allprojects.repositories` (incl. `jitpack.io` and Flutter Maven) so `:app` and `:flutter` resolve all dependencies under `PREFER_PROJECT`.
- `gradle.properties`: set `org.gradle.configuration-cache=false` because Flutter's `FlutterTask` invokes `Task.project` at execution time.
- `app/build.gradle.kts`: added conditional `implementation(project(":flutter"))` dependency.
- `app/src/main/AndroidManifest.xml`: registered `.scene.SceneFlutterActivity` and added `tools:overrideLibrary` for `:flutter` to preserve `minSdk 23`.
- `app/src/main/java/com/lagradost/cloudstream3/scene/SceneFlutterActivity.kt`: added minimal `FlutterActivity` host.
- `app/src/main/java/com/lagradost/cloudstream3/ui/account/AccountSelectActivity2.kt`: routed `navigateToMainActivity()` to `SceneFlutterActivity` for Phase 0 launch proof.
