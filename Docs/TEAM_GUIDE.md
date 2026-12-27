# Apollio Team Guide (Sprint 2: Firebase)

How we connect our features to the shared Firebase backend without breaking each other's work.

Read this together with **`Docs/FIREBASE_SCHEMA.md`**, the single source of truth for data.

## 1. One-time setup (each teammate)

1. Pull the latest `main`.
2. Get **`GoogleService-Info.plist`** from Zainab privately: never commit it, and don't post it in public chats.
3. Put it in the `Apollio/` folder, next to `Assets.xcassets`. It's already in `.gitignore`.
4. Open the project. Xcode resolves the Firebase package by itself (File → Packages → Resolve Package Versions if not).
5. Run the app. The Xcode console must **not** show `GoogleService-Info.plist is missing`.
6. Create your own test player with Sign Up. Ask Zainab for an admin test account if you need one.

Without the plist, the app still runs on in-memory mock data. That's useful for UI work.

## 2. Rules everyone follows

- **One Firebase setup for the whole app.** Never call `FirebaseApp.configure()`, and never add another Firebase project or plist.
- **Free plan only.** Don't enable billing or paid products: Storage, Cloud Functions, Identity Platform, extensions. Ask Zainab first if a feature seems to need one.
- **No secrets in code or Git:** API keys, passwords, service-account files.
- **Shared code lives in `Core/`:** models, services, `SessionManager`, `AppServices`.
  - Don't create your own copy of a shared model or service.
  - If a shared file needs a change, tell Zainab; don't edit it yourself.
- **Data follows `FIREBASE_SCHEMA.md` exactly:** collection names, field names, enum values.
  - A new field or collection needs Zainab's approval first.
  - Zainab updates the schema and `firestore.rules`.
- **Security rules** are changed only by Zainab, in `firestore.rules`, and published from the console.
- **MVVM:** views display state; view models hold logic and call services; services talk to Firebase. Views never import Firebase.
- Keep your mock service for previews. The real one comes from `AppServices` / `SessionManager`.
- Handle loading, empty and error states. Show `error.localizedDescription`: shared errors already have friendly messages.

## 3. Using the shared code

```swift
// Current user
@Environment(SessionManager.self) private var session
let uid = session.currentUser?.id

// Shared services → pass into your view model
@Environment(AppServices.self) private var services
MyViewModel(quizService: services.quizzes, categoryService: services.categories)

// Previews
#Preview {
    MyView()
        .environment(SessionManager.preview)
        .environment(AppServices.preview)
}
```

| Service | What it does |
|---|---|
| `QuizService` | Create, update and delete quizzes. List your own or public ones. Share codes. Keeps correct answers private (see below) |
| `CategoryService` | List categories. Admins add, edit and delete them, and count quizzes per category |
| `ReportService` | Send a report (raises the item's `reportCount`) |
| `ChallengeService` | The host's challenges: list them, save drafts, open the lobby (reserves the join code), delete (with players, answers and code; followers get `ServiceError.notFound`), follow the lobby live (challenge and players), start, and run the live game (open, close, score and reveal each question, complete) |
| `ProgressService` | Adds finished challenges to a player's XP, level, streak, wins and history (schema: Progress) |
| `SessionManager` | Current user, edit profile and picture, sign out, change password, delete account |
| `ChallengeAlertService` | Challenge-start alert for players in the waiting room (no Firebase). See below |

**Correct answers are private.** They're stored apart from the quiz (`quizzes/{id}/private/answers`). Always read and save quizzes through `QuizService`, never Firestore directly, or the answers will be missing. When you can't see an answer (e.g. `publicQuizzes()`), `question.isAnswerHidden` is true.

**Standings (Features 4 and 12).** Use the shared `StandingsList` (`Core/Components/StandingsList.swift`) for every leaderboard of a challenge; don't build another one. After each question: `StandingsList(standings: challenge.rankedStandings, currentPlayerID: uid)`. Final results: `StandingsList(results: challenge.leaderboard, questionCount: challenge.questionCount, currentPlayerID: uid)`. `currentPlayerID` highlights the player's own row; the host leaves it out. The host saves the scores; screens only display them.

**XP and streaks (Features 10 and 12).** When a challenge is completed, show the XP from `challenge.leaderboard` (`xpEarned`); don't calculate it. To update the player's profile at once, call `services.progress.claimResults(for: user)` and pass the result to `session.showProgress(from:)`; then show `user.currentStreak()`. It's safe to call twice. Home and Profile also do it when they open.

**Challenge-start alerts (Features 3 and 12).** `LocalChallengeAlertService.shared` (`Core/Services/ChallengeAlertService.swift`). The waiting room calls `beginWaiting(for: challenge.name)` when it opens, `requestPermission()` after "I'm ready", `challengeStarted()` when the challenge goes live and `endWaiting()` when it closes (`WaitingRoomViewModel` already does). App open: a sound (Settings → Sound effects) and a haptic. App in the background: a local "Challenge started" notification while iOS still runs the app (about 30 seconds), plus a "Still in …?" reminder after 20 seconds. It isn't guaranteed later: true push needs a server (Cloud Functions, paid Blaze plan), so it's future work. Keep the waiting room's Firestore listener running until `endWaiting()`.

Feature-specific Firestore code (admin user management, challenge lobby, …) goes in a service inside your feature folder: a protocol plus a Firestore implementation. Use `FirestoreCoding` and `ServiceError` from `Core/Services`.

## 4. Git workflow

1. Branch from the latest `main`: `feature/<area>-<task>`, e.g. `feature/admin-firestore`, `feature/quiz-firestore`, `feature/play-firestore`.
2. Make small, focused commits with clear messages. Never commit `GoogleService-Info.plist`.
3. Before opening a PR:
   - merge the latest `main` into your branch
   - build
   - test your screens in light and dark mode, on iPhone and iPad
4. Open a PR into `main` and ask Zainab to review. Zainab merges.
5. Don't edit another teammate's files. If you need something from their feature, ask them.

## 5. Order of work and dependencies

| Who | Can start now | Waits for |
|---|---|---|
| **Zahra** (Admin, Settings) | Admin services on Firestore: users, quizzes, categories, reports, stats. Player settings. Challenge management can use the shared `Challenge` model once `feature/challenge-creation` is merged. Suspend and remove with `statusReason` (the rules then block every write from that account), warnings with `kind` and `title`, `config/badWords`, and resolving reports together (schema §3) | The admin-support rules being published |
| **Ejlal** (Quizzes) | Quiz creation, management and sharing with `QuizService` and `CategoryService`. Banned-word check from `config/badWords`, filing `source: "ai"` reports about your own quiz (schema §3, `reports`) | AI generation can start any time (Firebase AI Logic, free) |
| **Layal** (Play) | Categories from `CategoryService`. Clean-ups listed in her prompt. Review the joint PR that moves Play to the shared `Challenge` (schema §3) | Firestore play: can start now that the lobby is built (schema §3, "Challenge lobby (Feature 3)") |
| **Zainab** | Feature 4 (live challenge), Feature 10 (profile) | Features 2–3 merged |

## 6. Team decisions

Details are in section 4 of `FIREBASE_SCHEMA.md`.

**Decided:**
1. **One shared `Challenge` model** for host and players.
2. **No quiz approval.** Creators publish directly; admins moderate afterwards. No "In Review" or "Rejected".
3. **The host's device calculates scores.** Players can't write scores, and the rules limit cheating.
4. **Answers kept private.** Players get one question at a time and its answer only after it closes.
5. **Up to 50 players** per challenge, host not counted.
6. **Standings after every question**, then the final results. The host's device controls the game; players follow the challenge document (schema: "Live game flow").

**Still open:** guest play (later).

Don't build anything that depends on an open decision until it's decided.

## 7. Testing the security rules (emulator)

The rules are tested on your Mac with the Firestore emulator, under the fake project `demo-apollio`. It never touches the real project.

**One-time setup:**
1. Install Node.js LTS from nodejs.org (the macOS installer).
2. Install Java 21: the "Temurin 21" macOS `.pkg` from adoptium.net.
3. In Terminal, check both: `node --version` and `java -version`.

**Run the tests:**
```bash
cd path/to/Apollio/FirebaseTests
npm install                 # first time only
npm test
```
The first run downloads the emulator. The result ends with `pass N` and `fail 0`. Run this after any change to `firestore.rules`, and add a test for new rules.

## 8. Feature implementation guidelines

Zainab will share feature-specific implementation instructions and common development guidelines privately with each teammate. Follow these alongside the team guide and Firebase schema.
