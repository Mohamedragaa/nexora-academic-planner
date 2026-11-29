NEXORA — PERSONAL TASK UI PATCH

What it adds
- Personal-only Add/Edit Task dialog with a Sage & Cream look.
- Personal-only Task Details screen.
- Uses the existing StudyTask fields: title, category/type, priority, due date/time, reminder, and notes.
- Student and Teacher keep their existing AddTaskDialog and task-tap behavior.
- Does not change Firestore paths, Firebase/Appwrite configuration, or Student/Teacher UI.
- Existing custom reminder timestamps are preserved while editing unless the user chooses a new reminder option.

Install
1. Extract this ZIP into the Nexora project root (the folder containing pubspec.yaml), merging the included lib folder with the existing lib folder. The ZIP is laid out with lib/ and the script at its root; do not extract into a nested folder.
2. Open PowerShell in that same project root.
3. Run:
   powershell -ExecutionPolicy Bypass -File .\install_personal_task_ui_patch.ps1
4. Then run:
   flutter analyze
   flutter run

The script backs up home_screen.dart in .nexora_backups before modifying it. It checks expected code patterns and stops instead of writing if it detects an unexpected HomeScreen version.

Limitations
The current StudyTask model does not expose subtasks or attachments, so this patch does not show non-functional Subtask/Attachment controls. Adding those properly requires extending the model and Firestore mappings additively. This patch preserves the existing persisted fields and task reminder synchronization.
