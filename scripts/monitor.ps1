param(
    [Parameter(Mandatory)]
    [string]$Log,

    [ValidateSet('VORSCHAU','UPLOAD')]
    [string]$Mode
)

$start = Get-Date

while ($true) {
    $lines = @()
    if (Test-Path -LiteralPath $Log) {
        $lines = @(Get-Content -LiteralPath $Log)
        $start = (Get-Item -LiteralPath $Log).CreationTime
    }

    $total = 0
    $header = $lines | Where-Object {
        $_ -match '^INPUT:\s*\d+\s*MP4'
    } | Select-Object -Last 1

    if ($header -match 'INPUT:\s*(\d+)') {
        $total = [int]$Matches[1]
    }

    $done = @($lines | Where-Object {
        $_ -match '^\s*(PREVIEW OK|OK: https://|Bereits auf YouTube vorhanden:|Laut lokalem Status bereits hochgeladen:|Schon hochgeladen:)'
    }).Count

    $errors = @($lines | Where-Object {
        $_ -match '^\s*FEHLER:'
    }).Count

    $current = 'Initialisierung / Preflight'
    $sent = 0
    $size = 0
    $mbps = 0
    $phase = 'Initialisierung'
    $uploadedBytes = 0

    foreach ($line in $lines) {
        if ($line -match '^\s*(.+\.mp4)\s*$') {
            $current = $Matches[1]
            $sent = 0
            $size = 0
            $mbps = 0
            $phase = 'Dateipruefung'
        }
        elseif ($line -match 'Whisper Turbo CUDA \.\.\.') {
            $phase = 'Whisper / CUDA'
        }
        elseif ($line -match '^\s*Titel:') {
            $phase = 'Metadaten vorbereitet'
        }
        elseif ($line -match '^\s*PROGRESS (\d+) (\d+) ([\d.]+) Mbps') {
            $sent = [long]$Matches[1]
            $size = [long]$Matches[2]
            $mbps = [double]::Parse(
                $Matches[3],
                [cultureinfo]::InvariantCulture
            )
            $phase = 'YouTube Upload'
        }
        elseif ($line -match '^\s*OK: https://') {
            $uploadedBytes += $sent
            $sent = 0
            $phase = 'Upload abgeschlossen'
        }
        elseif ($line -match '^\s*PREVIEW OK') {
            $phase = 'Vorschau abgeschlossen'
        }
    }

    $elapsed = (Get-Date) - $start
    $percent = if ($total -gt 0) {
        [math]::Min(100, 100 * $done / $total)
    } else { 0 }

    $filePercent = if ($size -gt 0) {
        100 * $sent / $size
    } else { 0 }

    $filled = [int][math]::Floor($percent / 2)
    $bar = ('#' * $filled) + ('.' * (50 - $filled))

    $eta = 'Ausstehend'
    $end = 'Ausstehend'

    if ($done -gt 0 -and $total -gt $done) {
        $remaining = [timespan]::FromSeconds(
            $elapsed.TotalSeconds / $done * ($total - $done)
        )
        $eta = $remaining.ToString('dd\.hh\:mm\:ss')
        $end = ((Get-Date) + $remaining).ToString('dd.MM.yyyy HH:mm:ss')
    }

    $gpu = & nvidia-smi `
        --query-gpu=utilization.gpu,memory.used,memory.total,temperature.gpu `
        --format=csv,noheader,nounits 2>$null |
        Select-Object -First 1

    $finished = $lines | Where-Object {
        $_ -match '^PIPELINE EXITCODE:'
    } | Select-Object -Last 1

    Clear-Host
    Write-Host '========================================================' -ForegroundColor Cyan
    Write-Host " PROJECT 26 // YOUTUBE CONTROL CENTER // $Mode" -ForegroundColor Cyan
    Write-Host '========================================================' -ForegroundColor Cyan
    Write-Host ''
    Write-Host " [$bar] $($percent.ToString('F1')) %" -ForegroundColor Green
    Write-Host ''
    Write-Host " Videos erledigt : $done / $total"
    Write-Host " Fehler          : $errors"
    Write-Host " Start           : $($start.ToString('dd.MM.yyyy HH:mm:ss'))"
    Write-Host " Laufzeit        : $($elapsed.ToString('dd\.hh\:mm\:ss'))"
    Write-Host " ETA             : $eta"
    Write-Host " Ende erwartet   : $end"
    Write-Host ''
    Write-Host " Datei           : $current" -ForegroundColor Yellow
    Write-Host " Phase           : $phase"

    if ($Mode -eq 'UPLOAD') {
        Write-Host " Dateifortschritt: $($filePercent.ToString('F1')) %"
        Write-Host " Datei GiB       : $(($sent / 1GB).ToString('F2')) / $(($size / 1GB).ToString('F2'))"
        Write-Host " Uploadrate avg  : $mbps Mbps"
        Write-Host " Batch GiB       : $((($uploadedBytes + $sent) / 1GB).ToString('F2')) uebertragen"
    }

    Write-Host ''
    Write-Host ' GPU: Auslastung %, VRAM MiB belegt/gesamt, Temperatur C'
    Write-Host " $gpu" -ForegroundColor Cyan
    Write-Host ''
    Write-Host ' LIVE LOG' -ForegroundColor Yellow
    Write-Host '--------------------------------------------------------'
    $lines | Select-Object -Last 8 | ForEach-Object {
        Write-Host " $_"
    }

    if ($finished) {
        Write-Host "`n $finished" -ForegroundColor Cyan
        Write-Host ' Monitor beendet.'
        break
    }

    Write-Host "`n Ctrl+C beendet nur den Monitor."
    Start-Sleep -Seconds 2
}
