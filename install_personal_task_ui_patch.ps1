$ErrorActionPreference = 'Stop'

$projectRoot = (Get-Location).Path
$pubspecPath = Join-Path $projectRoot 'pubspec.yaml'
$homePath = Join-Path $projectRoot 'lib\screens\home\home_screen.dart'
$formPath = Join-Path $projectRoot 'lib\screens\tasks\personal_task_form_dialog.dart'
$detailsPath = Join-Path $projectRoot 'lib\screens\tasks\personal_task_details_screen.dart'

if (-not (Test-Path $pubspecPath)) {
  throw 'Open PowerShell in the Nexora project root (the folder containing pubspec.yaml), then run this script again.'
}
if (-not (Test-Path $homePath)) {
  throw "Could not find HomeScreen: $homePath"
}
if (-not (Test-Path $formPath) -or -not (Test-Path $detailsPath)) {
  throw 'The two Personal task UI Dart files are missing. Extract this ZIP into the project root and allow the lib folder to merge.'
}

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$content = [System.IO.File]::ReadAllText($homePath)
$original = $content

function Replace-ExactlyOnce {
  param(
    [string]$Text,
    [string]$Pattern,
    [string]$Replacement,
    [string]$Description
  )
  $matches = [regex]::Matches($Text, $Pattern)
  if ($matches.Count -ne 1) {
    throw "Expected exactly one match for '$Description' but found $($matches.Count). No HomeScreen changes were written. Your file may differ from the version this patch targets."
  }
  $regex = [regex]::new($Pattern)
  return $regex.Replace($Text, $Replacement, 1)
}

# Add imports only if they are not already present.
if ($content -notmatch "import '../tasks/personal_task_form_dialog\.dart';") {
  $importPattern = "(?m)^import '../tasks/add_task_dialog\.dart';[ \t]*"
  $content = Replace-ExactlyOnce $content $importPattern "import '../tasks/add_task_dialog.dart';`r`nimport '../tasks/personal_task_form_dialog.dart';`r`nimport '../tasks/personal_task_details_screen.dart';" 'task form imports'
} elseif ($content -notmatch "import '../tasks/personal_task_details_screen\.dart';") {
  $importPattern = "(?m)^import '../tasks/personal_task_form_dialog\.dart';[ \t]*"
  $content = Replace-ExactlyOnce $content $importPattern "import '../tasks/personal_task_form_dialog.dart';`r`nimport '../tasks/personal_task_details_screen.dart';" 'task details import'
}

# Add a Personal-only details route method.
if ($content -notmatch 'Future<void> _openPersonalTaskDetails\(') {
  $detailsMethod = @'
  Future<void> _openPersonalTaskDetails(_TaskRecord record) async {
    final index = _taskRecords.indexWhere((item) => item.id == record.id);
    if (index < 0) {
      _showMessage('This task is no longer available. Please refresh and try again.');
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PersonalTaskDetailsScreen(
          task: record.task,
          onEdit: () => unawaited(_editTask(index)),
          onToggleCompletion: (isDone) =>
              unawaited(_updateTaskCompletion(record.id, isDone)),
          onDelete: () => unawaited(_deleteTask(index)),
        ),
      ),
    );
  }

'@
  $methodPattern = '(?m)^  Widget _tasksPage\(\) \{'
  $content = Replace-ExactlyOnce $content $methodPattern ($detailsMethod + '  Widget _tasksPage() {') 'Personal details route method'
}

# Use the Personal-only form for creating tasks in Personal; preserve AddTaskDialog elsewhere.
if ($content -notmatch 'PersonalTaskFormDialog\(initialDueDate: initialDueDate\)') {
  $addPattern = 'final result = await showDialog<StudyTask>\(\s*context: context,\s*builder: \(dialogContext\) => AddTaskDialog\(\s*initialDueDate: initialDueDate,\s*\),\s*\);'
  $addReplacement = @'
final result = await showDialog<StudyTask>(
      context: context,
      builder: (dialogContext) => widget.userType.toLowerCase() == 'personal'
          ? PersonalTaskFormDialog(initialDueDate: initialDueDate)
          : AddTaskDialog(initialDueDate: initialDueDate),
    );
'@
  $content = Replace-ExactlyOnce $content $addPattern $addReplacement 'add-task dialog selection'
}

# Use the Personal-only form for editing tasks in Personal; preserve existing student/teacher form.
if ($content -notmatch 'PersonalTaskFormDialog\(\s*task: existingTask') {
  $editPattern = 'final updatedTask = await showDialog<StudyTask>\(\s*context: context,\s*builder: \(dialogContext\) => AddTaskDialog\(\s*task: existingTask,\s*\),\s*\);'
  $editReplacement = @'
final updatedTask = await showDialog<StudyTask>(
      context: context,
      builder: (dialogContext) => widget.userType.toLowerCase() == 'personal'
          ? PersonalTaskFormDialog(task: existingTask)
          : AddTaskDialog(task: existingTask),
    );
'@
  $content = Replace-ExactlyOnce $content $editPattern $editReplacement 'edit-task dialog selection'
}

# Tapping a task opens Personal task details only for Personal; Student/Teacher still edit as before.
if ($content -notmatch '_openPersonalTaskDetails\(record\)') {
  $tapPattern = 'onTap: \{\s*if \(originalIndex >= 0\) \{\s*_editTask\(originalIndex\);\s*\}\s*\},'
  $tapReplacement = @'
onTap: () {
                if (originalIndex < 0) return;
                if (widget.userType.toLowerCase() == 'personal') {
                  unawaited(_openPersonalTaskDetails(record));
                } else {
                  unawaited(_editTask(originalIndex));
                }
              },
'@
  $content = Replace-ExactlyOnce $content $tapPattern $tapReplacement 'task tile tap behavior'
}

if ($content -eq $original) {
  Write-Host 'Personal task UI already appears to be integrated. No HomeScreen changes were needed.' -ForegroundColor Yellow
  exit 0
}

$backupDir = Join-Path $projectRoot '.nexora_backups'
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$backupPath = Join-Path $backupDir "home_screen_before_personal_task_ui_$timestamp.dart"
[System.IO.File]::Copy($homePath, $backupPath, $false)
[System.IO.File]::WriteAllText($homePath, $content, $utf8NoBom)

Write-Host ''
Write-Host 'Personal-only Add Task and Task Details UI has been integrated.' -ForegroundColor Green
Write-Host "Backup: $backupPath" -ForegroundColor Cyan
Write-Host 'Student and Teacher continue using the existing AddTaskDialog and task-tap behavior.' -ForegroundColor Green
Write-Host 'Next run: flutter analyze' -ForegroundColor Yellow
