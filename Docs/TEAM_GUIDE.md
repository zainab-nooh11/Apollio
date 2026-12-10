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
| `QuizService` | Create, update and delete quizzes. List your own or public ones. Share codes |
| `CategoryService` | List categories. Admins add, edit and delete them, and count quizzes per category |
| `ReportService` | Send a report (raises the item's `reportCount`) |
| `SessionManager` | Current user, sign out, change password, delete account |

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
| **Zahra** (Admin, Settings) | Admin services on Firestore: users, quizzes, categories, reports, stats. Player settings | Challenge management waits for the challenges model (decision 1) |
| **Ejlal** (Quizzes) | Quiz creation, management and sharing with `QuizService` and `CategoryService` | AI generation can start any time (Firebase AI Logic, free) |
| **Layal** (Play) | Categories from `CategoryService`. Clean-ups listed in her prompt | Real challenges: after Zainab's Feature 2/3 creates them and decisions 1 and 3 are made |
| **Zainab** | Feature 2 (host setup), Feature 10 (profile) | Feature 4 needs decision 3 |

## 6. Decisions still open

See section 4 of `FIREBASE_SCHEMA.md`:
1. Challenge model
2. Quiz review states
3. Scores and XP
4. Guests
5. Answer visibility

Don't build anything that depends on these until the team decides.

## 7. Feature implementation guidelines

Zainab will share feature-specific implementation instructions and common development guidelines privately with each teammate. Follow these alongside the team guide and Firebase schema.
