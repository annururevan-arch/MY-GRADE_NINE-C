# NINTH GRADE C - CHAMPIONS (Android WebView)

This is the Android wrapper project for the existing class website.

- Website: https://my-gradenine-c.vercel.app/
- Application ID: id.ninthgradec.champions
- Minimum Android: 6.0 (API 23)
- Language: Kotlin
- Web engine: Android System WebView

## Build

Open this `android-webview` folder in Android Studio, allow Gradle sync, then run:

```bash
gradle assembleDebug
```

The debug APK is generated at:

`app/build/outputs/apk/debug/app-debug.apk`

## Important testing

Before distributing the APK, test login/session persistence, file uploads, camera/microphone permissions, voice calls, external links, and Android back navigation on multiple Android devices.

The app requires an internet connection. The website remains the source of app content and updates.
