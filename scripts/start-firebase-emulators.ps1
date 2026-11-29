$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path -Parent $PSScriptRoot
Push-Location $projectRoot
try {
    # Free test entitlements are enabled only in this local emulator process.
    $env:TEST_BILLING_ENABLED = 'true'
    firebase emulators:start `
        --project demo-student-academic-planner `
        --only auth,firestore,functions,storage
}
finally {
    Pop-Location
}
