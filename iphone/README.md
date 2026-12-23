# iPhone: PDFs an den Kindle Scribe

Zwei Varianten – beide nutzen *Send to Kindle* per E-Mail, die PDFs bleiben auf dem Scribe beschreibbar.
Voraussetzung: Deine Absenderadresse steht bei Amazon unter *Inhalte und Geräte → Einstellungen → Genehmigte E-Mail-Liste für persönliche Dokumente*.

## Variante A: Kurzbefehl (sendet ohne Nachfrage)

In der App **Kurzbefehle** einen neuen Kurzbefehl „An Kindle Scribe“ anlegen:

1. **Details (i)** → „Im Share-Sheet anzeigen“ einschalten.
2. **Empfange** PDFs, Safari-Webseiten, Bilder, Dateien, Rich-Text aus dem Share-Sheet.
   *Wenn keine Eingabe:* „Datei anfordern“ (dann funktioniert auch das Kurzbefehle-Widget auf dem Home-Bildschirm).
3. **Wenn** *Kurzbefehleingabe → Typ* **ist** *PDF*
   - Variable „Datei“ = Kurzbefehleingabe
   **Sonst**
   - *PDF erstellen* aus Kurzbefehleingabe
   - Variable „Datei“ = PDF
   **Ende Wenn**
4. **E-Mail senden** an `DEIN-NAME@kindle.com`, Betreff = *Datei → Name*, Nachricht = *Datei*, „Verfassen-Fenster zeigen“ **aus**.
   Betreff nie `convert` – sonst wird das PDF umgewandelt.
5. **Mitteilung zeigen**: „An Kindle Scribe gesendet“.

Hinweis: „E-Mail senden“ nutzt das **Standard-Mailkonto** der iPhone-Mail-App – das muss die bei Amazon freigegebene Adresse sein.

## Variante B: Scriptable-Skript mit Widget

Datei: [`An Kindle Scribe.js`](An%20Kindle%20Scribe.js)

1. In [Scriptable](https://scriptable.app) ein neues Skript anlegen und den Inhalt einfügen (oder die Datei nach *iCloud Drive → Scriptable* legen).
2. `KINDLE_ADRESSE` oben eintragen.
3. Skript-Einstellungen → **Share Sheet Inputs → File URLs** einschalten.
4. Optional: kleines Scriptable-Widget auf den Home-Bildschirm, Skript „An Kindle Scribe“ wählen.

Funktionen:
- Widget antippen → PDF-Auswahl (Mehrfachauswahl)
- Teilen → Scriptable → schickt die geteilten PDFs
- Prüft vorher: echtes PDF (`%PDF-`-Header), max. 50 MB, max. 25 Anhänge

Einschränkung: Scriptable darf Mails nicht still versenden – die Mail öffnet sich fertig ausgefüllt, du tippst nur „Senden“.
