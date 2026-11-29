$ErrorActionPreference = 'Stop'

$homeScreenPath = Join-Path (Get-Location) 'lib\screens\home\home_screen.dart'
if (-not (Test-Path -LiteralPath $homeScreenPath)) {
    throw "Could not find '$homeScreenPath'. Run this script from the Nexora project root folder."
}

$content = Get-Content -LiteralPath $homeScreenPath -Raw
$importLine = "import '../ai/ai_assistant_screen.dart';"
$importAnchor = "import 'dashboards/teacher_dashboard.dart';"

if (-not $content.Contains($importLine)) {
    if (-not $content.Contains($importAnchor)) {
        throw 'Could not find the expected import section in home_screen.dart. No changes were made.'
    }
    $content = $content.Replace($importAnchor, $importAnchor + [Environment]::NewLine + $importLine)
}

$pattern = '(?s)  Widget _assistantPage\(\) \{.*?  Future<void> _addTask\(\{DateTime\? initialDueDate\}\) async \{'
$replacement = @'
  Widget _assistantPage() {
    return AiAssistantScreen(userType: widget.userType);
  }

  Future<void> _addTask({DateTime? initialDueDate}) async {
'@

if (-not [regex]::IsMatch($content, $pattern)) {
    throw 'Could not find the expected _assistantPage/_showComingSoon section. No changes were written.'
}
$content = [regex]::Replace($content, $pattern, $replacement, 1)

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$backupPath = "$homeScreenPath.backup-$stamp"
Copy-Item -LiteralPath $homeScreenPath -Destination $backupPath
Set-Content -LiteralPath $homeScreenPath -Value $content -Encoding UTF8

Write-Host 'AI Assistant page connected successfully.' -ForegroundColor Green
Write-Host "Backup created: $backupPath"
Write-Host 'Next: run flutter pub get, flutter analyze, then test on Android/iOS/macOS.'
