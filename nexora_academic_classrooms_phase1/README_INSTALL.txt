NEXORA — ACADEMIC CLASSROOMS PHASE 1

Included:
- lib/models/academic_classroom.dart
- lib/services/academic_classroom_service.dart
- lib/screens/classrooms/academic_classrooms_screen.dart
- install_academic_classrooms.ps1
- docs/firestore_classrooms_rules_addition.txt

INSTALL
1. Make a backup of your current Nexora project folder.
2. Extract this ZIP directly into the project root:
   D:\uni\gradution\Student_Academic_Planner_Full_Project
   Allow the three new lib files to be added. Do NOT replace your existing home_screen.dart.
3. Open PowerShell in the project root and run:
   powershell -ExecutionPolicy Bypass -File .\install_academic_classrooms.ps1
4. Open Firebase Console > Firestore Database > Rules. Merge the content of:
   docs\firestore_classrooms_rules_addition.txt
   into the existing rules. Do NOT replace the existing rules file with the addition document.
5. For a teacher test account only, set this field manually in the Firebase Console:
   users/{teacherUid}.teacherStatus = "approved"
   Keep userType = "teacher". Do not add teacherStatus to any client-side profile update code.
6. Run:
   flutter analyze
   flutter run

BEHAVIOR IN THIS PHASE
- Student and Teacher can open Academic Classrooms from the app drawer.
- Approved teachers can create a classroom and receive a 16-character invitation code.
- Students can join by entering the invitation code.
- Classroom membership and the user's membership index are written in one Firestore batch.
- Personal mode does not show Academic Classrooms.
- Existing bottom-navigation indexes are preserved.

SECURITY NOTES
- The invitation code is a 16-character cryptographically random value stored as a document ID in classroomJoinCodes.
- Firestore Rules allow exact get operations but deny listing classroomJoinCodes.
- Teacher approval is administrator-controlled. Selecting Teacher mode alone does not grant classroom creation privileges.
- This is Phase 1: classroom creation, joining, and membership listing. Classroom content, assignments, quizzes, attendance, and group discussions are separate phases.

VALIDATION
The source was prepared against the archived Nexora project structure. This environment does not contain the Flutter/Dart SDK, so flutter analyze and device runtime tests have not been run here. Run the two commands above in the local project and share any error output; no existing task/course/calendar service is modified by this patch.
