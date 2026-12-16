# Trashly

Flutter frontend for **Trashly** (`com.trashly.app`), an anonymous campus community and social app for NIT Warangal students.

## Features

- **Student Authentication & Onboarding** (`/sign-in`, `/onboarding/identity`): Institutional Google OAuth (`@student.nitw.ac.in`) and anonymous handle setup (Alumni Login is marked Coming Soon).
- **Campus Feed & Search** (`/feed`, `/feed/search`, `/create-post`, `/thread/:id`): Standard posts, polls, Whisper Audio notes with voice masking, and thread discussions.
- **Guess Who Confessions** (`/confessions`, `/confessions/new`, `/confessions/:id/guesses`): Anonymous confessions with clues and community guesses.
- **Official Campus Hub** (`/campus`): Verified campus events with reminders, opportunities/fellowships, and Ask Alumni (Coming Soon).
- **Campus Connect & Direct Messages** (`/connect`, `/messages`, `/chat/:id/reveal`): Match deck swiping, ephemeral 1-on-1 chats, mutual identity reveal, and Voice/Video Call (Coming Soon).
- **Profile & Settings** (`/profile`, `/profile/change-deck`, `/profile/account`, `/profile/privacy`, `/profile/about`): Match deck customization, privacy controls, and Light/Dark theme switching.

## Getting Started

### Prerequisites

- Flutter SDK (`sdk: ^3.14.0` in [pubspec.yaml](pubspec.yaml))
- Android SDK (`minSdk` 23+)

### Install Dependencies

```bash
flutter pub get
```

### Run in Offline Demo Mode

Run with the built-in in-memory demo backend, demo login, and seeded posts/chats:

```bash
flutter run --dart-define=DEMO_AUTH=true
```

### Run Against a Backend Server

By default, `API_BASE_URL` points to `http://localhost:8000/api/v1` in debug/profile builds and `https://api.trashly.me/api/v1` in release builds, and `WS_BASE_URL` is derived from it (`/ws/realtime`).

```bash
# Against a remote/LAN backend:
flutter run --dart-define=API_BASE_URL=https://api.trashly.me/api/v1

# Or for local ADB testing on port 8000:
adb reverse tcp:8000 tcp:8000
flutter run
```

See [lib/core/config/app_config.dart](lib/core/config/app_config.dart) and [docs/API_ENDPOINTS.md](docs/API_ENDPOINTS.md) for environment flags and REST/WebSocket contracts.

## Verification

```bash
flutter analyze
flutter test
```
