NEXORA — PERMANENT TEACHER APPROVAL BACKEND (STARTER)

Contents:
- functions/index.js: callable functions; only users with Firebase custom claim admin=true can list pending teachers and approve/reject/suspend teachers.
- functions/package.json: Cloud Functions dependencies.
- scripts/set-admin.js: one-time local bootstrap script to grant the admin claim to a trusted UID.
- docs/firestore_profile_rules.txt: replacement for the existing /users/{userId} Firestore rules block.

IMPORTANT CURRENT SOURCE FINDINGS
1) The active project root contains Firebase configuration and Cloud Functions; this folder is a historical setup bundle.
2) New teacher role selection writes teacherStatus=pending. The app routes administrators with the admin custom claim to the approval screen and keeps non-approved teacher accounts on a status screen.
3) The active HomeScreen does not provide role switching. Keep userType server-protected in Firestore Rules.

SAFE DEPLOYMENT ORDER — DO NOT SKIP
A. Back up your current Firestore Rules.
B. The active project already has `functions/` beside `firebase.json`; do not copy the historical setup folder over it.
C. Install and deploy both callables from the project root:
   cd functions
   npm install
   npm run deploy
D. Bootstrap the first administrator from a trusted local machine. Obtain a service-account JSON through Firebase Console > Project settings > Service accounts. Store it OUTSIDE the project, never send it here, and never add it to Git. Run the bootstrap script from `functions/` so it can use the installed `firebase-admin` package:
   PowerShell example:
   $env:GOOGLE_APPLICATION_CREDENTIALS="C:\secure\nexora-admin-service-account.json"
   cd <firebase-project-root>\functions
   npm install
   node scripts/set-admin.js YOUR_ADMIN_AUTH_UID
   Remove the environment variable afterward:
   Remove-Item Env:GOOGLE_APPLICATION_CREDENTIALS
E. Compare `docs/firestore_profile_rules.txt` with the active `/users/{userId}` rules. Merge only the needed protections while preserving every other match block, then publish. The repository does not include the complete active Firestore rules file.

Cloud Functions deployment generally requires the Firebase project to be on the Blaze plan. Check the Firebase console billing page before deployment.

FUNCTION CONTRACT
Callable function names: listPendingTeachers and setTeacherStatus
Input: { uid: "teacher Firebase Auth UID", status: "approved" | "rejected" | "suspended", note?: "..." }
Only admin custom claim can invoke it. The function writes teacherStatus and audit metadata using Admin SDK, bypassing client rules.

CURRENT APP FLOW
The app includes a pending teacher status screen and an admin-only approval screen. Both listing and status changes use protected callable functions. Deploy both functions before using the UI. Teacher status is written only by the Admin SDK function, never by a client.
