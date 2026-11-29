NEXORA AI PHASE 1 — INTEGRATION

Included files:
- lib/screens/ai/ai_assistant_screen.dart : complete AI chat + timetable scan/review/import screen
- lib/main.dart : existing Firebase initialization plus native App Check initialization
- apply_ai_home_patch.ps1 : safe, backed-up HomeScreen integration

Steps
1. Extract the ZIP directly into the Nexora project root. Allow lib/main.dart to be replaced.
2. Open PowerShell with the current directory set to the Nexora project root:
   D:\uni\gradution\Student_Academic_Planner_Full_Project
3. Run:
   powershell -ExecutionPolicy Bypass -File .\apply_ai_home_patch.ps1
   The script creates a timestamped backup of lib/screens/home/home_screen.dart before writing changes.
4. Run:
   flutter pub get
   flutter analyze
5. Run on Android for the first test:
   flutter run

App Check debug token
- In a debug Android build, the token appears in the Run/Debug console.
- Register that token in Firebase Console > App Check > your Android app > Manage debug tokens.
- Keep this token private and never ship a debug-token build in production.

Phase 1 behavior
- Student AI chat uses Firebase AI Logic / Gemini; conversation stays in screen memory only and is not saved to Firestore.
- Timetable scanning accepts JPG, PNG, or WebP images.
- The student reviews/edit/selects the detected entries before anything is saved.
- Unique course names are added to the existing role-specific Courses collection. Existing names and duplicates in the scan are skipped case-insensitively.
- Selected timetable occurrences are saved on each student course as `timetableEntries` (weekday, start/end minutes, location, and optional reminder interval). They recur weekly in the Student Calendar, where selecting a class opens its course details. Students can edit/delete individual sessions, set a repeating weekly notification, or clear a course's whole timetable from Course Details.
- The student dashboard links to a classroom gradebook with assignment grades, teacher feedback, submission state, and a per-class average across graded submissions.
- This implementation targets native Android, iOS, and macOS. Firebase AI Logic's Flutter package does not support native Windows/Linux; web requires a separate App Check site-key setup.
