# Trashly Frontend — API Endpoints & Architecture Contract

This document maps every REST endpoint, WebSocket stream, environment flag, and navigation surface wired in the current `trashly` Flutter client.

---

## 1. Runtime Configuration & Offline Demo Mode

Environment flags are read from `--dart-define` in `lib/core/config/app_config.dart`:

| Flag | Default | Purpose |
| --- | --- | --- |
| `API_BASE_URL` | `http://localhost:8000/api/v1` (debug/profile/test) / `https://api.trashly.me/api/v1` (release) | Base URL for all REST calls via `Dio` (`lib/core/network/api_client.dart`). |
| `WS_BASE_URL` | Derived from `API_BASE_URL` (`ws://` or `wss://` + `/ws/realtime`) | WebSocket endpoint for `RealtimeService` (`lib/core/network/realtime_service.dart`). |
| `DEMO_AUTH` | `false` (`AppConfig.demoAuthMode`, aliased as `kDemoAuthMode` in `auth_provider.dart`) | When `true` (`--dart-define=DEMO_AUTH=true`), `ApiClient` routes HTTP requests through the stateful in-memory `DemoBackendAdapter` and `DemoGoogleOAuthService`. When `false` (default), real backend HTTP and Google Sign-In flows are used. |
| `FIREBASE_*` | `""` | Optional `--dart-define` overrides (`FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_MESSAGING_SENDER_ID`, `FIREBASE_PROJECT_ID`, `FIREBASE_STORAGE_BUCKET`). |

### Wired Packages (`pubspec.yaml`)
- **HTTP & Auth Tokens:** `dio` + `flutter_secure_storage` (JWT access/refresh tokens) + `shared_preferences` (session/theme/draft metadata)
- **Realtime & Push:** `web_socket_channel`, `firebase_core`, `firebase_messaging`, `flutter_local_notifications`
- **Media & Audio:** `image_picker`, `flutter_image_compress`, `video_compress`, `video_player`, `record`, `just_audio`, `permission_handler`, `path_provider`

---

## 2. Navigation & Route Surface (`lib/core/router/app_router.dart`)

Authenticated shell navigation (`TrashlyShellScaffold`) renders a **4-tab** `StitchFloatingNavBar` (on viewports `< 600dp`) or `NavigationRail` (`>= 600dp`):

| Index | Label | Route | Screen |
| --- | --- | --- | --- |
| 0 | `Feed` | `/feed` | `CampusFeedScreen` |
| 1 | `Confess` | `/confessions` | `GuessWhoScreen` |
| 2 | `Campus` | `/campus` | `CampusHubScreen` |
| 3 | `Connect` | `/messages` | `MessagesScreen` |

- **Removed / Excluded Routes:** The legacy `Audio` shell tab and all `/purge` / Purge Night endpoints & routes are **not** part of the app and resolve to the 404 screen (`ErrorScreen`).
- **Push / Sub-routes:** `/login`, `/onboarding` (`/onboarding/handle`, `/onboarding/deck`), `/feed/search`, `/create-post`, `/thread/:id`, `/confessions/new`, `/confessions/:id/guesses`, `/connect`, `/chat/:id`, `/chat/:id/reveal`, `/profile`, `/profile/change-deck`, `/profile/account`, `/profile/privacy`, `/profile/about`.

---

## 3. Authentication & Onboarding

| Method | Endpoint | Consumer | Notes |
| --- | --- | --- | --- |
| `POST` | `/auth/google/start` | `AuthNotifier` / `SessionNotifier` | Exchanges Google OAuth token/code for `{ access_token, refresh_token, needs_onboarding, user }`. |
| `GET` | `/auth/me` | `SessionNotifier` | Hydrates authenticated user profile and onboarding status on startup. |
| `POST` | `/auth/refresh` | `ApiClient` | Automatically refreshes expired access tokens on `401` responses. |
| `POST` | `/auth/logout` | `SessionNotifier` | Revokes backend session/refresh token and clears local storage. |
| `POST` | `/auth/alumni/verify` | Alumni Verification | Verifies alumni credentials / college email status. |
| `GET` | `/users/handles/check` | `OnboardingNotifier` | Checks availability of a `@handle` query parameter. |
| `GET` | `/users/handles/suggestions` | `OnboardingNotifier` | Returns suggested available `@handle` strings. |
| `POST` | `/users/onboarding` | `OnboardingNotifier` | Persists initial handle + match deck preset/tags and flips `needs_onboarding` to `false`. |

---

## 4. User Profile, Privacy & Device Registration

| Method | Endpoint | Consumer | Notes |
| --- | --- | --- | --- |
| `GET` | `/users/me` | `SessionNotifier` / Profile | Fetches current user object. |
| `PATCH` | `/users/me` | Profile Settings | Updates general profile fields. |
| `PATCH` | `/users/me/handle` | `ChangeHandleScreen` / Profile | Updates `@handle` within cooldown policy. |
| `PUT` / `PATCH` | `/users/me/deck` | `ChangeDeckScreen` | Updates selected match deck card, prompts, and interest chips. |
| `PATCH` | `/users/me/about` | `AboutYouScreen` | Updates bio / branch / graduation year / campus details. |
| `PATCH` | `/users/me/privacy` | `PrivacySettingsScreen` | Toggles read receipts, anonymous defaults, or discovery visibility. |
| `PATCH` | `/users/me/notifications` | Profile / Settings | Updates push notification preferences. |
| `PATCH` / `POST` | `/users/me/password` | Account Settings | Account password / security update action. |
| `POST` | `/users/me/devices` | `PushNotificationService` | Registers `{ platform, push_token }` (FCM token) when authenticated. |
| `POST` | `/support/feedback` | Support / Settings | Submits in-app user feedback. |
| `DELETE` | `/users/me` | `AccountSettingsScreen` | Deletes / deactivates account and triggers logout cleanup. |
| `GET` | `/users/me/recent-searches` | `FeedSearchNotifier` | Fetches recent search query history. |
| `DELETE` | `/users/me/recent-searches` | `FeedSearchNotifier` | Clears one (`?query=...`) or all recent search queries. |

---

## 5. Campus Feed, Search & Thread Detail

| Method | Endpoint | Consumer | Notes |
| --- | --- | --- | --- |
| `GET` | `/feed` | `FeedNotifier` | Paginated feed items (`?filter=all\|confessions\|movies\|whisper&cursor=...`). |
| `GET` | `/feed/search` | `FeedSearchNotifier` | Full-text and tag search (`?q=...`). |
| `GET` | `/search/discovery` | `FeedSearchNotifier` | Returns `trending_topics`, `visual_whispers`, and `channels` (`All Campus`, `Guess Who`, `Film Club`, `Whisper Audio`). |
| `POST` | `/posts` | `NewPostScreen` / `FeedNotifier` | Creates text, media, poll, or whisper-audio post. |
| `POST` | `/posts/{postId}/vote` | `FeedNotifier` / `ThreadNotifier` | Upvote / downvote / clear vote (`{ vote: "up"\|"down"\|"none" }`). |
| `POST` | `/posts/{postId}/bookmark` | `FeedNotifier` / `ThreadNotifier` | Toggles bookmark state. |
| `POST` | `/posts/{postId}/poll/vote` | `FeedNotifier` / `ThreadNotifier` | Submits vote `{ option_id }` on post poll. |
| `POST` | `/posts/{postId}/report` | `CampusFeedScreen` / `ThreadNotifier` | Reports post or thread (`{ reason, details? }`). |
| `POST` | `/posts/{postId}/comments` | `ThreadNotifier` | Creates top-level or nested reply (`{ body, parent_comment_id? }`). |
| `GET` | `/threads/{threadId}` | `ThreadNotifier` | Loads OP details + nested comment tree. |
| `POST` | `/threads/{threadId}/mute` | `ThreadNotifier` | Mutes author / thread responses. |
| `POST` | `/threads/{threadId}/hide` | `ThreadNotifier` | Hides thread from user's feed. |
| `POST` | `/threads/{threadId}/bookmark` | `ThreadNotifier` | Toggles thread bookmark. |
| `POST` | `/comments/{commentId}/vote` | `ThreadNotifier` | Upvotes/downvotes a comment. |

---

## 6. Guess Who Confessions

| Method | Endpoint | Consumer | Notes |
| --- | --- | --- | --- |
| `GET` | `/confessions` | `ConfessionNotifier` | Lists active Guess Who confession cards (`conf_204`, `conf_202`, etc.). |
| `POST` | `/confessions` | `NewConfessionScreen` | Publishes new anonymous confession with optional structured clues (`hostel`, `first_letter`, `branch`). |
| `GET` | `/confessions/{id}` | `GuessesScreen` | Fetches full confession card metadata. |
| `GET` | `/confessions/{id}/guesses` | `GuessesScreen` | Lists anonymized community guesses. |
| `POST` | `/confessions/{id}/guesses` | `ConfessionNotifier` | Submits an anonymized guess with anti-doxx validation. |
| `POST` | `/confessions/{id}/report` | `ConfessionNotifier` | Reports confession (`{ reason }`). |

---

## 7. Campus Hub & Alumni

| Method | Endpoint | Consumer | Notes |
| --- | --- | --- | --- |
| `GET` | `/campus/events` | `CampusHubNotifier` | Fetches campus events list. |
| `POST` | `/campus/events/{id}/reminder` | `CampusHubNotifier` | Toggles reminder subscription for an event. |
| `GET` | `/campus/opportunities` | `CampusHubNotifier` | Lists internships, clubs, and campus opportunities. |
| `POST` | `/campus/opportunities/{id}/save` | `CampusHubNotifier` | Saves/unsaves an opportunity. |
| `GET` | `/campus/alumni/questions` | `CampusHubNotifier` | Lists alumni Q&A threads. |
| `POST` | `/campus/alumni/questions` | `CampusHubNotifier` | Submits a question to verified alumni. |
| `POST` | `/campus/alumni/wishlist` | `AlumniWishlistNotifier` | Idempotent enrollment into the alumni waitlist (`{ is_on_wishlist: true }`). Local cache hydrated without a GET endpoint. |

---

## 8. Campus Connect

| Method | Endpoint | Consumer | Notes |
| --- | --- | --- | --- |
| `GET` | `/connect/deck-presets` | `Onboarding` / `ChangeDeckScreen` | Lists selectable persona/deck templates. |
| `GET` | `/connect/deck` | `ConnectNotifier` | Fetches anonymous match candidate deck (`?filter=everyone\|...`). |
| `GET` | `/connect/pulse` | `ConnectNotifier` | Fetches live anonymous match counter (`matches_tonight`). |
| `GET` | `/connect/sparks` | `ConnectNotifier` | Lists mutual sparks / incoming waves. |
| `POST` | `/connect/deck/reset` | `ConnectNotifier` | Resets skipped/hidden candidates for a fresh deck pass. |
| `POST` | `/connect/profiles/{id}/{action}` | `ConnectNotifier` | `action` in `pass \| wave \| like \| hide \| report`. Mutual `like` returns `{ is_mutual_match, conversation? }`. |

---

## 9. Messages, Reactions & Double-Blind Reveal

| Method | Endpoint | Consumer | Notes |
| --- | --- | --- | --- |
| `GET` | `/chats` | `MessagesNotifier` | Lists active anonymous & revealed conversations. |
| `GET` | `/chats/{chatId}` | `MessagesNotifier` | Fetches conversation detail & message history. |
| `POST` | `/chats/{chatId}/messages` | `MessagesNotifier` | Sends text, media, or audio message (`client_nonce` supported for idempotency). |
| `POST` | `/chats/{chatId}/read` | `MessagesNotifier` | Marks conversation messages as read. |
| `POST` | `/chats/{chatId}/reveal` | `MessagesNotifier` | Requests/accepts double-blind identity reveal (`selfRequested` -> `bothRevealed`). |
| `POST` / `PUT` / `DELETE` | `/chats/{chatId}/messages/{messageId}/reactions` | `MessagesNotifier` | Adds/updates/removes emoji reaction on a message. |
| `POST` | `/chats/{chatId}/messages/{messageId}/forward` | `MessagesNotifier` | Forwards a message to another conversation. |
| `POST` | `/chats/{chatId}/mute` | `MessagesNotifier` | Mutes conversation notifications. |
| `POST` | `/chats/{chatId}/report` | `MessagesNotifier` | Reports the peer user in this chat (`{ reason }`). |
| `POST` | `/chats/{chatId}/leave` | `MessagesNotifier` | Leaves/archives conversation. |
| `DELETE` | `/chats/{chatId}` | `MessagesNotifier` | Deletes conversation thread. |

---

## 10. Media Upload & Realtime Events

| Method / Protocol | Endpoint | Consumer | Notes |
| --- | --- | --- | --- |
| `POST` | `/media/presign` | Media upload helpers | Requests `{ upload_url, media_id, public_url }` before uploading compressed image/video bytes. |
| `POST` | `/media/whisper-audio` | `NewPostScreen` / `Messages` | Uploads voice-masked `.m4a` whisper clip and returns `{ audio_media_id, audio_url }`. |
| `WS` | `/ws/realtime` | `RealtimeService` | Receives live `chat.message`, `chat.reaction`, `chat.reveal`, and `match.created` events using JWT auth. |

### Push Notification Deep Links (`PushNotificationService`)
Supported `data.route` / `data.type` targets: `/chat/{chat_id}`, `/thread/{post_id}`, `/confessions/{confession_id}/guesses`, `/confessions`, `/connect`, `/messages`, `/feed`, `/campus`, `/profile`.
