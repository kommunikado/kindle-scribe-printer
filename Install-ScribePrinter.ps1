<#
  Install-ScribePrinter.ps1  - einmal ALS ADMINISTRATOR ausführen
  Legt den Drucker "Kindle Scribe" an (Treiber: Microsoft Print To PDF).
  Der Drucker schreibt jeden Druckauftrag ohne Dialog in eine feste Datei;
  Watch-ScribeFolder.ps1 prüft sie (echtes PDF?) und schickt sie an den Scribe.
#>

$PrinterName = "Kindle Scribe"
$SpoolDir    = "C:\ProgramData\KindleScribe"
$PortFile    = Join-Path $SpoolDir "druckauftrag.pdf"

if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "Bitte als Administrator ausführen (Rechtsklick > Als Administrator ausführen)." -ForegroundColor Red
    exit 1
}

# Ordner anlegen, Schreibrechte für alle (der Druckspooler muss hineinschreiben dürfen)
New-Item -ItemType Directory -Force -Path $SpoolDir | Out-Null
$acl  = Get-Acl $SpoolDir
$rule = New-Object Security.AccessControl.FileSystemAccessRule((New-Object Security.Principal.SecurityIdentifier("S-1-1-0")), "Modify", "ContainerInherit,ObjectInherit", "None", "Allow")
$acl.AddAccessRule($rule); Set-Acl $SpoolDir $acl

# Treiber prüfen
if (-not (Get-PrinterDriver -Name "Microsoft Print To PDF" -ErrorAction SilentlyContinue)) {
    Write-Host "Treiber 'Microsoft Print To PDF' fehlt - aktivieren unter Windows-Features > 'Microsoft Print to PDF'." -ForegroundColor Red
    exit 1
}

# Port = feste Datei
if (-not (Get-PrinterPort -Name $PortFile -ErrorAction SilentlyContinue)) {
    Add-PrinterPort -Name $PortFile
}

# Drucker anlegen (oder neu anlegen)
if (Get-Printer -Name $PrinterName -ErrorAction SilentlyContinue) { Remove-Printer -Name $PrinterName }
Add-Printer -Name $PrinterName -DriverName "Microsoft Print To PDF" -PortName $PortFile

Write-Host "OK: Drucker '$PrinterName' angelegt. Ausgabe: $PortFile" -ForegroundColor Green
Write-Host "Jetzt (als normaler Benutzer) Install-ScribeTools.ps1 ausführen, falls noch nicht geschehen."
