param(
    [Parameter(Mandatory)]
    [string]$Log,

    [ValidateSet('VORSCHAU','UPLOAD')]
    [string]$Mode,

    [Parameter(Mandatory)]
    [System.Diagnostics.Process]$Process
)

function New-Bar {
    param([double]$Percent, [int]$Width = 48)

    $Percent = [math]::Max(0, [math]::Min(100, $Percent))
    $filled = [int][math]::Floor($Percent / 100 * $Width)

    return ('#' * $filled) + ('.' * ($Width - $filled))
}

$null = $Process.Handle
$start = $Process.StartTime
$hashStart = $null

while ($true) {
    $Process.Refresh()
    $finished = $Process.HasExited

    $lines = @(
        Get-Content -LiteralPath $Log `
            -Encoding utf8 -ErrorAction SilentlyContinue
    )

    $total = 0
    $done = 0
    $errors = 0
    $batchSize = 0
    $hashRead = 0
    $hashSize = 0
    $hashDone = $false
    $uploaded = 0
    $sent = 0
    $size = 0
    $mbps = 0
    $current = 'Initialisierung'
    $phase = 'Preflight / YouTube API'
    $slot = '-'

    foreach ($line in $lines) {
        switch -Regex ($line) {
            '^INPUT:\s*(\d+)\s*MP4' {
                $total = [int]$Matches[1]
            }
            '^BATCH_BYTES (\d+)' {
                $batchSize = [long]$Matches[1]
            }
            '^HASH_FILE (\d+) (\d+) (.+)$' {
                $current = $Matches[3]
                $phase = "SHA256 $($Matches[1]) / $($Matches[2])"

                if (-not $hashStart) {
                    $hashStart = Get-Date
                }
            }
            '^HASH_PROGRESS (\d+) (\d+)' {
                $hashRead = [long]$Matches[1]
                $hashSize = [long]$Matches[2]
            }
            '^HASH_DONE' {
                $hashDone = $true
                $phase = 'SHA256 abgeschlossen'
            }
            '^(?!HASH_FILE\s)\s*(.+\.mp4)\s*$' {
                $current = $Matches[1]
                $phase = 'Dateipruefung / Cache'
                $sent = 0
                $size = 0
                $mbps = 0
            }
            'Whisper Turbo CUDA \.\.\.' {
                $phase = 'Whisper Turbo / CUDA'
            }
            '^\s*Titel:' {
                $phase = 'Metadaten vorbereitet'
            }
            '^\s*(Geplant|Termin aktualisiert):\s*(.+)$' {
                $slot = $Matches[2]
            }
            '^\s*PROGRESS (\d+) (\d+) ([\d.]+) Mbps' {
                $sent = [long]$Matches[1]
                $size = [long]$Matches[2]
                $mbps = [double]::Parse(
                    $Matches[3],
                    [cultureinfo]::InvariantCulture
                )
                $phase = 'YouTube Upload'
            }
            '^\s*OK: https://' {
                $done++
                $uploaded += $sent
                $sent = 0
                $size = 0
                $phase = 'Upload abgeschlossen'
            }
            '^\s*PREVIEW OK' {
                $done++
                $phase = 'Vorschau abgeschlossen'
            }
            '^\s*(Bereits auf YouTube vorhanden:|Laut lokalem Status bereits hochgeladen:|Schon hochgeladen:)' {
                $done++
                $phase = 'Duplikat uebersprungen'
            }
            '^\s*FEHLER:' {
                $errors++
                $phase = 'Fehler'
            }
        }
    }

    $now = Get-Date

    if ($finished) {
        try {
            $exitTime = $Process.ExitTime

            if ($null -ne $exitTime) {
                $now = $exitTime
            }
        }
        catch {}
    }
    $elapsed = $now - $start

    $percent = if ($total -gt 0) {
        [math]::Min(100, 100 * $done / $total)
    } else { 0 }

    $hashPercent = if ($hashSize -gt 0) {
        100 * $hashRead / $hashSize
    } else { 0 }

    $filePercent = if ($size -gt 0) {
        100 * $sent / $size
    } else { 0 }

    $eta = 'Ausstehend'
    $end = 'Ausstehend'

    if ($finished) {
        $eta = 'Beendet'
        $end = $now.ToString('dd.MM.yyyy HH:mm:ss')
    }
    elseif ($done -gt 0 -and $total -gt $done) {
        $remaining = [timespan]::FromSeconds(
            $elapsed.TotalSeconds / $done * ($total - $done)
        )

        $eta = $remaining.ToString('hh\:mm\:ss')
        $end = ($now + $remaining).ToString('dd.MM.yyyy HH:mm:ss')
    }

    $hashEta = '-'

    if ($hashStart -and $hashRead -gt 0 -and -not $hashDone) {
        $seconds = ($now - $hashStart).TotalSeconds
        $remainingBytes = [math]::Max([long]0, [long]($hashSize - $hashRead))

        $hashEta = [timespan]::FromSeconds(
            $seconds / $hashRead * $remainingBytes
        ).ToString('hh\:mm\:ss')
    }

    $gpuText = 'Nicht verfuegbar'

    try {
        $gpu = & nvidia-smi `
            --query-gpu=utilization.gpu,memory.used,memory.total,temperature.gpu `
            --format=csv,noheader,nounits 2>$null |
            Select-Object -First 1

        if ($gpu) {
            $g = $gpu -split ',\s*'

            if ($g.Count -ge 4) {
                $gpuText = "GPU $($g[0]) % | VRAM $($g[1]) / $($g[2]) MiB | $($g[3]) C"
            }
        }
    }
    catch {}

    Clear-Host

    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host " PROJECT 26 | YOUTUBE CONTROL CENTER | $Mode" -ForegroundColor Cyan
    Write-Host '============================================================' -ForegroundColor Cyan

    Write-Host ''
    Write-Host " [$(New-Bar $percent)] $($percent.ToString('F1')) %" -ForegroundColor Green
    Write-Host " Videos          : $done / $total"
    Write-Host " Fehler          : $errors"
    Write-Host " Start           : $($start.ToString('dd.MM.yyyy HH:mm:ss'))"
    Write-Host " Laufzeit        : $($elapsed.ToString('dd\.hh\:mm\:ss'))"
    Write-Host " ETA (Schaetzung): $eta"
    Write-Host " Ende            : $end"

    Write-Host ''
    Write-Host " Datei           : $current" -ForegroundColor Yellow
    Write-Host " Phase           : $phase"
    Write-Host " Termin          : $slot"

    if ($hashSize -gt 0 -and -not $hashDone) {
        Write-Host ''
        Write-Host ' SHA256 BATCH' -ForegroundColor Cyan
        Write-Host " [$(New-Bar $hashPercent)] $($hashPercent.ToString('F1')) %"
        Write-Host " Gelesen         : $(($hashRead / 1GB).ToString('F2')) / $(($hashSize / 1GB).ToString('F2')) GiB"
        Write-Host " Hash ETA        : $hashEta"
    }

    if ($Mode -eq 'UPLOAD') {
        Write-Host ''
        Write-Host ' UPLOAD' -ForegroundColor Cyan
        Write-Host " [$(New-Bar $filePercent)] $($filePercent.ToString('F1')) %"
        Write-Host " Aktuelle Datei  : $(($sent / 1GB).ToString('F2')) / $(($size / 1GB).ToString('F2')) GiB"
        Write-Host " Uploadrate avg  : $mbps Mbps"
        Write-Host " Uebertragen     : $((($uploaded + $sent) / 1GB).ToString('F2')) GiB"
        Write-Host " INPUT gesamt    : $(($batchSize / 1GB).ToString('F2')) GiB"
    }

    Write-Host ''
    Write-Host " $gpuText" -ForegroundColor Cyan
    Write-Host ''
    Write-Host ' LIVE LOG' -ForegroundColor Yellow
    Write-Host '------------------------------------------------------------'

    $lines |
        Where-Object {
            $_ -notmatch '^(HASH_PROGRESS|HASH_FILE|BATCH_BYTES)' -and
            $_ -notmatch '^\s*PROGRESS '
        } |
        Select-Object -Last 8 |
        ForEach-Object {
            Write-Host " $_"
        }

    if ($finished) {
        $Process.WaitForExit()

        $code = $null

        try {
            $code = $Process.ExitCode
        }
        catch {}
        $color = if ($null -ne $code -and $code -eq 0) { 'Green' } else { 'Red' }

        Write-Host ''
        Write-Host '============================================================'
        if ($null -eq $code) {
            Write-Host ' PIPELINE EXITCODE: Nicht verfuegbar' -ForegroundColor Yellow
        }
        else {
            Write-Host " PIPELINE EXITCODE: $code" -ForegroundColor $color
        }
        Write-Host " ABSCHLUSS: $done / $total Videos"
        Write-Host " ENDE: $end"
        Write-Host '============================================================'
        break
    }

    Write-Host ''
    Write-Host ' Pipeline arbeitet im Hintergrund.'
    Start-Sleep -Seconds 2
}
