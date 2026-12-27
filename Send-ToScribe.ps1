<#
  Send-ToScribe.ps1
  Schickt Dateien per "Send to Kindle"-Mail an den Kindle Scribe.
  Nicht-PDFs (Word, Excel, PowerPoint, Bilder, Text) werden vorher in PDF umgewandelt.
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

# ---------- Dateien prüfen und bei Bedarf in PDF umwandeln ----------
$WordExt  = @(".doc", ".docx", ".docm", ".rtf", ".odt", ".txt", ".htm", ".html", ".xml")
$ExcelExt = @(".xls", ".xlsx", ".xlsm", ".csv", ".ods")
$PptExt   = @(".ppt", ".pptx", ".pptm", ".odp")
$ImgExt   = @(".jpg", ".jpeg", ".png", ".bmp", ".gif", ".tif", ".tiff")
$ConvDir  = Join-Path $env:TEMP "KindleScribe\umgewandelt"
New-Item -ItemType Directory -Force -Path $ConvDir | Out-Null

function Test-IsPdf($path) {
    # echtes PDF: beginnt mit "%PDF-" und endet (vollständig geschrieben) mit "%%EOF"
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

function Release-Com($o) { if ($o) { try { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($o) } catch {} } }

function Convert-Image($src, $dst) {
    # Bild über den eingebauten Drucker "Microsoft Print to PDF" in eine PDF-Seite drucken (ohne Dialog)
    Add-Type -AssemblyName System.Drawing
    $img = [System.Drawing.Image]::FromFile($src)
    try {
        $doc = New-Object System.Drawing.Printing.PrintDocument
        $doc.PrinterSettings.PrinterName  = "Microsoft Print to PDF"
        $doc.PrinterSettings.PrintToFile  = $true
        $doc.PrinterSettings.PrintFileName = $dst
        $doc.DocumentName = [IO.Path]::GetFileNameWithoutExtension($src)
        $doc.DefaultPageSettings.Landscape = ($img.Width -gt $img.Height)
        $doc.PrintController = New-Object System.Drawing.Printing.StandardPrintController
        $doc.add_PrintPage({
            param($s, $e)
            $m = $e.MarginBounds
            $f = [Math]::Min($m.Width / $img.Width, $m.Height / $img.Height)
            $w = [int]($img.Width * $f); $h = [int]($img.Height * $f)
            $e.Graphics.DrawImage($img, $m.X + [int](($m.Width - $w) / 2), $m.Y + [int](($m.Height - $h) / 2), $w, $h)
            $e.HasMorePages = $false
        })
        $doc.Print()
        $doc.Dispose()
    } finally { $img.Dispose() }
    # warten, bis der PDF-Drucker fertig geschrieben hat
    for ($i = 0; $i -lt 60; $i++) { if ((Test-Path $dst) -and (Test-IsPdf $dst)) { return }; Start-Sleep -Milliseconds 500 }
    throw "PDF-Drucker hat keine Datei erzeugt"
}

function Convert-ToPdf($file) {
    $ext = $file.Extension.ToLower()
    $dst = Join-Path $ConvDir ($file.BaseName + ".pdf")
    if (Test-Path $dst) { Remove-Item $dst -Force }
    if ($WordExt -contains $ext) {
        $app = New-Object -ComObject Word.Application; $app.Visible = $false; $app.DisplayAlerts = 0
        try { $d = $app.Documents.Open($file.FullName, $false, $true); $d.ExportAsFixedFormat($dst, 17); $d.Close($false); Release-Com $d }
        finally { $app.Quit(); Release-Com $app }
    } elseif ($ExcelExt -contains $ext) {
        $app = New-Object -ComObject Excel.Application; $app.Visible = $false; $app.DisplayAlerts = $false
        try { $wb = $app.Workbooks.Open($file.FullName, 0, $true); $wb.ExportAsFixedFormat(0, $dst); $wb.Close($false); Release-Com $wb }
        finally { $app.Quit(); Release-Com $app }
    } elseif ($PptExt -contains $ext) {
        $app = New-Object -ComObject PowerPoint.Application
        try { $p = $app.Presentations.Open($file.FullName, -1, 0, 0); $p.SaveAs($dst, 32); $p.Close(); Release-Com $p }
        finally { $app.Quit(); Release-Com $app }
    } elseif ($ImgExt -contains $ext) {
        Convert-Image $file.FullName $dst
    } else {
        throw "Dateityp $ext kann nicht in PDF umgewandelt werden"
    }
    if (-not (Test-IsPdf $dst)) { throw "Umwandlung hat kein gültiges PDF ergeben" }
    return Get-Item $dst
}

$eingang = @($Files | Where-Object { $_ -and (Test-Path -LiteralPath $_ -PathType Leaf) } | ForEach-Object { Get-Item -LiteralPath $_ })
if ($eingang.Count -eq 0) { Log "Keine Dateien übergeben."; exit 1 }

$pdfs = @()
$umgewandelt = @()
foreach ($f in $eingang) {
    if (Test-IsPdf $f.FullName) { $pdfs += $f; continue }
    try {
        $neu = Convert-ToPdf $f
        Log "Umgewandelt in PDF: $($f.Name)"
        $pdfs += $neu; $umgewandelt += $neu
    } catch {
        Log "ABGELEHNT ($($f.Name)): $($_.Exception.Message)"
    }
}
if ($pdfs.Count -eq 0) { exit 1 }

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

# umgewandelte Zwischendateien aufräumen
foreach ($u in $umgewandelt) { Remove-Item -LiteralPath $u.FullName -Force -ErrorAction SilentlyContinue }

# Kurze Windows-Meldung
try {
    Add-Type -AssemblyName System.Windows.Forms
    $n = New-Object System.Windows.Forms.NotifyIcon
    $n.Icon = [System.Drawing.SystemIcons]::Information
    $n.Visible = $true
    $n.ShowBalloonTip(4000, "Kindle Scribe", "$ok von $($eingang.Count) Datei(en) gesendet", "Info")
    Start-Sleep -Seconds 5; $n.Dispose()
} catch {}

if ($ok -eq $eingang.Count) { exit 0 } elseif ($ok -gt 0) { exit 2 } else { exit 1 }
