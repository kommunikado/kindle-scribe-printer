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
# Unsichtbarer Start: powershell.exe -WindowStyle Hidden lässt beim Start kurz ein Fenster aufblitzen.
# Deshalb startet die Aufgabe einen kleinen VBS-Starter, der PowerShell ganz ohne Fenster aufruft (Stil 0)
# und wartet, bis das Skript endet.
$vbs = Join-Path $Dir "Start-unsichtbar.vbs"
$befehl = ("`"$ps`" -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$Dir\Watch-ScribeFolder.ps1`"").Replace('"', '""')
@('Set sh = CreateObject("WScript.Shell")', ('WScript.Quit sh.Run("' + $befehl + '", 0, True)')) | Out-File -LiteralPath $vbs -Encoding Unicode
$action  = New-ScheduledTaskAction -Execute "$env:WINDIR\System32\wscript.exe" -Argument "`"$vbs`""
$logon   = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
# zusätzlich alle 5 Minuten: läuft die Überwachung nicht mehr, wird sie neu gestartet
$wieder  = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 5)
$set     = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
             -MultipleInstances IgnoreNew -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1) -StartWhenAvailable
$princ   = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType Interactive -RunLevel Limited
Register-ScheduledTask -TaskName "Kindle Scribe Hot-Folder" -Action $action -Trigger @($logon, $wieder) -Settings $set -Principal $princ -Force | Out-Null
Start-ScheduledTask -TaskName "Kindle Scribe Hot-Folder"
Write-Host "OK: Ordner 'An Kindle Scribe' auf dem Desktop wird überwacht"

Write-Host ""
Write-Host "Fertig. Kindle-Adresse und Absender in $Dir\Send-ToScribe.ps1 eintragen!"
notepad "$Dir\Send-ToScribe.ps1"
