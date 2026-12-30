# Kindle Scribe Printer for Windows

Print from any Windows app straight to your **Kindle Scribe** – or right-click any PDF and send it.
Uses Amazon's *Send to Kindle* e-mail service, so PDFs arrive **annotatable** (you can write directly on the page).

![Print from any app to your Kindle Scribe, PDF is checked and sent, then you write on it](docs/demo.gif)

*Deutsche Anleitung weiter unten.*

## Features

- **Virtual printer "Kindle Scribe"** in every print dialog (based on the built-in *Microsoft Print to PDF* driver – no third-party drivers)
- **PDF check** before sending: only complete, valid PDFs (`%PDF-` header + `%%EOF`) are sent; everything else goes to a `rejected` folder
- **Right-click → Send to → Kindle Scribe** for existing PDFs (original file, best quality) – Word, Excel, PowerPoint, images and text files are **converted to PDF automatically**
- **Hot folder** "Kindle Scribe" in Documents – drop a PDF in, it gets sent
- Sends via **classic Outlook** (no password stored) or **SMTP** (credential stored encrypted with DPAPI)
- Subject is deliberately **not** `convert`, so PDFs stay in original layout
- Files over 50 MB (e-mail limit) are skipped and logged

## Requirements

- Windows 10/11, PowerShell 5.1
- *Microsoft Print to PDF* enabled (Windows Features)
- Classic Outlook **or** an SMTP account
- Your sender address on Amazon's *Approved Personal Document E-mail List*

## Installation

1. Open `Send-ToScribe.ps1` and set `$KindleAddress` and `$SenderAddress` (and `$Method`).
2. Right-click `Install-ScribePrinter.ps1` → **Run as administrator** (creates the printer).
3. Right-click `Install-ScribeTools.ps1` → **Run with PowerShell** (Send-to menu + background watcher at logon).

If scripts are blocked: `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`

## How it works

The printer uses a local *file port* (`C:\ProgramData\KindleScribe\druckauftrag.pdf`), so printing writes the PDF without a save dialog.
`Watch-ScribeFolder.ps1` runs at logon (started invisibly via `Start-unsichtbar.vbs`, so no console window flashes), picks up the file (named after the print job's document name), validates it, sends it via `Send-ToScribe.ps1` and archives it.

Log: `%APPDATA%\KindleScribe\send.log`

## iPhone

Two simple iOS Shortcuts (recommended) and an optional [Scriptable](https://scriptable.app) widget are in [`iphone/`](iphone/) (instructions in German): one for photos, mails and documents, one for links shared from Edge, Chrome & co.

## Changelog

See [`CHANGELOG.md`](CHANGELOG.md).

## Uninstall

```powershell
Remove-Printer -Name "Kindle Scribe"
Remove-PrinterPort -Name "C:\ProgramData\KindleScribe\druckauftrag.pdf"
Unregister-ScheduledTask -TaskName "Kindle Scribe Hot-Folder" -Confirm:$false
Remove-Item "$([Environment]::GetFolderPath('SendTo'))\Kindle Scribe.lnk"
Remove-Item "$env:LOCALAPPDATA\KindleScribe" -Recurse
```

---

## Deutsch

Drucker **„Kindle Scribe“** für Windows: aus jedem Programm drucken, das PDF wird geprüft und per *Send to Kindle* an den Scribe geschickt – handschriftlich bearbeitbar.

**Einrichtung**

1. In `Send-ToScribe.ps1` Kindle-Adresse (`…@kindle.com`) und Absender eintragen. Der Absender muss bei Amazon unter *Inhalte und Geräte → Einstellungen → Genehmigte E-Mail-Liste für persönliche Dokumente* stehen.
2. `Install-ScribePrinter.ps1` **als Administrator** ausführen.
3. `Install-ScribeTools.ps1` normal ausführen.

**Nutzung**

- Drucken → Drucker „Kindle Scribe“
- Vorhandene PDFs: Rechtsklick → Senden an → Kindle Scribe
- Oder Datei in den Ordner „Kindle Scribe“ in Dokumente legen

Word-, Excel-, PowerPoint-Dateien, Bilder und Textdateien werden automatisch in PDF umgewandelt (Office muss installiert sein).

Nicht umwandelbare Dateien landen in `Dokumente\Kindle Scribe\abgelehnt`, gesendete Dateien in `…\gesendet`.

## License

MIT
