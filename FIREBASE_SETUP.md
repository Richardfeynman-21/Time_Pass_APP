# Firebase & Push Notifications Setup (Trashly)

The Flutter client (`my-frontend`) is pre-wired for `firebase_core`, `firebase_messaging`, `flutter_local_notifications`, Android notification channels (`matches`, `messages`, `confessions`), contextual post-login permission requests, and deep-linking (`data['route']`).

To enable live push notifications in your Firebase project, drop in the manual console files below:

---

## 1. Run `flutterfire configure` (Recommended)
From `/mnt/Ubuntu/Trashly/my-frontend`:
```bash
dart pub global activate flutterfire_cli
flutterfire configure --project=<your-firebase-project-id> --android-package-name=com.trashly.app
```
This generates `lib/firebase_options.dart` and places the platform config files automatically. If you add `lib/firebase_options.dart`, update `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)` in `lib/core/notifications/push_notification_service.dart`.

---

## 2. Manual Console Files
1. **Android (`google-services.json`):**
   - Download from Firebase Console → Project Settings → Your Android App (`com.trashly.app`).
   - Place at: `my-frontend/android/app/google-services.json`
   - `android/app/build.gradle.kts` automatically applies `com.google.gms.google-services` as soon as `google-services.json` exists.
2. **iOS (`GoogleService-Info.plist`) — when `ios/` target is created:**
   - Run `flutter create --platforms=ios .` inside `my-frontend/` if you haven't created an iOS runner yet.
   - Download `GoogleService-Info.plist` from Firebase Console and add it to `my-frontend/ios/Runner/GoogleService-Info.plist` via Xcode (`Copy items if needed`).
   - Enable **Push Notifications** and **Background Modes → Remote notifications** in Xcode Signing & Capabilities, and upload your APNs Key (`.p8`) to Firebase Console → Cloud Messaging.
3. **Android Monochrome Status Bar Icon (`ic_stat_trashly.png`):**
   - A clean vector fallback currently exists at `android/app/src/main/res/drawable/ic_stat_trashly.xml` so builds succeed immediately.
   - To replace it with your custom PNG icon, generate a **white-on-transparent monochrome** PNG named `ic_stat_trashly.png` across `drawable-mdpi`, `drawable-hdpi`, `drawable-xhdpi`, `drawable-xxhdpi`, and `drawable-xxxhdpi` under `android/app/src/main/res/` and delete `drawable/ic_stat_trashly.xml`.

---

## 3. Running Against Your Backend
```bash
flutter run \
  --dart-define=API_BASE_URL=https://api.trashly.app/api/v1
```
- `WS_BASE_URL` is automatically derived from `API_BASE_URL` (`ws://` or `wss://` + `/ws/realtime`), or can be overridden explicitly via `--dart-define=WS_BASE_URL=...`.
- For local ADB device testing: `adb reverse tcp:8000 tcp:8000` and omit `--dart-define` (defaults to `http://localhost:8000/api/v1`).
