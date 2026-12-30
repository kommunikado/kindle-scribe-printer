# iPhone: Dateien an den Kindle Scribe

Voraussetzung: Deine Absenderadresse steht bei Amazon unter *Inhalte und Geräte → Einstellungen → Genehmigte E-Mail-Liste für persönliche Dokumente*.
Betreff nie `convert` – sonst wird das PDF umgewandelt und ist auf dem Scribe nicht mehr direkt beschreibbar.

## Empfohlen: zwei Kurzbefehle (App „Kurzbefehle“)

Beide senden ohne Nachfrage und brauchen keine Zusatz-App.

### 1. „An Kindle Scribe“ – Fotos, Mails, Dokumente, PDFs

1. Neuer Kurzbefehl, Name „An Kindle Scribe“. Über **(i)** → **„Im Share-Sheet anzeigen“** einschalten. Eingabe: Bilder, PDFs, Dateien, Safari-Webseiten, Text (Standard „Bilder und 18 weitere“ passt).
2. Aktion **„PDF erstellen“** – Eingabe: Kurzbefehleingabe.
3. Aktion **„E-Mail senden“** – Inhalt: PDF, Empfänger: `DEIN-NAME@kindle.com`.
   Über **›** aufklappen: **Absender** = deine freigegebene Adresse, **„Verfassen-Fenster zeigen“ aus**.

### 2. „Link an Scribe“ – Links aus Edge, Chrome, WhatsApp & Co.

Viele Apps teilen nur den Link, nicht die Seite. „PDF erstellen“ allein scheitert dann (Fehler `WFURLContentItem`).

1. Neuer Kurzbefehl, Name „Link an Scribe“. **„Im Share-Sheet anzeigen“** ein, Eingabe: **URLs und Safari-Webseiten**.
   Optional: *Wenn es keine Eingabe gibt* → **„Zwischenablage abrufen“** (dann reicht: Link kopieren, Kurzbefehl starten).
2. **„Artikel mit Safari Reader abrufen“** – Eingabe: Kurzbefehleingabe.
3. **„PDF erstellen“** – Eingabe: Artikel.
4. **„E-Mail senden“** – wie oben.

Der Safari Reader holt nur den eigentlichen Artikel (ohne Werbung, Menüs, Cookie-Banner) – liest sich auf dem Scribe deutlich besser. Bei Seiten ohne Artikel (Startseiten, Shops) kann er scheitern; dann Safari-Tipp unten nutzen.

### Tipps

- **Mail als PDF:** Mail öffnen → Antworten-Pfeil (Apple Mail) bzw. **…** (Outlook) → **Drucken** → in der Vorschau oben **Teilen** → „An Kindle Scribe“. Funktioniert in fast jeder App mit Druckfunktion.
- **Webseite aus Safari als komplette Seite:** Teilen → oben **„Optionen“** → **PDF** → „An Kindle Scribe“.
- **PDF-Anhang:** Anhang antippen → Teilen → „An Kindle Scribe“.

## Alternative: Scriptable-Skript mit Widget

Datei: [`An Kindle Scribe.js`](An%20Kindle%20Scribe.js) · Changelog: [`CHANGELOG.md`](CHANGELOG.md)

Bietet ein Home-Bildschirm-Widget (Dateiauswahl bzw. Liste eines Ordner-Lesezeichens „Kindle“) und wandelt Bilder und Text selbst in PDF um.

> **Bekanntes Problem:** Beim Teilen von Fotos aus der Fotos-App meldet Scriptable auf manchen iPhones *„The UTI of the file is not supported“* – noch bevor das Skript startet; unabhängig von den Share-Sheet-Einstellungen. Für Fotos daher die Kurzbefehle nutzen.

Einrichtung: Skript in *iCloud Drive → Scriptable* legen, `KINDLE_ADRESSE` eintragen, unter *Share Sheet Inputs* File URLs, Images, Text und URLs einschalten. Optional in Scriptable unter *Einstellungen → File Bookmarks* ein Lesezeichen „Kindle“ auf einen Ordner (z. B. OneDrive) anlegen.
