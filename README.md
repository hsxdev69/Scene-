# PanFlix

**FILMS • STORIES • TONIGHT**

[![Download PanFlix APK](https://img.shields.io/badge/Download-PanFlix%20APK%20(arm64)-C1272D?style=for-the-badge&logo=android&logoColor=white)](https://github.com/hsxdev69/Scene-/releases/latest/download/PanFlix-arm64.apk)

- **Direct APK Download:** [PanFlix-arm64.apk](https://github.com/hsxdev69/Scene-/releases/latest/download/PanFlix-arm64.apk) (`55.33 MB`)

PanFlix is a warm, editorial-inspired Android cinema app built with a Flutter UI and a high-performance native media engine.

## Features

- **Cream Editorial Shelf UI:** Paper-cream (`#F4EDE1`) and cinema-red (`#C1272D`) aesthetic with serif display typography.
- **Portrait-First Player:** Clean touch controls, double-tap ±10s seek, hold-for-2x playback, brightness/volume gesture HUD, and Hindi-default audio/subtitle selection.
- **Search & Discovery:** Smooth search bar expansion, live filtering, trending & recent history, and curated shelves.
- **Offline Downloads & My List:** Save titles for offline viewing and manage your personal shelf.

## Tech Stack

- **UI:** Flutter (`flutter_module`) with Riverpod state management and custom animations.
- **Android Host:** Kotlin + Media3 (`arm64-v8a`).
- **Package ID:** `com.harshal.panflix`

## Building

1. Prepare the Flutter module:
   ```bash
   cd flutter_module
   flutter pub get
   dart run pigeon --input pigeons/scene_bridge.dart
   flutter test
   ```
2. Build the release APK:
   ```bash
   ./gradlew assemblePrereleaseRelease
   ```
