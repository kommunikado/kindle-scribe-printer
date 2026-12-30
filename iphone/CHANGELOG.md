# Changelog – „An Kindle Scribe“ (Scriptable, iPhone)

Alle Änderungen am Scriptable-Skript, neueste oben. Versionen nach dem Schema Haupt.Neben.Fehlerbehebung.

## [1.3.1] – 30.12.2026
### Behoben
- Beim Start über „Teilen“ ohne übergebene Datei (z. B. weil „Share Sheet Inputs“ nicht eingeschaltet ist) öffnete sich die iCloud-Auswahl. Jetzt erscheint stattdessen ein Hinweis, welche Einstellung fehlt.

## [1.3.0] – 30.12.2026
### Neu
- Ordner-Lesezeichen: Gibt es in Scriptable unter Einstellungen → File Bookmarks ein Lesezeichen namens „Kindle“ (z. B. auf einen OneDrive-Ordner), zeigt das Widget beim Antippen direkt die Dateien darin, die neuesten oben (bis zu 15). „Andere Datei wählen …“ öffnet weiterhin die normale Dateiauswahl.
- Fehlt das Lesezeichen oder ist der Ordner nicht erreichbar, öffnet sich wie bisher die normale Dateiauswahl (mit Hinweis).

## [1.2.0] – 30.12.2026
### Behoben
- Dateiauswahl übers Widget brach mit „The UTI of the file is not supported“ ab. Die Auswahl lässt jetzt alle Dateien zu; ob eine Datei ein PDF ist oder umgewandelt werden kann, prüft das Skript selbst.

### Neu
- Versionsnummer wird unten im Widget, im Hinweisfenster und am Ende der Mail angezeigt.
- Dieses Changelog.

## [1.1.0] – 27.12.2026
### Neu
- Jede Datei wird geprüft: Ist es ein echtes PDF? Wenn nein, wird umgewandelt:
  - Bilder und Fotos (JPG, PNG, HEIC, GIF, BMP, TIFF, WebP) → PDF-Seite in DIN A4, Querformat-Bilder auf Querformat-Seite
  - Texte und Textdateien (TXT, MD, CSV) → PDF in DIN A4, Umlaute, €-Zeichen und Anführungszeichen korrekt
  - Links auf PDFs werden heruntergeladen und geprüft
  - Word, Excel und Webseiten: Hinweis, dafür den Kurzbefehl zu nutzen
- Teilen-Menü nimmt jetzt Dateien, Fotos, Text und Links an.
- Mailtext nennt die umgewandelten Dateien.

### Geändert
- Widget-Text „Tippen → Datei senden“ statt „PDF senden“.
- Zwischendateien werden nach dem Versand gelöscht.

## [1.0.0] – 20.12.2026
### Neu
- Erste Version: Widget öffnet die PDF-Auswahl, Teilen-Menü nimmt PDFs an.
- Prüfung auf echtes PDF, höchstens 50 MB pro Datei, höchstens 25 Anhänge pro Mail.
- Öffnet eine fertig ausgefüllte Mail an die Send-to-Kindle-Adresse; Betreff nie „convert“, damit das PDF beschreibbar bleibt.
