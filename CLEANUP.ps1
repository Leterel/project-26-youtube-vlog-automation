$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot

$active = Get-CimInstance Win32_Process |
    Where-Object {
        $_.Name -match '^python' -and
        $_.CommandLine -match 'pipeline\.py'
    }

if ($active) {
    throw 'Pipeline aktiv. Cleanup nicht erlaubt.'
}

$files = @(
    foreach ($folder in @('TRANSCRIPTS','METADATA','logs','DONE')) {
        Get-ChildItem -LiteralPath (Join-Path $root $folder) `
            -File -Recurse -Force
    }
)

$files | Select-Object FullName, Length | Format-Table -AutoSize

Write-Host "Dateien: $($files.Count)"
Write-Host 'INPUT und config bleiben unangetastet.'
Write-Host 'ACHTUNG: Remove-Item verwendet keinen Papierkorb.'
Write-Host 'YouTube Studio vorher vollstaendig kontrollieren.'

if ($files.Count -eq 0) {
    Write-Host 'Nichts zu bereinigen.'
    return
}

if ((Read-Host 'Zur endgueltigen Loeschung CLEANUP eingeben') -cne 'CLEANUP') {
    Write-Host 'Abgebrochen.'
    return
}

foreach ($file in $files) {
    Remove-Item -LiteralPath $file.FullName
}

$manifest = Join-Path $root 'config\preview_manifest.json'

if (Test-Path -LiteralPath $manifest) {
    Remove-Item -LiteralPath $manifest
}

Write-Host 'Cleanup abgeschlossen.'
