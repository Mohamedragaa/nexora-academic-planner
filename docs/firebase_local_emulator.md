# Local Firebase testing

The app can use the Firebase Auth, Firestore, Functions, and Storage emulators
without sending test accounts, courses, PDFs, or Premium entitlements to the
production Firebase project. App Check is not activated in this mode.

## Start the local Firebase services

From the project root, open a PowerShell terminal and run:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\start-firebase-emulators.ps1
```

The Firebase Emulator UI is available at `http://localhost:4000`.

## Run the app against them

Keep the emulator terminal running. Open a second terminal at the project root
and run:

```powershell
D:\route\flutter\bin\flutter.bat run -d emulator-5554 --dart-define=USE_FIREBASE_EMULATORS=true
```

The Android emulator reaches the host machine through `10.0.2.2`. For another
device, pass its reachable host explicitly with
`--dart-define=FIREBASE_EMULATOR_HOST=<host-ip>`.

Create a fresh test account in the app. Email verification is skipped only in
the local emulator mode. Choose Student for general planner and Premium UI
checks. The seven-day Premium trial and test PDF purchases are enabled only in
the local Functions emulator process.

To test a teacher upload, create a separate teacher test account. In the local
Emulator UI, set `users/<teacher-uid>` to `{"userType":"teacher",
"teacherStatus":"approved"}`. This approval applies only to the disposable
emulator database.

Stop the Firebase emulator terminal with Ctrl+C when finished. Without the
explicit `USE_FIREBASE_EMULATORS` define, the app keeps its existing Firebase,
App Check, and Appwrite production configuration.
