$ErrorActionPreference = 'Stop'

$manifestPath = Join-Path (Get-Location) 'android\app\src\main\AndroidManifest.xml'
if (-not (Test-Path -LiteralPath $manifestPath)) {
    throw "Could not find '$manifestPath'. Run this script from the Nexora project root folder."
}

$content = Get-Content -LiteralPath $manifestPath -Raw
if ($content.Contains('android.intent.action.TTS_SERVICE')) {
    Write-Host 'Android TTS service query is already present; no manifest changes were needed.' -ForegroundColor Yellow
    exit 0
}

$intentBlock = @'
    <intent>
        <action android:name="android.intent.action.TTS_SERVICE" />
    </intent>
'@

$queriesMatch = [regex]::Match($content, '(?s)<queries\b[^>]*>.*?</queries>')
if ($queriesMatch.Success) {
    $insertAt = $queriesMatch.Index + $queriesMatch.Length - '</queries>'.Length
    $content = $content.Insert($insertAt, "`r`n$intentBlock`r`n")
} else {
    $manifestTag = [regex]::Match($content, '<manifest\b[^>]*>')
    if (-not $manifestTag.Success) {
        throw 'Could not find the opening <manifest> tag. No changes were written.'
    }
    $queriesBlock = @'

    <queries>
        <intent>
            <action android:name="android.intent.action.TTS_SERVICE" />
        </intent>
    </queries>
'@
    $content = $content.Insert($manifestTag.Index + $manifestTag.Length, $queriesBlock)
}

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$backupPath = "$manifestPath.backup-$stamp"
Copy-Item -LiteralPath $manifestPath -Destination $backupPath
Set-Content -LiteralPath $manifestPath -Value $content -Encoding UTF8

Write-Host 'Android text-to-speech query added successfully.' -ForegroundColor Green
Write-Host "Backup created: $backupPath"
