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
| Challenges (host) | `services.challenges` (`ChallengeService`): list your hosted challenges, save drafts, open the lobby, delete, follow the lobby live, start, run the live game. Live-game rules for every device: `Challenge.livePhase`, `rankedStandings` (`Core/Models/LiveGame.swift`) and `ScoreCalculator` |
| Tournaments (host) | `services.tournaments` (`TournamentHostService`): list, create, rename, show or hide, delete. Players use `TournamentService` (Features/Play). Both share `Tournament` |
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
| statusReason | string? | Why the account was suspended or removed, shown at login. Rule: admins only, at most 200 characters. Delete it when reactivating |
| isGuest | bool | Reserved for guest play (not built) |
| xp, level, streak | int | Start at 0, 1, 0. Change only when a finished challenge is claimed (see Progress). `level` = `xp / 100 + 1`. The app always works the level out from `xp` (`PlayerProgress.level(forXP:)`); the saved `level` is only checked by the rules |
| longestStreak, lastPlayedDay, challengesPlayed | int? | Missing until the first claim. `lastPlayedDay` is the Bahrain day number (days since 1970, UTC+3) |
| lastPlayId | string? | The last claimed challenge. Used by the rules to check the claim |
| photo | bytes? | Profile picture, a 320×320 JPEG. Rule: owner only, at most 60,000 bytes |
| stats | map `{challengesWon, challengesCreated, quizzesCreated}` | Ints. `challengesWon` goes up with a claimed first place (score above 0). Show created counts with count queries (`quizzes` by `ownerId`, `challenges` by `hostId`), not these fields |
| reportCount | int | Raised by 1 for each report. Admins can reset it |
| createdAt | timestamp | Server |

"Reported" isn't a status: a user is *reported* when `reportCount > 0` or an open report targets them.

**Blocked accounts:** every write in the rules needs an active account (`status` missing or `active`). A suspended or removed user can still read their own profile (status and reason) but can't change anything, including deleting the profile to sign up again. Admins must be active too. Sign-up is the only write without a profile. Each write costs one extra read (the rules read the user's profile), which is fine on the Spark plan.

**Access:** only the owner and admins can read a profile. Show other players by the name copied into the challenge (`players/`), not by reading `users/`.

### `users/{uid}/plays/{challengeId}` (`PlayRecord`)

The player's history, one document per finished challenge: `name`, `categoryName`, `score`, `correctCount`, `questionCount`, `rank`, `playerCount`, `xpEarned`, `playedAt` (the challenge's `endedAt`). Private to the owner and admins. Rule: every value must match the challenge's `results`; it can't be edited, and is deleted only with the account.

#### Progress (Feature 10)

- **XP per challenge** (`ScoreCalculator.xp`, at most 80): 10 for taking part (at least one answer), 5 per correct answer up to 50, and 20 / 10 / 5 for the top three who scored, never for last place.
- **Level:** 100 XP each.
- **Streak:** finishing a challenge on consecutive days, in Bahrain time. Missing a whole day resets it. Show `user.currentStreak()`, not `streak`.
- **Claiming** (`ProgressService.claimResults`): the player's app finds finished challenges by `playerIds`, then writes the `plays/` document and the new totals in one transaction. The rules check both against the results, so XP can't be invented or added twice. Home and Profile do this when they open, so nothing is lost if the app was closed.
- **Badges** (`Achievement`): First Steps (1 challenge), On a Roll (3-day streak), First Laurel (1 win), Rising Scholar (level 5), Week Warrior (7-day streak), Laurel Champion (5 wins). Worked out from these totals; nothing extra is stored. Three Bahrain badges: Bahrain Explorer (1 finished), Heritage Keeper (5 finished) and Pride of Bahrain (1 win), counted from the player's finished challenges whose `categoryId` is `bahrain-history`, `bahrain-culture` or a category with `isBahrain` set. Renaming a category doesn't affect them.
- Challenges completed before 20 Dec 2026 have no `playerIds`, so they don't count.

### `rankings/{uid}` (`PlayerRanking`)

The global Rankings (top 50 by XP, opened from Profile). Fields: `name`, `xp`, a public copy of the player's `fullName` and `xp`, because profiles are private. The level is worked out from the XP.

- **Written by the player's app** (`ProgressService.publishRanking`) at launch, after a rename, after earning XP and when Rankings opens. Rule: both values must equal the saved profile. Players with 0 XP and admins aren't listed.
- **Read** by every registered user. Ties share a rank (1, 2, 2, 4). A player outside the top 50 sees their position from a count query. No index needed.
- **Deleted with the account**, in the same batch. Rule: a profile can't be deleted while its entry remains.
- **Suspended and removed players** are taken off automatically, and reactivated ones are put back with their saved XP: while an admin is signed in, `RootView` runs `ProgressService.syncRankingsWithAccountStatus`, which listens only to blocked accounts. User Management needs no extra code. Rule: an admin can write only an exact copy of an active player's profile. For changes made in the console with no admin signed in, a blocked player is taken off when an admin next signs in, and a reactivated one returns when they open the app.

### `users/{uid}/warnings/{id}` (`UserWarning`)

Fields: `kind` (optional: `"warning"` from User Management or `"moderation"` from Content Moderation; missing means `warning`), `title` (optional, at most 100 characters), `message` (required), `adminId`, `isRead` (false when sent), `createdAt`. No other fields. Created by admins (warnings, and "Notify the creator" in moderation). The user can only mark it read.

### `usernames/{username}`

Field: `uid`. Reserves the username. Delete the old one and create the new one in the same transaction when a username changes.

### `categories/{id}` (`QuizCategory`)

| Field | Type | Notes |
|---|---|---|
| name | string | |
| description | string | |
| isVisible | bool | When false, creators can't pick it for new quizzes |
| isBahrain | bool | Bahrain-focused category |

Everyone signed in reads; only admins write. Usage statistics use `CategoryService.quizCount(inCategory:)`, a count query, so no counters are stored. That query works for admins only (Feature 8).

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
| ownerName | string | For display. Updated when the creator renames themselves (`CopiedNameSync`) |
| title | string | Required |
| description | string | Optional text, empty if none |
| categoryId | string | `categories/{id}` |
| difficulty | `"easy"` \| `"medium"` \| `"hard"` | |
| secondsPerQuestion | int or null | 10, 20 or 30. `null` means no time limit |
| visibility | `"public"` \| `"private"` | Private quizzes are opened by share code or ID |
| status | `"draft"` \| `"published"` \| `"removed"` | Owner: draft or published, with no approval step. Admin: removed |
| shuffleQuestions, shuffleAnswers | bool | |
| language | string | `"en"`, `"ar"`, … |
| questions | array of `Question` | Up to 100 |
| shareCode | string? | Set by `QuizService.shareCode(for:)`. Rule: must be reserved for this quiz |
| playCount | int | +1 when a challenge using it completes |
| reportCount | int | +1 per report |
| createdAt, updatedAt | timestamp | Server |

**`Question`** (an item in `questions`): `id` (string UUID), `type` (`"multipleChoice"` \| `"trueFalse"`), `text`, `options` (2–4 strings; true or false uses `["True", "False"]`), and in Swift `correctIndex` (int). **`correctIndex` is not stored in the quiz document**: see `private/answers` below.

### `quizzes/{id}/private/answers`

Field: `answers`, a map of question `id` → correct index, e.g. `{ "q1": 0, "q2": 3 }`.

- Kept apart from the quiz so players can't read correct answers.
- Rule: readable by the owner, admins, and users allowed to host the quiz (published, and public or their own). Written only by the owner or an admin, together with the quiz.
- `QuizService` handles this automatically. Teammates keep using `Question.correctIndex`:
  - `quiz(id:)` and `quizzes(ownedBy:)` fill in the answers when the user may see them.
  - `publicQuizzes()` and quizzes you can't see answers for have `correctIndex == Question.hiddenAnswer` (`-1`); check `question.isAnswerHidden`.
  - `create` and `update` save the answers to `private/answers`. Hidden answers are never overwritten.
- **Known limit:** anyone may host a public quiz, and the host sees the answers (Design Document). So a player could read a public quiz's answers by hosting it themselves. Private quizzes are fully protected, and challenge players never receive an answer before the question closes.

**Migration:** quizzes saved before this change still have `correctIndex` inside `questions`. They keep working (the app reads it), but those answers are readable. To fix one: open it as the owner in the app and save it once, which moves the answers. If the only quizzes are test data, deleting them in the console is simplest. Check in the console: Firestore → `quizzes` → open a quiz → `questions` → if any item has `correctIndex`, it needs this.

"Reported" isn't a status here either: it is `reportCount > 0`. Admin "Remove" sets `status = "removed"`. The owner's Delete removes the document.

Statuses shown in Manage Your Quizzes: Draft, Published, and Removed (by an admin). There are no "In Review" or "Rejected" states (team decision): quizzes need no approval, and admins moderate after publishing.

Planned for Feature 15, to be confirmed before adding:
- `sortOrder` (int?) for reordering
- Average score and hardest question: computed from challenge results once Feature 4 stores them
- Rating: no rating feature exists yet; to be discussed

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

`ReportService.submit` saves the report and raises the target's `reportCount` in one batch. Only admins read and resolve reports. To resolve every open report about one item, query `targetId` and `status == "open"` and update them in one batch (at most 500).

**AI reports** (`source: "ai"`) come from the creator's own app checking their own content: `reporterId` is their UID, and the rules allow them only for a `quiz` or `question` in a quiz they own (the quiz can be saved in the same batch).

### `problemReports/{id}` (Settings → Report a problem)

| Field | Type | Notes |
|---|---|---|
| fromEmail | string | Shown to the admins. Not checked against the account, so use `userId` to know who sent it |
| message | string | Required, at most 5,000 characters |
| userId | string | The sender's UID. Rule: must be the signed-in user |
| attachmentCount | int | 0–3 |
| createdAt | timestamp | Server time |

**`problemReports/{id}/attachments/{n}`**: one picture each, field `data` (bytes, at most 700,000). Rule: `n` is `0`, `1` or `2`, so a report has at most three.

Saved in one batch with the report. Any active player or admin can send one; nobody can edit it. Only admins read and delete. Deleting a report doesn't delete its `attachments/`, so delete those too. There's no admin screen yet: read them in the Firebase console.

### `config/badWords`

Field: `words` (array of strings, at most 500). Banned words for AI-assisted moderation (Features 7, 9, 13–14). Rule: everyone signed in reads it, only admins write it. Read it once and keep it in memory rather than on every check. The check runs in the app, so it's a filter, not a security control.

### `challenges/{id}` (Features 2–4, 8, 11–12)

One shared Swift model, `Challenge` (`Core/Models/Challenge.swift`), used by the host (Zainab), players (Layal) and admins (Zahra). The same file has `ChallengePlayer`, `ChallengeAnswer`, `LiveQuestion` (`currentQuestion`) and `PlayerResult` (one entry of `results`). See "Moving Play to the shared `Challenge`" below.

| Field | Type | Notes |
|---|---|---|
| name | string | Set by the host. Rule: 1–50 characters |
| hostId, hostName | string | Rule: `hostId` can't change. `hostName` is updated when the host renames themselves. The host isn't a player |
| quizId, quizTitle | string | Rule: a published quiz that's public or the host's own, checked at creation, when it changes and when the lobby opens. Changes only while `draft` |
| categoryId, categoryName | string | Copied from the quiz, for Discover filters and display |
| questionCount | int | For display, without loading the questions |
| secondsPerQuestion | int or null | From the quiz. `null` = no limit: the host moves to the next question |
| difficulty | `"easy"` \| `"medium"` \| `"hard"`, or null | Copied from the quiz, like `questionCount`. Missing on challenges created before 27 Dec 2026: show nothing. Rule: only these values, or null or missing |
| visibility | `"public"` \| `"private"` | Rule: private challenges never appear in other players' lists |
| maxPlayers | int | **2–50**, host not counted. Rule enforced. (The Design Document says 2–30; raised to 50 by team decision) |
| playerCount | int | Changes by ±1 only together with a `players/` document being added or removed. Rule: the host can only lower it by 1 (removing a player while `waiting`) |
| status | `"draft"` \| `"waiting"` \| `"live"` \| `"completed"` \| `"removed"` | Rule: the host moves only forward, draft → waiting → live → completed (a new challenge may start as `draft` or `waiting`). Starting (waiting → live) needs at least 2 Ready players (see `readyAtStart`). Admins can only set `removed` |
| joinCode | string? | 6 digits, reserved in `joinCodes/`. Set when the lobby opens. Rule: must be reserved for this challenge (same transaction) |
| currentQuestionIndex | int | Host-controlled. `-1` before the first question |
| currentQuestion | map? `{text, options, type}` | The question being played, **without the answer**. Rule: no other keys |
| questionStartedAt | timestamp | Server time. Countdown deadline = this + `secondsPerQuestion` |
| answersOpen | bool | The host opens a question, then closes it when time is up or everyone answered |
| revealedAnswerIndex | int or null | The correct answer, set by the host only after closing the question. Rule: must be null while `answersOpen` |
| readyAtStart | array? of UIDs | Written by the host when starting: the players who were ready. Rule: the first two must be different, joined and `isReady`. Can't change after the start |
| standings | map? `{uid: {name, score, correctCount, answeredCount, totalSeconds, rank, lastPoints, lastOutcome, hasLeft}}` | Running totals, written by the host when it reveals each question (the leaderboard after every question). `lastOutcome`: `"correct"` \| `"wrong"` \| `"noAnswer"`. Rule: changes only while `live` |
| lastScoredQuestionIndex | int | The last question included in `standings`, `-1` before any. Makes scoring safe to retry. Rule: never goes down; changes only while `live` |
| results | map? `{uid: {name, score, correctCount, totalSeconds, rank, xpEarned}}` | Final leaderboard, written once by the host when the challenge completes. Rule: changes only while `live`, so it's fixed once completed |
| playerIds | array? of UIDs | Everyone in `results`, written with it, so players can find their finished challenges. Rule: changes only while `live` |
| reportCount | int | |
| createdAt, startedAt, endedAt | timestamp | Server |

Rule: a challenge never holds the full question list (`questions`). The host keeps it on their device.

**`challenges/{id}/players/{uid}`** (`ChallengePlayer`)

| Field | Type | Who writes |
|---|---|---|
| name | string | Player, when joining |
| isReady | bool | Player, while waiting |
| hasLeft | bool | Player, when leaving a live challenge |
| joinedAt | timestamp | Server |

Scores aren't stored here: they're in the challenge's `results` (one write instead of 50).

- **Join (transaction):** create your `players/{uid}` and raise `playerCount` by 1. Rules reject it if the room is full, not `waiting`, or you're the host.
- **Leave a waiting room:** delete your document and lower `playerCount` by 1 in one batch. The host removes a player the same way.

**`challenges/{id}/answers/{questionIndex}_{uid}`** (`ChallengeAnswer`)

Fields: `playerId`, `questionIndex`, `selectedIndex` (int, or null/missing when time ran out), `answeredAt` (server time).

Rules:
- Only for the current question, while `answersOpen` is true, and before the deadline (plus 2 seconds for network delay).
- Only from a player who joined and hasn't left (`hasLeft == false`).
- One per player per question. They can't be changed, and are only deleted together with the whole challenge.
- Only the host and the answering player can read them.

**`joinCodes/{code}`:** `challengeId`, `hostId`. Created only by the challenge's host.

**Discover queries** must filter `visibility == "public"` and `status in ["waiting", "live"]`, or the rules reject them. If Firestore asks for an index, the error message has a link to create it (free).

#### Live game flow (Features 4 and 12)

**Who controls what.** The host's device runs the game and is the only writer of the challenge document while it's live. Players only write their own `answers/` document and `hasLeft`. Every device follows the challenge document, so all screens show the same question and phase; a player's screen never moves the game on by itself.

**Phases** (`Challenge.livePhase` in `Core/Models/LiveGame.swift`, derived from the stored fields so every device agrees):

| Phase | Stored state | Players see |
|---|---|---|
| `notStarted` | `status == "live"`, `currentQuestionIndex == -1` | "Get ready" |
| `answering` | `answersOpen == true` | The question (`currentQuestion`, no answer) and the countdown |
| `closed` | `answersOpen == false`, question not scored yet | "Time's up" / their own answer, waiting for the result |
| `revealed` | `revealedAnswerIndex` set and `lastScoredQuestionIndex == currentQuestionIndex` | Correct or wrong (compare `revealedAnswerIndex` with their answer), the correct answer, then the standings |
| `finished` | `status == "completed"` (or `"removed"`) | Final results from `results` |

**Each question** (every host step is a transaction that checks the stored state first, so a retry or a second tap never opens, scores or completes anything twice):
1. **Open (host):** `currentQuestionIndex`, `currentQuestion` (no answer), `questionStartedAt` (server time), `answersOpen = true`, `revealedAnswerIndex = null`. Only the first question, or the one after the last scored question.
2. **Countdown:** each device counts down locally from when the question arrived: `secondsPerQuestion` minus the time since it arrived. **No writes or reads per tick.**
3. **Answer (player):** one `answers/{index}_{uid}` document (`selectedIndex`, or null when time ran out; `answeredAt` = server time). The host listens to `answers` where `questionIndex == current` for "18 of 24 players answered".
4. **Close (host):** `answersOpen = false` when the countdown ends (plus 2 seconds for answers still on their way), when every player still in the game has answered, or, only for "no time limit" quizzes, when the host taps Close Question (with confirmation). Timed questions have no manual close.
5. **Score and reveal (host):** reads the closed question's answers from the server, scores them with `ScoreCalculator`, and writes `revealedAnswerIndex`, `standings` and `lastScoredQuestionIndex` together. Only if that question wasn't scored yet.
6. **Next (host):** the host taps Next Question; players stay on the standings until then. The app never opens the next question by itself. After the last question the host taps Finish Challenge.

**End:** Finish Challenge, or End Challenge at any time (with confirmation). An open question is closed and scored first, so answers already sent count. Then `status = "completed"`, `results` (final leaderboard with XP), `endedAt` (server time), and the quiz's `playCount + 1`. Players listening see the final results.

**Leaving, disconnecting and rejoining:**
- A player who taps Leave sets `hasLeft = true`. They keep their row and points in the standings and results, marked as left, can't answer again, and aren't waited for.
- A player who loses connection isn't marked as left. Their listener reconnects on its own; they miss only the questions that closed meanwhile (0 points for those). To rejoin after closing the app, the Play tab opens the live challenge again for a player who has a `players/{uid}` document with `hasLeft == false`.
- If the host's app closes or the host leaves the screen, the game pauses: no new question opens, and answers stop being accepted at the deadline (rules). When the host reopens the challenge (My Challenges → Live), the game continues from the stored state: a question past its deadline is closed and scored, a closed question is scored, a revealed one waits for Next. Players see "Waiting for the host" meanwhile. There's no automatic end without the host (no Cloud Functions on Spark).
- If an admin removes a live challenge (`status = "removed"`), every device stops the game.

**Cost per 50-player challenge with 10 questions** (approximate):
- Waiting room: about 5,000 reads (joins and ready changes reach every listener).
- Each question: about 150 reads for players (open, close and reveal reach 50 listeners), 50 writes for answers, about 100 reads and 3 transactions for the host.
- End: about 50 reads.
- **Total:** about 7,500–8,000 reads and 700 writes. Spark allows 50,000 reads and 20,000 writes a day, so about 6 full 50-player games a day, or many more small ones. For class testing that's plenty.

#### Scoring (decision 3: the host's device)

`ScoreCalculator` (`Core/Utilities/ScoreCalculator.swift`) is the one place for these rules:
- **Points:** a correct answer earns 1,000 points when answered at once, falling evenly to 500 at the time limit. Without a time limit, 1,000. Wrong or no answer: 0.
- **Time taken** comes from `answeredAt` minus `questionStartedAt` (both server times), not from the player's device. A missed timed question counts its full time.
- **Ranking:** by score, then correct answers, then less total time. Players equal on all three share a rank, and the next rank is skipped (1, 2, 2, 4). Rows with the same rank are listed by name.
- **XP:** see "Progress (Feature 10)". Stored in `results.{uid}.xpEarned`, then claimed by each player.
- **Anti-cheat on the free plan:**
  - Players can't write the challenge, standings, scores or results.
  - Players never receive the question list, or an answer before the question closes.
  - Answers can't be sent late, twice, changed, or after leaving.
  - Times come from the server.
  - The host can't join their own challenge.
  - Standings and results change only while live; the final leaderboard is fixed once completed.
- **What remains:** a modified host app could score unfairly. That's accepted for this project.
- `challengesCreated` and `quizzesCreated` (Profile) use count queries, so they can't be faked or drift.

**Data kept for later features** (progress, rankings, tournaments, quiz statistics): every answer stays in `answers/` (which option, when), `results` has each player's final score, correct answers, time, rank and XP, and the quiz's `playCount` goes up. Average score and the hardest question (Feature 15) can be worked out from these without new fields.

#### Challenge setup (Feature 2)

- **Draft:** `ChallengeService.saveDraft` creates the challenge (or updates a draft's settings) with `status = "draft"` and no join code. Only the host can read or list it.
- **Open the lobby:** `openLobby` reserves `joinCodes/{code}` and writes the challenge (`status = "waiting"`, `joinCode`) **in one transaction**, for a new challenge or a draft. It retries with a new code if one is taken.
- **Delete:** the host can delete a `draft`, `waiting` or `live` challenge, with or without players (with confirmation). `ChallengeService.delete` removes the challenge, its `players/`, its `answers/` and its `joinCodes/` reservation **in one transaction**, so nothing is left behind. For a live question, answers are closed first. Completed challenges (results are kept) and ones an admin removed can't be deleted. Reports about a deleted challenge stay for admins.
- **Players of a deleted challenge:** the challenge document stops existing, so `updates(of:)` ends with `ServiceError.notFound`. Every player screen (waiting room and live game) must then stop its listeners, show "The host deleted this challenge" and return to Play. No results are saved. To end a live game and keep the results, the host uses End Challenge.
- **My Challenges:** one query, `hostId == myUid` (no index needed), sorted by `createdAt` in the app.

#### Challenge lobby (Feature 3)

- **Live updates:** while the lobby is open, the host listens to the challenge document (`ChallengeService.updates(of:)`) and to `players/` (`players(in:)`). Both listeners stop when the screen closes.
- **Start:** `start(_:readyPlayerIDs:)` sets `status = "live"`, `startedAt` (server time) and `readyAtStart`. Rule: only the host, only from `waiting`, and only with **at least 2 Ready players**, however many have joined (`Challenge.minimumReadyPlayersToStart`; the host doesn't play). Rules can't count a collection, so they check the first two IDs in `readyAtStart`: different players whose `players/` documents exist with `isReady == true`. If 2+ are ready but others aren't, the host can start after confirming; if everyone is ready, it starts at once.
- **What players do (Layal, Features 11–12):** join with a transaction (`players/{uid}` with `isReady = false`, `hasLeft = false`, `joinedAt` server time, and `playerCount + 1`); toggle `isReady` while waiting; leave by deleting `players/{uid}` with `playerCount - 1`; watch the challenge's `status` and move to the game when it becomes `live`.

#### Moving Play to the shared `Challenge`

Layal's `Challenge` (`Features/Play/PlayModels.swift`) had the same name, and two types can't share it. Done on `feature/challenge-creation` (with Zainab's approval) so the branch builds:

1. `Core/Models/Challenge.swift` keeps Layal's property names as read-only helpers: `title`, `code`, `category`, `players`, `isPublic` and `displayCode`. It also has an initializer matching her preview samples.
2. Her `Challenge` struct was deleted from `PlayModels.swift`, and `LiveQuestionViewModel` uses `secondsPerQuestion ?? 20` (now `Int?`; `nil` = no limit) until her Firestore play (Stage 5) replaces that flow. No other Play file changed.
3. Layal reviews these two files in the joint PR. Her `Participant` will come from `ChallengePlayer`. During the game, her question comes from the challenge's `currentQuestion`, and the answer from `revealedAnswerIndex`.

### `tournaments/{id}` (host: Zainab, players: Layal)

2 or 3 challenges played one after another. Each one is a normal challenge with its own lobby, live game and results; the tournament only links them.

| Field | Type | Notes |
|---|---|---|
| name | string | Rule: 1–50 characters. Editable by the host |
| hostId, hostName | string | Rule: `hostId` can't change. `hostName` is updated when the host renames themselves |
| categoryName | string | For Discover filters: the challenges' category, or `"Mixed"` when they differ. Set at creation |
| visibility | `"public"` \| `"private"` | Shown as **Public** (listed in Discover) or **Hidden** (only the host and admins can read it). The host can switch at any time |
| challengeIds | array of 2–3 challenge IDs | **In play order.** Rule: different challenges, each the host's own, `public` and `waiting` at creation, and each with a **different `quizId`**, so no question is repeated. The same quiz can be used in another tournament. Can't change afterwards |
| createdAt | timestamp | Server |

**Access:** lists must filter `visibility == "public"` or `hostId == myUid`, or the rules reject them. No index is needed: sort in the app.

**Challenge order:** challenge 1 is `challengeIds[0]`. The next one to play is the first that isn't `completed` (`Tournament.nextChallenge`). The order guides the app's screens; the rules don't stop a host from starting a later challenge first, and that doesn't change the totals. Players join each challenge separately.

**Overall leaderboard:** never stored. The app adds up each player's `score`, `correctCount` and `totalSeconds` from the `results` of the completed challenges (`Tournament.standings`).

- A challenge counts only once it's `completed`; a live one adds nothing until it ends.
- Order: highest total score, then most correct answers, then least time. Players equal on all three share a rank (1, 2, 2, 4), as in a single challenge.
- A player who missed a challenge gets 0 points for it and stays on the leaderboard.
- **Winner:** first place once every challenge is completed, with a score above 0. A tie gives several winners.
- XP comes from each challenge as usual. There's no tournament bonus.

**Delete:** the host or an admin deletes only the tournament document. The challenges and their results stay. The host can't delete a challenge that's in a tournament: My Challenges checks first and explains why (the rules can't check this). They delete the tournament first.

**Removed by an admin:** admins can still remove a linked challenge (`status = "removed"`) or delete it. Nothing is written to the tournament; every screen works it out from the challenges that are left:

- **2 or more left:** the removed or missing challenge is skipped. The numbering, progress, leaderboard and winner use the others.
- **Fewer than 2 left:** `Tournament.isUnavailable`. It must not be listed in Discover, and it has no next challenge and no winner. The host sees it as Unavailable and can delete it. The challenges left are normal challenges: they can be played, deleted, or added to another tournament.

---

## 4. Team decisions

### Decided

| # | Decision | Result |
|---|---|---|
| 1 | Swift challenge model | **One shared `Challenge`** in `Core/Models`, used by host and players. Layal moves to it in a coordinated PR (see "Moving Play to the shared `Challenge`") |
| 2 | Quiz review states | **No approval step.** Creators publish directly; admins moderate and remove. No "In Review" or "Rejected" |
| 3 | Scores, XP, streaks and stats | **The host's device scores.** The rules limit cheating (see Scoring) |
| 5 | Protecting correct answers | **Answers kept apart** in `quizzes/{id}/private/answers`. During a challenge, players get one question at a time without its answer, then the answer once it closes |
| — | Maximum players | **2–50** (improves on the Design Document's 30) |
| — | Leaderboards | **Standings after every question** (assessor's suggestion, decided 14 Dec 2026), plus the final results. Correct/incorrect feedback and the correct answer after each question |

### Pending

| # | Decision | Notes | Needed before |
|---|---|---|---|
| 4 | **Guest play** | Anonymous sign-in is free. The rules already stop guests writing (`isRegistered`). Decided when we reach that feature | After the core features |

## 5. Free-plan limits (Spark)

- 50,000 document reads, 20,000 writes and 20,000 deletes per day, and 1 GiB stored.
- Prefer one-time reads (`getDocuments`) for lists.
- Use real-time listeners only for live screens (lobby, live challenge), and stop them when the screen closes.
- Never write to Firestore on a timer tick. Countdowns run on each device.
- Don't load whole collections to count them: use count queries.
- No push notifications: sending them needs Cloud Functions (Blaze) and an Apple push key. Challenge-start alerts are local notifications (`ChallengeAlertService`); no extra Firestore fields, reads or writes.
