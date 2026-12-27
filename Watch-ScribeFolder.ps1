<#
  Watch-ScribeFolder.ps1
  Läuft im Hintergrund (Autostart über Install-ScribeTools.ps1) und überwacht:
   1. den Drucker "Kindle Scribe" (Ausgabedatei C:\ProgramData\KindleScribe\druckauftrag.pdf)
   2. den Ordner "Kindle Scribe" in Dokumente
  Jede Datei wird geprüft (echtes, vollständiges PDF?) und dann an den Scribe geschickt.
  Was kein PDF ist, wird NICHT gesendet, sondern in "abgelehnt" verschoben.
#>

$ScriptDir   = Split-Path -Parent $MyInvocation.MyCommand.Path
$SendScript  = Join-Path $ScriptDir "Send-ToScribe.ps1"
$PrinterName = "Kindle Scribe"
$PortFile    = "C:\ProgramData\KindleScribe\druckauftrag.pdf"

$HotFolder   = Join-Path ([Environment]::GetFolderPath("MyDocuments")) "Kindle Scribe"
$DoneFolder  = Join-Path $HotFolder "gesendet"
$RejFolder   = Join-Path $HotFolder "abgelehnt"
$Stage       = Join-Path $env:TEMP "KindleScribe"
New-Item -ItemType Directory -Force -Path $HotFolder, $DoneFolder, $RejFolder, $Stage | Out-Null

$LogFile = Join-Path $env:APPDATA "KindleScribe\send.log"
New-Item -ItemType Directory -Force -Path (Split-Path $LogFile) | Out-Null
function Log($m) { "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')  $m" | Add-Content $LogFile -Encoding UTF8 }

function Wait-FileReady($path) {
    $last = -1
    for ($i = 0; $i -lt 120; $i++) {
        try {
            $s = [IO.File]::Open($path, 'Open', 'Read', 'None'); $len = $s.Length; $s.Close()
            if ($len -gt 0 -and $len -eq $last) { return $true }   # Größe stabil
            $last = $len
        } catch {}
        Start-Sleep -Milliseconds 700
    }
    return $false
}

function Test-IsPdf($path) {
    # Prüfung: beginnt mit "%PDF-" und enthält am Ende "%%EOF" (= vollständig geschrieben)
    try {
        $fs = [IO.File]::OpenRead($path)
        $head = New-Object byte[] 5; [void]$fs.Read($head, 0, 5)
        $tailLen = [Math]::Min(2048, $fs.Length)
        $fs.Seek(-$tailLen, 'End') | Out-Null
        $tail = New-Object byte[] $tailLen; [void]$fs.Read($tail, 0, $tailLen)
        $fs.Close()
        return ([Text.Encoding]::ASCII.GetString($head) -eq "%PDF-") -and
               ([Text.Encoding]::ASCII.GetString($tail) -match "%%EOF")
    } catch { return $false }
}

function Get-SafeName($name) {
    if (-not $name) { $name = "Druck" }
    $name = $name -replace '\.pdf$', ''
    $name = $name -replace '^Microsoft Word - ', '' -replace '\.(docx?|xlsx?|pptx?|html?)$', ''
    $name = ($name -replace '[\\/:*?"<>|]', '_').Trim()
    if ($name.Length -gt 80) { $name = $name.Substring(0, 80) }
    return $name
}

function Send-AndFile($path, $baseName) {
    # Prüfung und ggf. Umwandlung in PDF übernimmt Send-ToScribe.ps1
    $ext = [IO.Path]::GetExtension($path)
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $SendScript $path
    if ($LASTEXITCODE -eq 0) {
        $dest = Join-Path $DoneFolder ("{0:yyyyMMdd-HHmmss}_{1}{2}" -f (Get-Date), $baseName, $ext)
        Move-Item -LiteralPath $path -Destination $dest -Force
    } else {
        Log "Nicht gesendet (kein PDF und nicht umwandelbar, oder Sendefehler): $path"
        Move-Item -LiteralPath $path -Destination (Join-Path $RejFolder (Split-Path $path -Leaf)) -Force
    }
}

# ---------- Druckerausgabe abholen ----------
$lastDocName = $null
function Check-Printer {
    # Dokumentnamen des laufenden Auftrags merken (für einen sinnvollen Dateinamen)
    try {
        $job = Get-PrintJob -PrinterName $PrinterName -ErrorAction Stop | Select-Object -First 1
        if ($job) { $script:lastDocName = $job.DocumentName }
    } catch {}

    if (Test-Path $PortFile) {
        $aktiv = Get-PrintJob -PrinterName $PrinterName -ErrorAction SilentlyContinue |
                 Where-Object { "$($_.JobStatus)" -match "Spooling|Printing" }
        if ($aktiv) { return }  # noch im Druck
        if (-not (Wait-FileReady $PortFile)) { return }
        $base   = Get-SafeName $script:lastDocName
        $staged = Join-Path $Stage ("{0}_{1:HHmmss}.pdf" -f $base, (Get-Date))
        try { Move-Item -LiteralPath $PortFile -Destination $staged -Force } catch { return }
        $script:lastDocName = $null
        Log "Druckauftrag erhalten: $base"
        Send-AndFile $staged $base
    }
}

# ---------- Hot-Folder ----------
function Check-Folder {
    Get-ChildItem -Path $HotFolder -File | Where-Object { $_.LastWriteTime -lt (Get-Date).AddSeconds(-2) } | ForEach-Object {
        if (Wait-FileReady $_.FullName) { Send-AndFile $_.FullName (Get-SafeName $_.BaseName) }
    }
}

# nur eine Instanz gleichzeitig
$mutex = New-Object System.Threading.Mutex($false, "Local\KindleScribeWatcher")
if (-not $mutex.WaitOne(0)) { exit 0 }

Log "Überwachung gestartet"
while ($true) {
    try { Check-Printer } catch { Log "FEHLER Drucker: $($_.Exception.Message) [Zeile $($_.InvocationInfo.ScriptLineNumber)]"; Start-Sleep -Seconds 5 }
    try { Check-Folder }  catch { Log "FEHLER Ordner: $($_.Exception.Message) [Zeile $($_.InvocationInfo.ScriptLineNumber)]"; Start-Sleep -Seconds 5 }
    Start-Sleep -Seconds 1
}
