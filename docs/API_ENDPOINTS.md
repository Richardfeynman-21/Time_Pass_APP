# Trashly — Complete Backend API & Mock Replacement Specification

This document lists **every backend REST & WebSocket endpoint** required to run the Trashly (`my-frontend`) application in production, along with the **exact hardcoded mocks, fake URLs, simulated timers, and client-side inconsistencies** currently in `lib/` that must be wired to those endpoints.

---

## 1. Current Client State & Hardcoded Inventory

Currently, `pubspec.yaml` contains **no general HTTP client (`dio`/`http`), WebSocket client, local persistence (`flutter_secure_storage`/`shared_preferences`), `image_picker`, or microphone audio plugin**. Only `lib/features/auth/data/google_oauth_service.dart` uses `dart:io` `HttpClient` against `API_BASE_URL` (default `http://localhost:8000`), and `kDemoAuthMode` defaults to `true`.

### Hardcoded Data & Simulated Behaviors to Replace

| Area | File Path | Hardcoded / Simulated Items |
| :--- | :--- | :--- |
| **Core Shell & Router** | `lib/core/widgets/trashly_shell_scaffold.dart` | `hasUnreadConnect = true` hardcoded default dot on Connect tab. |
| | `lib/core/router/app_router.dart` | `initialLocation = AppRoutes.signIn` (no persisted token/session check); no auth route guard. |
| | `lib/core/theme/theme_provider.dart` | In-memory `ThemeMode.light` default (not persisted locally). |
| **Auth & Onboarding** | `lib/features/auth/presentation/providers/auth_provider.dart` | `kDemoAuthMode = true` default; `_reservedHandles = {'admin', 'nitw_official', 'trashly_mod'}`; `_handlePool` (5 handles); `_defaultQuickPicks` (3 handles); `initialHandle = 'night_owl_0870'`; hardcoded `_profileForMode` student/alumni fallbacks. |
| | `lib/features/auth/data/google_oauth_service.dart` | `DemoGoogleOAuthService` (`220ms` delay + hardcoded `@student.nitw.ac.in` / `demo.alumni@gmail.com` profiles). |
| **Campus Feed & Search** | `lib/features/feed/presentation/providers/feed_provider.dart` | `_kInitialPosts` (5 posts, incl. fake URL `https://127.0.0.1:1/mess-dosa.jpg`); `_kInitialRecentSearches` (5 terms); `_kInitialTrendingTopics` (3 topics); `_kInitialVisualWhispers` (2 items with fake `https://127.0.0.1:1/...` URLs); `_kInitialChannels` (4 channels); `_kInitialAllTags` (8 tags); `trendingHeadline`; `addPost()` hardcodes `authorHandle: '@night_owl_0870'` and `expiresInLabel: '4h 00m'`. |
| | `lib/features/feed/presentation/screens/new_post_screen.dart` | `_kAudiences` (`Campus`, `Friends`, `1.8K Hostel`); `_kSamplePhotos` (4 mock photo captions); hardcoded composer author `'@midnight_filter'` vs `'Anonymous Student'`; polls flattened into `body` text (`Ends in 24h`). |
| | `lib/features/feed/presentation/screens/campus_feed_screen.dart` | Hardcoded `'UN'` avatar initials; Report & Copy Link only show toasts (no API call / `Clipboard.setData`). |
| **Audio Recorder** | `lib/features/audio/domain/models/audio_models.dart` & `audio_provider.dart` | `kRecordedWhisperWaveform` (22 static floats); `Timer.periodic(1s)` simulated recording up to `45s` (no real mic capture or voice-mask DSP). |
| **Confessions (Guess Who)** | `lib/features/confessions/presentation/providers/confession_provider.dart` | `_kSeededConfessions` (`conf_204`, `conf_203`, `conf_202`); `submitGuess` hardcodes `alias: '#Alias42'`; `publishConfession` hardcodes `@anonymous`. |
| | `lib/features/confessions/presentation/widgets/confession_card.dart` | Hardcoded `'Masked as #Alias42'` label. |
| **Official Campus Hub** | `lib/features/campus/presentation/providers/campus_provider.dart` | `_initialEvents` (2 events with external `lh3.googleusercontent.com` URLs); `_initialQuestions` (2 questions); `_initialOpportunities` (3 opportunities); `submitAlumniQuestion` hardcodes `@campus_student`. |
| **Campus Connect** | `lib/features/connect/presentation/providers/connect_provider.dart` | `kDefaultConnectProfiles` (3 profiles); client-side `isMutualMatchCandidate` boolean fakes mutual matches. |
| | `lib/features/connect/presentation/screens/campus_connect_screen.dart` | Hardcoded `'142 anonymous matches sparked tonight'`. |
| **Messages & Chat Reveal** | `lib/features/messages/presentation/providers/messages_provider.dart` | `_seedConversations` (4 conversations with pre-loaded client-side PII: `'Ananya S.'`, `'Rohan M.'`, `'Meera K.'`, `'Kabir V.'`); `ensureMatchConversation` hardcodes `'Siddharth K.'` (`CSE '27`) and greeting text. |
| | `lib/features/messages/presentation/screens/messages_screen.dart` | `_kNewSparks` (5 static items); `'12 people active on campus now'`. |
| | `lib/features/messages/presentation/screens/chat_reveal_screen.dart` | `Timer(2200ms)` simulated peer typing after every sent message; ephemeral local `_messageReactions` map; voice/video call, forward, report, camera/mic/gallery/emoji buttons only trigger toasts. |
| **Thread Detail** | `lib/features/thread/presentation/providers/thread_provider.dart` & `thread_models.dart` | `_seedThreads` (`'1'`..`'5'`, thread `'1'` uses external `lh3.googleusercontent.com` URL); `buildFallbackThread(id)`; `currentUserHandle = '@night_owl_0870'`. |
| **Profile & Settings** | `lib/features/profile/presentation/providers/profile_provider.dart` | `UserProfileState` defaults (`handle: 'midnight_filter'`, `lockedEmail: 'verified@student.nitw.ac.in'`, `matchesCount: 18`, `postsCount: 24`, `confessionsCount: 9`); `deckPresets`, `promptOptions`, `vibePool`, `interestPool`. |
| | `lib/features/profile/presentation/screens/account_security_screen.dart` & `profile_settings_screen.dart` | Password change validates locally and clears fields; Logout & Delete Account only navigate to `/sign-in`; Help/Feedback sheet only shows a toast. |

---

## 2. Global API Conventions

- **Base URL**: `/api/v1` (configured via `API_BASE_URL`, e.g. `https://api.trashly.app/api/v1`).
- **Authentication**: `Authorization: Bearer <access_token>` on all protected routes (short-lived JWT access token + rotating refresh token stored in secure storage).
- **Pagination**: Cursor-based (`?cursor=<opaque>&limit=20`) returning `{ "items": [...], "next_cursor": "..." | null }`.
- **Error Envelope**:
  ```json
  {
    "error": {
      "code": "DOXX_BLOCKED | HANDLE_TAKEN | VALIDATION_ERROR | UNAUTHORIZED | NOT_FOUND",
      "message": "Human-readable message shown in UI",
      "field": "optional_field_name"
    }
  }
  ```

---

## 3. Endpoint Reference by Feature

### A. Auth, OAuth & Onboarding (`/auth`, `/users/handles`, `/users/onboarding`)

> **Already partially wired in `FastApiGoogleOAuthService` (`lib/features/auth/data/google_oauth_service.dart`)**:
> 1. `POST /auth/google/start` — Body: `{ "mode": "student" | "alumni" }` → `{ "session_id": "...", "auth_url": "https://..." }`
> 2. `GET /auth/session/{sessionId}` — Polls OAuth completion (`pending` | `completed` | `failed` | `cancelled`). Should also issue `access_token` and `refresh_token` upon completion.

| Method & Path | Purpose | Request / Query | Response |
| :--- | :--- | :--- | :--- |
| `POST /auth/google/start` | Start Google Workspace (`@student.nitw.ac.in`) or Alumni Gmail OAuth flow | `{ "mode": "student" \| "alumni" }` | `{ "session_id": "string", "auth_url": "url" }` |
| `GET /auth/session/{sessionId}` | Poll OAuth browser callback status & retrieve verified Google profile + tokens | Path: `sessionId` | `{ "status": "completed", "access_token": "...", "refresh_token": "...", "user": { "onboarded": false, "handle": null }, "verified_profile": { "gender_label": "Female", "domain_label": "@student.nitw.ac.in · Class of '26", "cohort_badge": "Permanently locked", "mode": "student", "email": "...", "is_nitw_student": true, "granted_scopes": [...] } }` |
| `GET /auth/me` | Restore session on app launch (replaces hardcoded `initialLocation = /sign-in`) | Auth Header | `{ "user": UserProfile, "verified_profile": VerifiedCampusProfile, "unread_connect_count": 1 }` |
| `POST /auth/refresh` | Refresh expired access JWT | `{ "refresh_token": "..." }` | `{ "access_token": "...", "refresh_token": "..." }` |
| `POST /auth/logout` | Revoke refresh/session token (`ProfileSettingsScreen._handleLogout`) | `{ "refresh_token": "..." }` | `204 No Content` |
| `GET /users/handles/check` | Live handle availability & reserved-list check (unify client validation: `^[a-zA-Z0-9_]{3,20}$`) | `?handle=night_owl_0870` | `{ "handle": "night_owl_0870", "availability": "available" \| "tooShort" \| "invalid" \| "taken" }` |
| `GET /users/handles/suggestions` | Generate available handles for `Regenerate` and `quickPickHandles` | `?count=4` | `{ "handles": ["silent_spark", "mess_critic", "library_ghost", "quantum_fox_91"] }` |
| `POST /users/onboarding` | Complete identity setup (`submitIdentity`) and persist chosen handle | `{ "handle": "night_owl_0870" }` | `{ "user": UserProfile }` |
| `POST /auth/alumni/verify` | Submit alumni degree/roll verification doc (referenced by `AuthGatewayCard` alumni banner) | `multipart/form-data` (`document` or `graduation_year`, `roll_number`) | `{ "verification_status": "pending" \| "verified" }` |

---

### B. Media Upload & Whisper Audio (`/media`)

Used by **NewPostScreen** (up to 4 photos, or 45s scrambled whisper audio), **Campus Hub**, and **ChatRevealScreen** (camera, gallery, voice notes).

| Method & Path | Purpose | Request / Query | Response |
| :--- | :--- | :--- | :--- |
| `POST /media/presign` | Request signed S3/R2/GCS upload URL for images | `{ "purpose": "post_image" \| "chat_image", "content_type": "image/jpeg", "size_bytes": 412000 }` | `{ "media_id": "med_123", "upload_url": "https://...", "public_url": "https://cdn.../..." }` |
| `POST /media/whisper-audio` | Upload recorded voice note (`<= 45s`), apply server-side pitch/voice modulation mask, compute waveform peaks | `multipart/form-data`: `file` (m4a/aac/opus), `mask` (`deepShadow` \| `highHelium` \| `neutralShift` \| `robotic`), `duration_seconds` (`1..45`) | `{ "media_id": "aud_99", "audio_url": "https://cdn.../aud_99.m4a", "duration_seconds": 18, "duration_label": "0:18", "waveform_bars": [0.42, 0.68, ...] }` |
| `GET /media/audio/{mediaId}` | Stream/fetch signed audio URL for inline `FeedWhisperAudioCard` playback | Path: `mediaId` | `302` or `{ "stream_url": "https://..." }` |

---

### C. Campus Feed & Search (`/feed`, `/posts`, `/search`)

| Method & Path | Purpose | Request / Query | Response |
| :--- | :--- | :--- | :--- |
| `GET /feed` | Fetch paginated feed stream filtered by tab | `?filter=hot\|fresh\|top\|confessions\|movies\|whisper&cursor=...&limit=20` | `{ "trending_headline": "...", "items": [FeedPost], "next_cursor": "..." }` |
| `POST /posts` | Publish post from `NewPostScreen` (`standard`, `whisperAudio`, optional `autoPurge`, `poll`, `image_urls`, `is_anon`, `audience`) | `{ "title": "...", "body": "...", "kind": "standard" \| "whisperAudio" \| "autoPurge", "audience": "campus" \| "friends" \| "hostel_18k", "is_anon": false, "location_label": "1.8K Hostel", "tags": ["#Campus"], "image_media_ids": ["med_1"], "audio_media_id": "aud_99", "voice_mask": "deepShadow", "poll": { "options": ["Opt 1", "Opt 2"], "duration_hours": 24 }, "expires_in_hours": 4 }` | `201 Created`: `FeedPost` |
| `POST /posts/{postId}/vote` | Upvote, downvote, or clear vote (`FeedNotifier.toggleVote` & `ThreadDirectoryNotifier.toggleThreadVote`) | `{ "direction": "up" \| "down" \| "none" }` | `{ "post_id": "...", "score": 143, "user_vote": "up" }` |
| `POST /posts/{postId}/bookmark` | Bookmark/archive a post or thread | Path: `postId` | `{ "is_bookmarked": true }` |
| `DELETE /posts/{postId}/bookmark` | Remove bookmark | Path: `postId` | `{ "is_bookmarked": false }` |
| `POST /posts/{postId}/poll/vote` | Vote on a structured feed poll option | `{ "option_id": "opt_1" }` | `{ "poll": PollSummary }` |
| `POST /posts/{postId}/report` | Report post/whisper for moderation (`CampusFeedScreen` & `ThreadDetailScreen`) | `{ "reason": "harassment" \| "doxxing" \| "spam" \| "other", "details": "..." }` | `{ "reported": true }` |
| `GET /feed/search` | Full-text search across posts, handles, and tags (`FeedSearchNotifier.setQuery`) | `?q=Interstellar&cursor=...&limit=20` | `{ "items": [FeedPost], "next_cursor": "..." }` |
| `GET /search/discovery` | Populate `FeedSearchScreen` discovery view (`trendingTopics`, `visualWhispers`, `channels`, `allTags`) | — | `{ "trending_headline": "...", "trending_topics": [TrendingTopic], "visual_whispers": [VisualWhisperItem], "channels": [CampusChannel], "all_tags": ["#SpringSpree26", ...] }` |
| `GET /users/me/recent-searches` | Load saved search history chips | — | `{ "terms": ["Interstellar", "ECE Lab"] }` |
| `POST /users/me/recent-searches` | Persist search term when submitted (`selectRecentOrTrending`) | `{ "term": "Interstellar" }` | `{ "terms": [...] }` |
| `DELETE /users/me/recent-searches` | Clear all or single recent search (`?term=...` optional) | `?term=ECE%20Lab` | `204 No Content` |

---

### D. Thread Detail & Comments (`/threads`, `/comments`)

| Method & Path | Purpose | Request / Query | Response |
| :--- | :--- | :--- | :--- |
| `GET /threads/{threadId}` | Load full thread detail + sorted nested comment tree | `?sort=best\|top_rated\|newest` | `ThreadDetail` (`author_handle`, `author_meta`, `author_badge`, `zone_label`, `title`, `body`, `image_url`, `tags`, `score`, `user_vote`, `total_responses`, `is_bookmarked`, `is_muted`, `is_hidden`, `is_reported`, `comments`: nested `ThreadComment[]`) |
| `POST /posts/{threadId}/comments` | Submit top-level or nested reply (`ThreadDirectoryNotifier.submitReply`) | `{ "body": "...", "parent_comment_id": "t1_c1" \| null }` | `201 Created`: `{ "comment": ThreadComment, "total_responses": 39 }` |
| `POST /comments/{commentId}/vote` | Toggle upvote on a comment (`toggleCommentUpvote`) | `{ "direction": "up" \| "none" }` | `{ "comment_id": "...", "score": 25, "is_upvoted": true }` |
| `POST /posts/{threadId}/mute` | Mute author/thread notifications | Path: `threadId` | `{ "is_muted": true }` |
| `DELETE /posts/{threadId}/mute` | Unmute author/thread notifications | Path: `threadId` | `{ "is_muted": false }` |
| `POST /posts/{threadId}/hide` | Hide thread from user's feed | Path: `threadId` | `{ "is_hidden": true }` |
| `DELETE /posts/{threadId}/hide` | Unhide thread | Path: `threadId` | `{ "is_hidden": false }` |

---

### E. Confessions / Guess Who (`/confessions`)

> **Important Security Rule**: The server must run anti-doxx validation (phone numbers, roll numbers, full legal names) on both `body`, `clues`, and `guess_text` before persisting.

| Method & Path | Purpose | Request / Query | Response |
| :--- | :--- | :--- | :--- |
| `GET /confessions` | List Guess Who confessions ordered by featured/newest | `?cursor=...&limit=20` | `{ "items": [ConfessionItem], "next_cursor": "..." }` |
| `GET /confessions/{confessionId}` | Fetch single confession card + guesses for `GuessesScreen` (`/confessions/:id/guesses`) | Path: `confessionId` | `ConfessionItem` (including `custom_clues` or `hostel_clue`, `first_letter_clue`, `branch_clue`, `guesses[]`) |
| `POST /confessions` | Publish new anonymous confession (`NewConfessionScreen` / `publishConfession`) and optionally mirror as a `guessWho` card in `/feed` | `{ "body": "...", "hostel_clue": "1.8K", "first_letter_clue": "A", "branch_clue": "CSE", "custom_clues": ["..."] \| null, "post_without_clues": false }` | `201 Created`: `{ "confession": ConfessionItem, "feed_post": FeedPost }` |
| `GET /confessions/{confessionId}/guesses` | Fetch paginated guesses for `GuessesScreen` | `?cursor=...&limit=30` | `{ "confession_id": "...", "guess_count": 19, "items": [ConfessionGuess], "next_cursor": "..." }` |
| `POST /confessions/{confessionId}/guesses` | Drop an anonymous guess; server assigns rotating `#AliasXX` and enforces anti-doxx | `{ "guess_text": "@aarav_k?" }` | `201 Created`: `{ "guess": ConfessionGuess, "guess_count": 20 }` |

---

### F. Official Campus Hub (`/campus`)

| Method & Path | Purpose | Request / Query | Response |
| :--- | :--- | :--- | :--- |
| `GET /campus/events` | Fetch verified campus events | `?cursor=...&limit=20` | `{ "items": [CampusEvent], "reminded_event_ids": ["evt_1"] }` |
| `POST /campus/events/{eventId}/reminder` | Subscribe to event push reminder & increment attendee count | Path: `eventId` | `{ "is_reminded": true, "attendee_count": 313 }` |
| `DELETE /campus/events/{eventId}/reminder` | Remove event reminder | Path: `eventId` | `{ "is_reminded": false, "attendee_count": 312 }` |
| `GET /campus/opportunities` | Fetch verified fellowships/internships/grants | `?cursor=...&limit=20` | `{ "items": [CampusOpportunity], "saved_opportunity_ids": ["opp_1"] }` |
| `POST /campus/opportunities/{opportunityId}/save` | Bookmark opportunity (`OpportunitiesTab`) | Path: `opportunityId` | `{ "is_saved": true }` |
| `DELETE /campus/opportunities/{opportunityId}/save` | Unbookmark opportunity | Path: `opportunityId` | `{ "is_saved": false }` |
| `GET /campus/alumni/questions` | Fetch alumni Q&A entries (`CampusState.questions`) | `?cursor=...&limit=20` | `{ "items": [AlumniQuestion] }` |
| `POST /campus/alumni/questions` | Submit topic/question suggestion (`showAskAlumniComposerSheet`) | `{ "topic": "Placements", "target_mentor": "2022 CSE · SDE", "question": "..." }` | `201 Created`: `AlumniQuestion` |
| `GET /campus/alumni/wishlist` | Check whether user joined Ask Alumni launch waitlist | — | `{ "is_on_wishlist": false }` |
| `POST /campus/alumni/wishlist` | Join Ask Alumni waitlist (`AlumniWishlistNotifier.joinWishlist`) | — | `{ "is_on_wishlist": true }` |

---

### G. Campus Connect (`/connect`)

> **Important Security Rule**: Never expose `isMutualMatchCandidate` to the client. Mutual-match detection must happen strictly on the server inside `POST /connect/profiles/{profileId}/like`.

| Method & Path | Purpose | Request / Query | Response |
| :--- | :--- | :--- | :--- |
| `GET /connect/deck` | Fetch candidate match deck filtered by audience tag (excluding passed/hidden/reported/already matched) | `?filter=verifiedStudents\|nightOwls\|movieAndMusic\|stemAndOutdoors&limit=20` | `{ "profiles": [ConnectProfile], "waved_ids": [...] }` |
| `GET /connect/pulse` | Live active/matched counters (`142 anonymous matches sparked tonight`, `12 people active`) | — | `{ "matches_tonight": 142, "active_users_now": 12 }` |
| `GET /connect/sparks` | Fetch top horizontal "New Sparks" avatars in `MessagesScreen` | — | `{ "sparks": [{ "profile_id": "...", "handle": "@koffee", "initials": "KT", "emoji": "☕", "ring_colors": ["#10B981", "#3B82F6"], "conversation_id": "1" \| null }] }` |
| `POST /connect/profiles/{profileId}/pass` | Record Pass swipe/button | Path: `profileId` | `{ "ok": true }` |
| `POST /connect/profiles/{profileId}/wave` | Send Wave notification (`waveActiveProfile`) | Path: `profileId` | `{ "waved": true }` |
| `POST /connect/profiles/{profileId}/like` | Record Like swipe/button; creates chat thread on mutual match | Path: `profileId` | `{ "is_mutual_match": true, "conversation": ChatConversation \| null }` |
| `POST /connect/profiles/{profileId}/hide` | Permanently hide profile from deck | Path: `profileId` | `{ "hidden": true }` |
| `POST /connect/profiles/{profileId}/report` | Report profile for moderation | `{ "reason": "..." }` | `{ "reported": true }` |
| `POST /connect/deck/reset` | Re-queue previously passed profiles (`resetDeck`) | — | `{ "profiles": [ConnectProfile] }` |

---

### H. Messages, Mutual Reveal & Real-Time (`/chats`, `/ws/realtime`, `/calls`)

> **Important Security Rule**: Do **NOT** include `private_real_name` or `private_real_branch` in `GET /chats` or `GET /chats/{chatId}` while `reveal_status != "mutuallyRevealed"`. Only return PII after **both** participants have consented via `POST /chats/{chatId}/reveal`.

| Method & Path | Purpose | Request / Query | Response |
| :--- | :--- | :--- | :--- |
| `GET /chats` | List active 1-on-1 conversations (`all`, `mutualReveals`, `expiring`) | `?filter=all\|mutualReveals\|expiring&cursor=...` | `{ "items": [ChatConversation], "next_cursor": "..." }` |
| `GET /chats/{chatId}` | Fetch conversation metadata & reveal state | Path: `chatId` | `ChatConversation` (with `revealed_identity: { real_name, branch } \| null`) |
| `GET /chats/{chatId}/messages` | Paginated message history | `?cursor=...&limit=50` | `{ "items": [ChatMessage], "next_cursor": "..." }` |
| `POST /chats/{chatId}/messages` | Send text, reply, or uploaded media/voice message | `{ "text": "...", "reply_to_message_id": "m_1" \| null, "media_id": "med_1" \| null, "audio_media_id": "aud_1" \| null }` | `201 Created`: `ChatMessage` |
| `POST /chats/{chatId}/read` | Mark conversation read (`markConversationRead`) and trigger read receipt | `{ "last_read_message_id": "m_3" }` | `{ "unread_count": 0 }` |
| `PUT /chats/{chatId}/messages/{messageId}/reaction` | Set/toggle emoji reaction (`❤️`, `😂`, `😮`, `😢`, `👍`, `🔥`) | `{ "emoji": "❤️" }` | `{ "message_id": "...", "reactions": { "❤️": 1 } }` |
| `DELETE /chats/{chatId}/messages/{messageId}/reaction` | Remove user's reaction | Path: `chatId`, `messageId` | `204 No Content` |
| `POST /chats/{chatId}/messages/{messageId}/forward` | Forward message to another active `chatId` | `{ "target_chat_id": "2" }` | `201 Created`: `ChatMessage` |
| `POST /chats/{chatId}/reveal` | Request or accept Mutual Reveal (`requestMutualReveal`) | `{ "accept": true }` | `{ "reveal_status": "selfRequested" \| "mutuallyRevealed", "revealed_identity": { "real_name": "...", "branch": "..." } \| null, "system_message": ChatMessage \| null }` |
| `PATCH /chats/{chatId}/mute` | Mute/unmute chat notifications | `{ "is_muted": true }` | `{ "is_muted": true }` |
| `DELETE /chats/{chatId}` | Leave & archive/delete conversation (`leaveConversation`) | Path: `chatId` | `204 No Content` |
| `POST /chats/{chatId}/report` | Report peer or specific message (`_reportUserOrMessage`) | `{ "message_id": "m_1" \| null, "reason": "..." }` | `{ "reported": true }` |
| `GET /calls/ice-servers` | STUN/TURN credentials for voice/video call actions in `ChatRevealScreen` | — | `{ "ice_servers": [...] }` |

#### Real-Time WebSocket (`WS /ws/realtime?token=<access_token>`)
- **Client → Server events**: `typing.start` (`{chat_id}`), `typing.stop` (`{chat_id}`), `call.offer` / `call.answer` / `call.ice` (if voice/video enabled).
- **Server → Client events**:
  - `chat.message.created` (`{chat_id, message}`)
  - `chat.typing` (`{chat_id, is_typing}`)
  - `chat.read` (`{chat_id, read_at}`)
  - `chat.reaction.updated` (`{chat_id, message_id, reactions}`)
  - `chat.reveal.updated` (`{chat_id, reveal_status, revealed_identity?, system_message?}`)
  - `connect.match.created` (`{conversation}`)
  - `feed.post.metrics` (`{post_id, score, comment_count}`)

---

### I. Profile, Match Deck Settings, Security & Support (`/users/me`, `/support`)

| Method & Path | Purpose | Request / Query | Response |
| :--- | :--- | :--- | :--- |
| `GET /users/me` | Load full `UserProfileState` (replaces hardcoded `midnight_filter` & counts) | Auth Header | `UserProfileState` (`handle`, `locked_email`, `campus_tag`, `bio`, `avatar_emoji`, `matches_count`, `posts_count`, `confessions_count`, `deck`, `about_me`, `privacy`, `notifications`) |
| `PATCH /users/me` | Update bio (`<= 120` chars) and/or `avatar_emoji` | `{ "bio": "...", "avatar_emoji": "☕" }` | `UserProfileState` |
| `PATCH /users/me/handle` | Change handle (`ProfileSettingsScreen` & `AccountSecurityScreen`); unify `3..20` char rule | `{ "handle": "midnight_filter" }` | `{ "handle": "midnight_filter" }` |
| `GET /connect/deck-presets` | Load `deckPresets`, `promptOptions`, `vibePool`, `interestPool` | — | `{ "presets": [...], "prompt_options": [...], "vibe_pool": [...], "interest_pool": [...] }` |
| `PUT /users/me/deck` | Save deck preset, lead prompt/answer (`<= 110` chars), `1..4` vibe chips, `show_deck_in_connect` | `{ "active_deck_id": "coffee-cinema", "lead_prompt_label": "...", "lead_prompt_answer": "...", "vibe_chips": ["Night Owl"], "show_deck_in_connect": true }` | `UserProfileState` |
| `PATCH /users/me/about` | Update `1..6` interests, `relationship_preference`, and optionally `gender` *(note: reconcile with `LockedIdentityCard` policy)* | `{ "gender": "Male", "interests": ["Cinema", "Coffee"], "relationship_preference": "datingAndFriends" }` | `UserProfileState` |
| `PATCH /users/me/privacy` | Update `visibility_mode`, `mutual_reveal_enabled`, `hide_branch_and_year`, `anonymous_confession_mode` | `{ "visibility_mode": "campusOnly", "mutual_reveal_enabled": true, "hide_branch_and_year": false, "anonymous_confession_mode": true }` | `UserProfileState` |
| `PATCH /users/me/notifications` | Update `notif_matches`, `notif_messages`, `notif_confessions` | `{ "notif_matches": true, "notif_messages": true, "notif_confessions": true }` | `UserProfileState` |
| `POST /users/me/devices` | Register FCM/APNs push token for reminders, matches, and messages | `{ "platform": "android" \| "ios", "push_token": "..." }` | `204 No Content` |
| `POST /users/me/password` | Set/change password (`AccountSecurityScreen`, `>= 8` chars) | `{ "current_password": "...", "new_password": "..." }` | `204 No Content` |
| `POST /support/feedback` | Submit bug/support message (`showHelpFeedbackSheet`) | `{ "message": "..." }` | `{ "ticket_id": "sup_101" }` |
| `DELETE /users/me` | Permanently delete account, profile, deck, confessions, and chats (`_handleDeleteAccount`) | `{ "confirm": true }` | `204 No Content` |

---

## 4. Recommended Client Fixes Before Wiring Production APIs

1. **Unify Handle & Identity Consistency**: `authProvider` (`night_owl_0870`, max 20 chars), `new_post_screen` (`@midnight_filter`), `feed_provider` (`@night_owl_0870`), `thread_models` (`@night_owl_0870`), and `profile_provider` (`midnight_filter`, max 32 chars in UI) should all read from a single authenticated `sessionProvider` / `profileProvider` and enforce `^[a-zA-Z0-9_]{3,20}$`.
2. **Add Real Plugins in `pubspec.yaml`**: Add `http` or `dio` (with JWT auth interceptor), `web_socket_channel`, `flutter_secure_storage`, `image_picker`, and `record` / `just_audio` when replacing the simulated audio timer and `_kSamplePhotos`.
3. **Structured Polls**: Update `FeedPost` to store `poll: { id, question?, options: [{ id, text, votes }], expiresAt, userVotedOptionId }` instead of flattening poll options into `FeedPost.body`.
4. **Remove Pre-Loaded Chat PII**: Remove `privateRealName` and `privateRealBranch` from unrevealed `ChatConversation` responses so identity data is only fetched/sent upon `mutuallyRevealed`.
