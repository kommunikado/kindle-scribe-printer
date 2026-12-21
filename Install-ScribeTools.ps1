<#
  Install-ScribeTools.ps1  - einmal ausführen (normaler Benutzer, kein Admin nötig)
  1. Rechtsklick-Menü: Senden an > "Kindle Scribe"
  2. Hot-Folder "An Kindle Scribe" auf dem Desktop + Autostart-Überwachung (virtueller Drucker)
#>

$Dir     = "$env:LOCALAPPDATA\KindleScribe"
$Source  = Split-Path -Parent $MyInvocation.MyCommand.Path
New-Item -ItemType Directory -Force -Path $Dir | Out-Null
Copy-Item "$Source\Send-ToScribe.ps1", "$Source\Watch-ScribeFolder.ps1" -Destination $Dir -Force

$ps = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"

# 1) "Senden an"-Verknüpfung
$sendTo = [Environment]::GetFolderPath("SendTo")
$wsh = New-Object -ComObject WScript.Shell
$lnk = $wsh.CreateShortcut("$sendTo\Kindle Scribe.lnk")
$lnk.TargetPath       = $ps
$lnk.Arguments        = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Dir\Send-ToScribe.ps1`""
$lnk.IconLocation     = "$env:WINDIR\System32\shell32.dll,156"
$lnk.WindowStyle      = 7
$lnk.Save()
Write-Host "OK: Rechtsklick > Senden an > Kindle Scribe"

# 2) Hot-Folder-Überwachung bei jeder Anmeldung starten
$action  = New-ScheduledTaskAction -Execute $ps -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Dir\Watch-ScribeFolder.ps1`""
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
$set     = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
Register-ScheduledTask -TaskName "Kindle Scribe Hot-Folder" -Action $action -Trigger $trigger -Settings $set -Force | Out-Null
Start-ScheduledTask -TaskName "Kindle Scribe Hot-Folder"
Write-Host "OK: Ordner 'An Kindle Scribe' auf dem Desktop wird überwacht"

Write-Host ""
Write-Host "Fertig. Kindle-Adresse und Absender in $Dir\Send-ToScribe.ps1 eintragen!"
notepad "$Dir\Send-ToScribe.ps1"
