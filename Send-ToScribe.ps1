<#
  Send-ToScribe.ps1
  Schickt PDFs per "Send to Kindle"-Mail an den Kindle Scribe.
  Absender: deine bei Amazon freigegebene Adresse (muss bei Amazon als genehmigter Absender eingetragen sein)

  Aufruf:
    .\Send-ToScribe.ps1 "C:\Pfad\Datei.pdf" "C:\Pfad\Zweite.pdf"
  oder per Rechtsklick > Senden an > "Kindle Scribe" (siehe Install-ScribeTools.ps1)
#>

param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$Files
)

# ===================== KONFIGURATION =====================
$KindleAddress = "DEIN-NAME@kindle.com"     # <- Kindle: Einstellungen > Ihr Konto > Send-to-Kindle-E-Mail
$SenderAddress = "du@example.com"           # <- muss bei Amazon als genehmigter Absender eingetragen sein
$Method        = "Outlook"                       # "Outlook" (klassisches Outlook, kein Passwort nötig) oder "SMTP"

# Nur für $Method = "SMTP" (z. B. Microsoft 365):
$SmtpServer    = "smtp.office365.com"
$SmtpPort      = 587
$CredFile      = Join-Path $env:APPDATA "KindleScribe\smtp-cred.xml"   # wird beim ersten Lauf angelegt
# =========================================================

$MaxBytes = 50MB   # Limit von Send to Kindle per Mail
$LogFile  = Join-Path $env:APPDATA "KindleScribe\send.log"
New-Item -ItemType Directory -Force -Path (Split-Path $LogFile) | Out-Null
function Log($msg) { "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')  $msg" | Add-Content -Path $LogFile -Encoding UTF8; Write-Host $msg }

$pdfs = @($Files | Where-Object { $_ -and (Test-Path $_) } |
          Get-Item | Where-Object { $_.Extension -ieq ".pdf" })

if ($pdfs.Count -eq 0) { Log "Keine PDF-Dateien übergeben."; exit 1 }

function Send-ViaOutlook($file) {
    $ol   = New-Object -ComObject Outlook.Application
    $ns   = $ol.GetNamespace("MAPI")
    $acct = $null
    foreach ($a in $ns.Accounts) { if ($a.SmtpAddress -ieq $SenderAddress) { $acct = $a; break } }
    if (-not $acct) {
        $vorhanden = (@($ns.Accounts) | ForEach-Object { $_.SmtpAddress }) -join ", "
        throw "Konto $SenderAddress nicht in Outlook gefunden. Vorhandene Konten: $vorhanden"
    }

    # Mail direkt im Postfach des Absenderkontos anlegen (Entwürfe dieses Kontos).
    # Dann sendet Outlook automatisch über dieses Konto - zuverlässiger als SendUsingAccount aus PowerShell.
    $mail = $null
    try {
        $drafts = $acct.DeliveryStore.GetDefaultFolder(16)   # 16 = Entwürfe
        $mail   = $drafts.Items.Add(0)                        # 0 = E-Mail
    } catch {
        $mail = $ol.CreateItem(0)
    }
    try { $mail.SendUsingAccount = $acct } catch { }

    $mail.To      = $KindleAddress
    # WICHTIG: Betreff NICHT "convert" - sonst wird das PDF umgewandelt und man kann nicht mehr direkt auf die Seite schreiben
    $mail.Subject = $file.BaseName
    $mail.BodyFormat = 1   # Nur-Text: verhindert winmail.dat, mit der Amazon den Anhang nicht findet
    $mail.Body    = "PDF fuer Kindle Scribe"
    [void]$mail.Attachments.Add($file.FullName)

    # Kontrolle: über welches Konto geht die Mail raus?
    $ueber = $null
    try { $ueber = $mail.SendUsingAccount.SmtpAddress } catch { }
    if ($ueber -and $ueber -ine $SenderAddress) {
        $mail.Delete()
        throw "Outlook wollte über $ueber statt $SenderAddress senden - abgebrochen"
    }
    $mail.Send()
}

function Send-ViaSmtp($file) {
    if (-not (Test-Path $CredFile)) {
        $cred = Get-Credential -UserName $SenderAddress -Message "SMTP-Passwort für $SenderAddress (wird verschlüsselt gespeichert)"
        $cred | Export-Clixml -Path $CredFile
    }
    $cred = Import-Clixml -Path $CredFile
    Send-MailMessage -From $SenderAddress -To $KindleAddress -Subject $file.BaseName -Body " " `
        -Attachments $file.FullName -SmtpServer $SmtpServer -Port $SmtpPort -UseSsl -Credential $cred -Encoding UTF8
}

$ok = 0
foreach ($f in $pdfs) {
    if ($f.Length -gt $MaxBytes) { Log "ÜBERSPRUNGEN (größer 50 MB): $($f.Name)"; continue }
    try {
        if ($Method -eq "SMTP") { Send-ViaSmtp $f } else { Send-ViaOutlook $f }
        Log "Gesendet: $($f.Name)"
        $ok++
    } catch {
        Log "FEHLER bei $($f.Name): $($_.Exception.Message)"
    }
}

# Kurze Windows-Meldung
try {
    Add-Type -AssemblyName System.Windows.Forms
    $n = New-Object System.Windows.Forms.NotifyIcon
    $n.Icon = [System.Drawing.SystemIcons]::Information
    $n.Visible = $true
    $n.ShowBalloonTip(4000, "Kindle Scribe", "$ok von $($pdfs.Count) PDF(s) gesendet", "Info")
    Start-Sleep -Seconds 5; $n.Dispose()
} catch {}

if ($ok -eq $pdfs.Count) { exit 0 } else { exit 2 }
