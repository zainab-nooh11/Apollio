<p align="center">
  <img src="Apollio/Assets.xcassets/AppIcon.appiconset/AppIcon.png" alt="Apollio app icon" width="120">
</p>

<h1 align="center">Apollio</h1>
<p align="center"><strong>Learn. Play. Challenge.</strong></p>

Apollio is an iOS app where players create quizzes, host live challenges and compete with other players in real time. It includes quiz categories about Bahrain's history and culture.

**IT8108 Mobile Programming · Section 4, Group 5**

## Main features

- **Live challenges:** host or join with a code, answer the same questions together, and see the standings after each one.
- **Quizzes:** create your own, generate questions with AI, and share them with a code.
- **Tournaments:** combine two or three challenges to find an overall winner.
- **Progress:** earn XP, levels, streaks and badges, and climb the global rankings.
- **Administration:** manage players, quizzes, categories, challenges and reports.
- **Settings:** English or Arabic, light or dark mode, and text size, on iPhone and iPad.

## Technologies

| Technology | Used for |
|---|---|
| Swift and SwiftUI | The app and its screens |
| Firebase Authentication | Player and admin accounts |
| Cloud Firestore | App data and real-time challenges |
| Firebase AI Logic (Google Gemini) | AI question generation |
| Firebase App Check | Protecting the AI service |

## Setup

**You need:** a Mac with Xcode (developed with 27.3), a simulator with iOS 26 or later, and `GoogleService-Info.plist`, which the team shares privately.

1. Clone the repository:
   ```bash
   git clone https://github.com/zainab-nooh11/Apollio.git
   ```
2. Copy `GoogleService-Info.plist` into the inner `Apollio/` folder, next to `Assets.xcassets`.
3. Open `Apollio.xcodeproj` and wait for the Firebase package to download.
4. Choose the **Apollio** scheme and a simulator, then press **Run** (⌘R).

- **Without the plist,** the app runs with sample data instead of Firebase.
- **Accounts:** use **Sign Up** to create a player account.
- **Live challenges:** use three simulators with different accounts, because a host needs at least two ready players.
- **AI questions:** If App Check is enforced, contact the project administrator to register your device's debug token.

## Architecture

Apollio uses **MVVM**. Views show the screens, view models hold the logic, and services connect to Firebase.

```
View → ViewModel → Service → Firebase (or sample data)
```

```
Apollio/
├── App/         App start and main navigation
├── Core/        Shared components, models, services, theme and utilities
└── Features/    One folder for each area, such as Auth, Host, Play and Quiz
```

The data structure is described in the [Firebase schema](Docs/FIREBASE_SCHEMA.md).

## Security and testing

- [Firestore rules](firestore.rules) control who can read and change data.
- Players receive the correct answer only after a question closes.
- Private Firebase configuration is not stored in this repository.
- 245 automated tests check the rules on a local emulator. They need Node.js and Java 21:

```bash
cd FirebaseTests
npm install
npm test
```

## Known limitations

- The host's device calculates the scores, because server functions need a paid Firebase plan.
- Anyone can host a public quiz, so a host can see its answers.
- Notifications are local to the device, not push notifications.
- Average score, rating and hardest question are not available for quizzes yet.

## Library references

- [Firebase iOS SDK 13.3.0](https://github.com/firebase/firebase-ios-sdk): the app's only external package, added with Swift Package Manager (Apache 2.0).
- [firebase-tools](https://github.com/firebase/firebase-tools), [rules-unit-testing](https://www.npmjs.com/package/@firebase/rules-unit-testing) and the [Firebase JavaScript SDK](https://github.com/firebase/firebase-js-sdk): used only for the rules tests.

## Team

| Member | Main area |
|---|---|
| Zainab Nooh (team leader) | Authentication, challenge hosting, profile, rankings and tournament creation |
| Ejlal Hashem | Quiz creation, AI question generation, quiz management, and sharing |
| Layal Mahdi | Challenge discovery, joining, multiplayer and tournament participation |
| Zahra Sadiq | Admin dashboard, user and content management, and settings |
