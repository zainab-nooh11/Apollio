# Apollio Firebase Schema

The **single source of truth** for Apollio's Firestore data. Every feature reads and writes data exactly as described here.

- **Owner:** Zainab (team leader). Ask Zainab before adding a collection or field, or changing a meaning.
- **Plan:** Firebase **Spark (free)**. Don't enable billing or paid products: Storage, Cloud Functions, Identity Platform, extensions.
- **Security rules:** `firestore.rules` in the repository root. They enforce everything marked "rule" below.

---

## 1. Conventions

| Topic | Convention |
|---|---|
| Collections | Plural, lowercase, e.g. `quizzes`, `challenges` |
| Fields | camelCase, e.g. `ownerId`, `secondsPerQuestion` |
| Enum values | Lowercase strings, e.g. `"published"`, `"multipleChoice"` |
| Dates | Firestore Timestamps, set by the server (`FieldValue.serverTimestamp()`) |
| IDs | The document ID is the model's `id` and is **not** stored as a field. User documents use the Firebase Auth UID |
| References | Store IDs, not names (e.g. `categoryId`). Copy a name only for display in lists (e.g. `ownerName`) |
| Unique values | A reservation document whose ID is the value (`usernames/`, `shareCodes/`, `joinCodes/`) |
| Optional fields | New fields must be optional (`String?`) or have a default, so older documents still decode |
| Swift models | In `Apollio/Core/Models`. Convert with `FirestoreCoding` (`Core/Services`) |

## 2. Shared code (Core)

| Need | Use |
|---|---|
| Who is signed in | `@Environment(SessionManager.self) var session` → `session.currentUser` (`AppUser`) |
| Sign out, change password, delete account | `SessionManager.signOut()`, `changePassword(current:new:)`, `deleteAccount(password:)` |
| Quizzes | `@Environment(AppServices.self) var services` → `services.quizzes` (`QuizService`) |
| Categories | `services.categories` (`CategoryService`) |
| Reporting | `services.reports` (`ReportService`) |
| Errors | `ServiceError` (data) and `AuthError` (sign-in). Both have user-friendly messages |
| Previews | `.environment(SessionManager.preview)` and `.environment(AppServices.preview)` |

Without `GoogleService-Info.plist`, the app uses in-memory mocks with sample data. Demo accounts: `player@apollio.com` / `Player123`, `admin@apollio.com` / `Admin123!`.

---

## 3. Collections

### `users/{uid}` (`AppUser`)

| Field | Type | Notes |
|---|---|---|
| fullName | string | Editable by the owner |
| username | string | Unique, lowercase `[a-z0-9._]`, 3–20 characters. Generated from the email at sign up. Editable by the owner, reserved in `usernames/` |
| email | string | Lowercase |
| role | `"player"` \| `"admin"` | Rule: always `player` at sign up. Admins are set only in the console |
| status | `"active"` \| `"suspended"` \| `"removed"` | Rule: admins only. `removed` is a soft delete (the app can't delete someone else's login on Spark). Login rejects suspended and removed accounts |
| isGuest | bool | Reserved for guest play (not built) |
| xp, level, streak | int | Start at 0, 1, 0. **Pending decision 3** |
| stats | map `{challengesWon, challengesCreated, quizzesCreated}` | Ints. **Pending decision 3** |
| reportCount | int | Raised by 1 for each report. Admins can reset it |
| createdAt | timestamp | Server |

"Reported" isn't a status: a user is *reported* when `reportCount > 0` or an open report targets them.

**Access:** only the owner and admins can read a profile. Show other players by the name copied into the challenge (`players/`), not by reading `users/`.

### `users/{uid}/warnings/{id}` (`UserWarning`)

Fields: `message`, `adminId`, `isRead`, `createdAt`. Created by admins (warnings, and "Notify the creator" in moderation). The user can only mark it read.

### `usernames/{username}`

Field: `uid`. Reserves the username. Delete the old one and create the new one in the same transaction when a username changes.

### `categories/{id}` (`QuizCategory`)

| Field | Type | Notes |
|---|---|---|
| name | string | |
| description | string | |
| isVisible | bool | When false, creators can't pick it for new quizzes |
| isBahrain | bool | Bahrain-focused category |

Everyone signed in reads; only admins write. Usage statistics use `CategoryService.quizCount(inCategory:)`, a count query, so no counters are stored.

**Starter categories:** add these in the console, or through the admin Categories screen once it's built:

| Document ID | name | isBahrain |
|---|---|---|
| general | General Knowledge | false |
| science | Tech & Science | false |
| sports | Sports | false |
| history | History | false |
| bahrain-history | Bahrain History | true |
| bahrain-culture | Bahrain Culture & Landmarks | true |

Each also needs `description` (string, can be empty) and `isVisible` (`true`).

### `quizzes/{id}` (`Quiz`)

| Field | Type | Notes |
|---|---|---|
| ownerId | string | The creator's UID. Rule: can't change |
| ownerName | string | For display |
| title | string | Required |
| description | string | Optional text, empty if none |
| categoryId | string | `categories/{id}` |
| difficulty | `"easy"` \| `"medium"` \| `"hard"` | |
| secondsPerQuestion | int or null | 10, 20 or 30. `null` means no time limit |
| visibility | `"public"` \| `"private"` | Private quizzes are opened by share code or ID |
| status | `"draft"` \| `"published"` \| `"removed"` | Owner: draft or published. Admin: removed. **Pending decision 2** |
| shuffleQuestions, shuffleAnswers | bool | |
| language | string | `"en"`, `"ar"`, … |
| questions | array of `Question` | Up to 100 |
| shareCode | string? | Set by `QuizService.shareCode(for:)` |
| playCount | int | +1 when a challenge using it completes |
| reportCount | int | +1 per report |
| createdAt, updatedAt | timestamp | Server |

**`Question`** (an item in `questions`): `id` (string UUID), `type` (`"multipleChoice"` \| `"trueFalse"`), `text`, `options` (2–4 strings; true or false uses `["True", "False"]`), `correctIndex` (int).

"Reported" isn't a status here either: it is `reportCount > 0`. Admin "Remove" sets `status = "removed"`. The owner's Delete removes the document.

Planned for Feature 15, to be confirmed before adding:
- `sortOrder` (int?) for reordering
- rating and average-score fields

### `shareCodes/{code}`

Fields: `quizId`, `ownerId`. The code is 6 characters, letters and digits with at least one letter, e.g. `K7QM2P`. **Never** all digits, so it can't be confused with a challenge join code.

### `reports/{id}` (`Report`)

| Field | Type | Notes |
|---|---|---|
| targetType | `"quiz"` \| `"question"` \| `"challenge"` \| `"user"` | |
| targetId | string | ID of the item (for a question, the question's `id`) |
| quizId | string? | The quiz that contains the question |
| targetTitle | string | Shown in the admin list |
| reason | string | Required |
| source | `"player"` \| `"ai"` | AI moderation reports use `ai` |
| reporterId | string | The UID who sent it |
| status | `"open"` \| `"resolved"` | |
| resolution | string? | `"kept"`, `"edited"`, `"removed"`, … |
| resolvedBy | string? | Admin UID |
| createdAt, resolvedAt | timestamp | |

`ReportService.submit` saves the report and raises the target's `reportCount` in one batch. Only admins read and resolve reports.

### `challenges/{id}` (Features 2–4, 11–12): PROPOSED

There's no Swift model yet (**pending decision 1**). Proposed fields:

| Field | Type | Notes |
|---|---|---|
| name | string | Set by the host |
| hostId, hostName | string | |
| quizId, quizTitle, categoryId | string | The quiz is copied at creation. Later edits to the quiz don't affect the challenge |
| questions | array of `Question` | Copy of the quiz's questions |
| secondsPerQuestion | int or null | From the quiz |
| visibility | `"public"` \| `"private"` | |
| maxPlayers | int | 2–30 |
| playerCount | int | Players change it by ±1 when joining or leaving a waiting room |
| status | `"draft"` \| `"waiting"` \| `"live"` \| `"completed"` \| `"removed"` | Admins can only set `removed` |
| joinCode | string | 6 digits, reserved in `joinCodes/` |
| currentQuestionIndex | int | Host-controlled |
| questionStartedAt | timestamp | Synchronised countdowns: deadline = this + seconds |
| reportCount | int | |
| createdAt, startedAt, endedAt | timestamp | |

- **`challenges/{id}/players/{uid}`:** `name`, `isReady`, `score`, `correctCount`, `totalSeconds`, `joinedAt`. The player sets `isReady`; the host writes results.
- **`challenges/{id}/answers/{questionIndex}_{uid}`:** `playerId`, `questionIndex`, `selectedIndex` (int or null when time ran out), `secondsTaken`, `answeredAt`. One per player per question, written only while `live`.
- **`joinCodes/{code}`:** `challengeId`, `hostId`.

Discover lists must query `status in ["waiting", "live"]` (and `visibility == "public"`), or the rules reject the query.

---

## 4. Pending decisions

| # | Decision | Options and notes | Needed before |
|---|---|---|---|
| 1 | **Swift challenge model.** Layal's `Challenge` in `Features/Play/PlayModels.swift` is a display model, and the name is taken | (a) A shared `Core/Models/Challenge` replaces hers, and Layal updates her views. (b) A shared model under another name, mapped to her type in `FirestorePlayService`. *Recommended: (a), one model shared by host and players* | Feature 2 |
| 2 | **Quiz review states** | The Design Document says quizzes need no approval (p.40), but Manage Your Quizzes shows "In Review" and "Rejected" (p.79–82). Either drop those badges, or add `inReview`/`rejected` plus `rejectionReason` | Feature 15 |
| 3 | **Scores, XP, streaks and stats** | Spark has no Cloud Functions, so a device must compute them. *Proposed:* the host's device scores answers and writes `players/` results; each player then adds their own XP and stats. That needs an extra rule letting owners raise `xp`/`level`/`streak`/`stats`, which a modified app could abuse (acceptable for this project) | Features 4 and 12 |
| 4 | **Guest play** | Anonymous sign-in is free. The rules already exclude guests from writing (`isRegistered`). Decide what guests may do | After the core features |
| 5 | **Answers visible to players** | Questions in a challenge include `correctIndex`, so a modified app could read them. Hiding them needs a server (paid). Accept for this project? | Feature 4 |

## 5. Free-plan limits (Spark)

- 50,000 document reads, 20,000 writes and 20,000 deletes per day, and 1 GiB stored.
- Prefer one-time reads (`getDocuments`) for lists.
- Use real-time listeners only for live screens (lobby, live challenge), and stop them when the screen closes.
- Don't load whole collections to count them: use count queries.
