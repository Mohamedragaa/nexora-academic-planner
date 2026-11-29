$ErrorActionPreference = 'Stop'

$projectRoot = Get-Location
$homeScreenPath = Join-Path $projectRoot 'lib\screens\home\home_screen.dart'
$screenPath = Join-Path $projectRoot 'lib\screens\classrooms\academic_classrooms_screen.dart'
$servicePath = Join-Path $projectRoot 'lib\services\academic_classroom_service.dart'
$modelPath = Join-Path $projectRoot 'lib\models\academic_classroom.dart'

foreach ($path in @($homeScreenPath, $screenPath, $servicePath, $modelPath)) {
    if (-not (Test-Path -LiteralPath $path)) {
        throw "Required file not found: $path. Extract the patch ZIP into the Nexora project root first."
    }
}

$content = Get-Content -LiteralPath $homeScreenPath -Raw
$original = $content

$importLine = "import '../classrooms/academic_classrooms_screen.dart';"
$importAnchor = "import '../focus/focus_time_screen.dart';"
if (-not $content.Contains($importLine)) {
    if (-not $content.Contains($importAnchor)) {
        throw 'Could not find the HomeScreen import anchor. No HomeScreen changes were written.'
    }
    $content = $content.Replace($importAnchor, $importAnchor + [Environment]::NewLine + $importLine)
}

# Add a drawer entry without changing the existing bottom-navigation indices.
$drawerLabel = "title: const Text('Academic Classrooms')"
if (-not $content.Contains($drawerLabel)) {
    $pattern = '(?s)([ \t]*ListTile\(\s*leading:\s*const Icon\(Icons\.timer_rounded\),)'
    $entry = @'
                  if (widget.userType == 'student' || widget.userType == 'teacher')
                    ListTile(
                      leading: const Icon(Icons.school_rounded),
                      title: const Text('Academic Classrooms'),
                      subtitle: const Text('Official teacher-student classes'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        _scaffoldKey.currentState?.closeDrawer();
                        unawaited(
                          Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => AcademicClassroomsScreen(
                                userType: widget.userType,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
'@
    if (-not [regex]::IsMatch($content, $pattern)) {
        throw 'Could not find the Focus Time drawer item. No HomeScreen changes were written.'
    }
    $content = [regex]::Replace($content, $pattern, $entry + '$1', 1)
}

if ($content -ne $original) {
    $backup = "$homeScreenPath.backup-classrooms-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
    Copy-Item -LiteralPath $homeScreenPath -Destination $backup
    Set-Content -LiteralPath $homeScreenPath -Value $content -Encoding utf8
    Write-Host "HomeScreen updated. Backup created: $backup" -ForegroundColor Green
} else {
    Write-Host 'HomeScreen already contains the Academic Classrooms entry.' -ForegroundColor Yellow
}

Write-Host ''
Write-Host 'Academic Classrooms files are installed.' -ForegroundColor Green
Write-Host 'Next: merge docs\firestore_classrooms_rules_addition.txt into Firebase Console Rules, then run flutter analyze.' -ForegroundColor Cyan
