$ErrorActionPreference = 'Stop'

$homeScreenPath = Join-Path (Get-Location) 'lib\screens\home\home_screen.dart'
if (-not (Test-Path -LiteralPath $homeScreenPath)) {
    throw "Could not find '$homeScreenPath'. Run this script from the Nexora project root folder."
}

$content = Get-Content -LiteralPath $homeScreenPath -Raw
$original = $content

# Ensure the existing AI screen is imported. This is idempotent.
$importLine = "import '../ai/ai_assistant_screen.dart';"
$importAnchor = "import 'dashboards/teacher_dashboard.dart';"
if (-not $content.Contains($importLine)) {
    if (-not $content.Contains($importAnchor)) {
        throw 'Could not find the expected dashboard import section. No changes were written.'
    }
    $content = $content.Replace($importAnchor, $importAnchor + [Environment]::NewLine + $importLine)
}

# Use the real AI screen instead of the original Coming Soon placeholder.
$assistantPattern = '(?s)  Widget _assistantPage\(\) \{.*?  Future<void> _addTask\(\{DateTime\? initialDueDate\}\) async \{'
$assistantReplacement = @'
  Widget _assistantPage() {
    return AiAssistantScreen(userType: widget.userType);
  }

  Future<void> _addTask({DateTime? initialDueDate}) async {
'@
if (-not [regex]::IsMatch($content, $assistantPattern)) {
    throw 'Could not find the _assistantPage/_addTask section. No changes were written.'
}
$content = [regex]::Replace($content, $assistantPattern, $assistantReplacement, 1)

# Add the shared AI Assistant as the final Teacher page. Preserve the existing indices:
# Home=0, Tasks=1, Courses=2, Lessons=3, Calendar=4, AI=5.
$pagesStart = $content.IndexOf('List<Widget> _pagesForCurrentUser()')
$pagesEnd = $content.IndexOf('List<NavigationDestination> _destinationsForCurrentUser()', $pagesStart)
if ($pagesStart -lt 0 -or $pagesEnd -lt 0) {
    throw 'Could not locate _pagesForCurrentUser. No changes were written.'
}
$pagesSection = $content.Substring($pagesStart, $pagesEnd - $pagesStart)
$teacherPagesPattern = "(?s)case 'teacher':\s*return \[\s*dashboard,\s*_tasksPage\(\),\s*_coursesPage\(\),\s*const LessonScheduleScreen\(\),\s*_calendarPage\(\),?\s*(?:_assistantPage\(\),?\s*)?\];"
$teacherPagesReplacement = @'
case 'teacher':
        return [
          dashboard,
          _tasksPage(),
          _coursesPage(),
          const LessonScheduleScreen(),
          _calendarPage(),
          _assistantPage(),
        ];
'@
if (-not [regex]::IsMatch($pagesSection, $teacherPagesPattern)) {
    throw 'Could not locate the expected Teacher pages list. No changes were written.'
}
$pagesSection = [regex]::Replace($pagesSection, $teacherPagesPattern, $teacherPagesReplacement, 1)
$content = $content.Substring(0, $pagesStart) + $pagesSection + $content.Substring($pagesEnd)

# Add the matching final destination in the Teacher navigation bar and drawer.
$destStart = $content.IndexOf('List<NavigationDestination> _destinationsForCurrentUser()')
$destEnd = $content.IndexOf('void _goHome()', $destStart)
if ($destStart -lt 0 -or $destEnd -lt 0) {
    throw 'Could not locate _destinationsForCurrentUser. No changes were written.'
}
$destSection = $content.Substring($destStart, $destEnd - $destStart)
$teacherDestPattern = "(?s)case 'teacher':\s*return const \[.*?\];"
$teacherDestReplacement = @'
case 'teacher':
        return const [
          NavigationDestination(
            icon: Icon(Icons.grid_view_rounded),
            selectedIcon: Icon(Icons.grid_view_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.checklist_rounded),
            label: 'Tasks',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_rounded),
            label: 'Subjects',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_available_rounded),
            selectedIcon: Icon(Icons.event_available_rounded),
            label: 'Lessons',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_rounded),
            label: 'Calendar',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_awesome_rounded),
            selectedIcon: Icon(Icons.auto_awesome_rounded),
            label: 'AI Assistant',
          ),
        ];
'@
if (-not [regex]::IsMatch($destSection, $teacherDestPattern)) {
    throw 'Could not locate the expected Teacher navigation destinations. No changes were written.'
}
$destSection = [regex]::Replace($destSection, $teacherDestPattern, $teacherDestReplacement, 1)
$content = $content.Substring(0, $destStart) + $destSection + $content.Substring($destEnd)

if ($content -eq $original) {
    Write-Host 'Teacher AI is already connected; no HomeScreen changes were needed.' -ForegroundColor Yellow
    exit 0
}

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$backupPath = "$homeScreenPath.backup-$stamp"
Copy-Item -LiteralPath $homeScreenPath -Destination $backupPath
Set-Content -LiteralPath $homeScreenPath -Value $content -Encoding UTF8

Write-Host 'Teacher AI Assistant connected successfully.' -ForegroundColor Green
Write-Host "Backup created: $backupPath"
Write-Host 'Teacher navigation: Home, Tasks, Subjects, Lessons, Calendar, AI Assistant.'
Write-Host 'Next run: flutter analyze, then flutter run on Android/iOS/macOS.'
