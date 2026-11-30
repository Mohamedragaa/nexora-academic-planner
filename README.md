# Nexora / StudyFlow Academic Planner

Flutter application for student, teacher, and personal planning. The Android app label is Nexora; some in-app and project identifiers still use StudyFlow or Student Academic Planner.

## Implemented areas

- Firebase email/password authentication, email verification, password reset, and one-time experience selection.
- Firestore-backed tasks and courses scoped to the signed-in user and selected role.
- Student, teacher, and personal dashboards, calendars, task lists, and course screens.
- Student timetable scanning can save reviewed weekly course sessions (day, time, and room) to course records and display them in the student calendar. Students can edit or remove individual sessions and schedule repeating weekly reminders.
- Student classroom gradebook shows assignment grades, teacher feedback, submission status, and the average of graded submissions per classroom.
- Local task, teacher-lesson, and student-course-session reminders, notification preferences, and focus timer.
- Course PDF attachments use Appwrite for file storage and Firestore for metadata.
- AI study assistant features on Android and iOS, including chat, file/image workflows, quizzes, and text-to-speech. Firebase AI is unavailable on Windows and web in this project.
- Teacher approval backend and administrator approval screen are included. Admin-only callable functions list pending applications and approve/reject them.
- Academic Classrooms support approved teacher creation, student joining by invitation code, announcements, secure shared links, assignments, student text/link/file submissions, resubmissions, grading, feedback, roster controls, and local assignment reminders.
- Classroom submission files and course PDF attachments are stored in Appwrite. Firestore stores their metadata and enforces classroom membership and submission rules. Firebase Authentication remains the app's identity provider; the Appwrite session is used to authorize file operations.

## Deferred paid PDF marketplace

- The paid PDF marketplace is a prototype and is outside the current Classroom work. It uses Firebase Storage and test-only purchase functions; there is no production payment provider.
- Firebase Storage requires the Firebase project to use the Blaze plan. Do not treat the paid marketplace as production-ready until billing is configured, access rules are reviewed, and a real payment flow is implemented.

## Important setup and deployment notes

- Flutter dependencies are declared in `pubspec.yaml`; Firebase platform configuration is already present. Do not run `flutter create` over the existing platform folders as a routine setup step.
- Run `flutter pub get`, then `flutter run` on a configured device. Use `flutter devices` to find its device ID.
- To let a teammate try the Windows desktop build, download [Nexora-Windows-x64-test-build.zip from the v1.0.0 GitHub release](https://github.com/Mohamedragaa/nexora-academic-planner/releases/download/v1.0.0/Nexora-Windows-x64-test-build.zip), extract the full ZIP into one folder, and run `student_academic_planner.exe`. Keep the DLLs and `data` folder beside the executable. This unsigned test build does not include Gemini/AI support.
- iOS development uses Flutter's Swift Package Manager integration, so the generated plugin package is created by `flutter pub get`; this project intentionally has no `ios/Podfile`. Use Flutter 3.47 or later, Xcode on macOS, and an iOS simulator or connected iPhone. From the project root run `flutter pub get`, `flutter devices`, then `flutter run -d <device-id>`.
- The iOS bundle ID is currently `com.example.studentAcademicPlanner` and matches `lib/firebase_options.dart`. Before distributing a build through TestFlight, register a unique bundle ID with Apple, update the Firebase iOS app configuration to match, configure signing in Xcode, then build with `flutter build ipa --release`. Keep Apple signing certificates and private keys out of the repository.
- The AI assistant reports itself unavailable on web and is not supported on native Windows. Android and iOS AI features depend on the Firebase project and App Check configuration; a native macOS target is not configured in this repository.
- `functions/index.js` contains teacher administration functions and test-only paid PDF/premium functions. From the project root, deploy the configured functions with `cd functions; npm install; npm run deploy`. Cloud Functions deployment requires the Firebase CLI, project permissions, and a supported billing plan.
- Bootstrap a trusted administrator once from the `functions/` directory with a service-account JSON kept outside this project: set `GOOGLE_APPLICATION_CREDENTIALS` to its path and run `node scripts/set-admin.js FIREBASE_AUTH_UID`. Never commit or share the service-account key. Sign out and back in after assigning the claim; the app routes administrators to Teacher approvals.
- For a debug build with App Check enforcement enabled, register the emulator's debug token in Firebase Console > App Check. Keep that token private and remove it when the debugging session is over.
- `firebase.json` points to the complete project rules in `firestore.rules` and `storage.rules`. The separate `firestore_classrooms_rules_addition.txt` and `_nexora_setup/.../firestore_profile_rules.txt` files are older reference fragments; do not deploy or merge them over the current root rules. The current Firestore rules accept Appwrite attachment IDs (`fileId`) and legacy storage paths (`filePath`).
- `storage.rules` currently protects the paid PDF prototype only. Classroom attachments use Appwrite permissions, so changes to the Firebase Storage rules do not grant access to those Appwrite files.
- The Appwrite session bootstrap function is configured by ID in `lib/services/appwrite_service.dart`, but its server-side source is not included in this repository. Confirm that the corresponding Appwrite Function is deployed and configured before testing file uploads.
- Appwrite endpoint/project identifiers and Firebase client configuration are client configuration, not server credentials. Keep service-account keys and signing keys outside source control.
- Android release builds need a `key.properties` file in the `android/` directory and a private keystore. The Gradle configuration uses those values when present and never falls back to the debug signing key. Keep both files private. The application ID remains `com.example.student_academic_planner`; coordinate any change with Firebase's registered Android app before changing it.

## Project documents

The `docs/` folder contains proposal, requirements, design drafts, test-case templates, work plan, and report outline. Confirm names, team details, final security rules, test results, and diagrams against the actual delivered build before submitting the report.
