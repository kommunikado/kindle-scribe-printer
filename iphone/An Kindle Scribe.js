// Variables used by Scriptable.
// icon-color: deep-gray; icon-glyph: book-open;
//
// "An Kindle Scribe" – Scriptable-Skript fürs iPhone
// - Als Widget: Tippen öffnet die PDF-Auswahl
// - Im Teilen-Menü (Share Sheet): schickt die geteilten PDFs
// - Prüft vor dem Senden, ob es wirklich PDFs sind (%PDF-Header) und ob sie unter 50 MB liegen
// - Öffnet eine fertig ausgefüllte Mail an den Scribe – du tippst nur noch "Senden"
//   (Scriptable darf Mails aus Sicherheitsgründen nicht unbemerkt verschicken)

const KINDLE_ADRESSE = "DEIN-NAME@kindle.com";   // <- deine Send-to-Kindle-Adresse
const MAX_BYTES = 50 * 1024 * 1024;   // Limit von Send to Kindle per Mail
const MAX_ANHAENGE = 25;              // Limit pro Mail

// ---------- Widget ----------
if (config.runsInWidget) {
  const w = new ListWidget();
  const g = new LinearGradient();
  g.colors = [new Color("#232F3E"), new Color("#37475A")];
  g.locations = [0, 1];
  w.backgroundGradient = g;
  w.setPadding(14, 14, 14, 14);

  const icon = w.addImage(SFSymbol.named("book.pages").image);
  icon.imageSize = new Size(28, 28);
  icon.tintColor = new Color("#FF9900");
  w.addSpacer();

  const t = w.addText("Kindle Scribe");
  t.font = Font.boldSystemFont(15);
  t.textColor = Color.white();

  const s = w.addText("Tippen → PDF senden");
  s.font = Font.systemFont(11);
  s.textColor = new Color("#C8C8C8");

  // Tippen startet dieses Skript in der App
  w.url = URLScheme.forRunningScript();
  Script.setWidget(w);
  Script.complete();
  return;
}

// ---------- Dateien holen ----------
let pfade = [];
if (args.fileURLs && args.fileURLs.length > 0) {
  // aus dem Teilen-Menü
  pfade = args.fileURLs.map(u => decodeURIComponent(u.replace(/^file:\/\//, "")));
} else {
  // aus Widget oder App: Dateiauswahl (nur PDFs)
  try {
    pfade = await DocumentPicker.open(["com.adobe.pdf"], true);
  } catch (e) {
    return; // abgebrochen
  }
}

// ---------- Prüfen ----------
const fm = FileManager.local();
const ok = [];
const abgelehnt = [];

for (const p of pfade) {
  const name = p.split("/").pop();
  try {
    const data = Data.fromFile(p);
    // "%PDF-" als Base64 beginnt immer mit "JVBERi0"
    const istPdf = data && data.toBase64String().startsWith("JVBERi0");
    const bytes = fm.fileSize(p) * 1024; // fileSize liefert KB
    if (!istPdf) abgelehnt.push(`${name} – kein PDF`);
    else if (bytes > MAX_BYTES) abgelehnt.push(`${name} – größer als 50 MB`);
    else ok.push(p);
  } catch (e) {
    abgelehnt.push(`${name} – nicht lesbar`);
  }
}

if (ok.length > MAX_ANHAENGE) {
  abgelehnt.push(`${ok.length - MAX_ANHAENGE} Datei(en) über dem Limit von ${MAX_ANHAENGE} pro Mail`);
  ok.length = MAX_ANHAENGE;
}

if (abgelehnt.length > 0) {
  const a = new Alert();
  a.title = ok.length ? "Nicht alles wird gesendet" : "Nichts zu senden";
  a.message = abgelehnt.join("\n");
  a.addAction(ok.length ? "Rest senden" : "OK");
  if (ok.length) a.addCancelAction("Abbrechen");
  const r = await a.presentAlert();
  if (!ok.length || r === -1) { Script.complete(); return; }
}

// ---------- Mail ----------
const mail = new Mail();
mail.toRecipients = [KINDLE_ADRESSE];
// Betreff bewusst NICHT "convert" – sonst wird das PDF umgewandelt und ist nicht mehr direkt beschreibbar
mail.subject = ok.length === 1 ? ok[0].split("/").pop().replace(/\.pdf$/i, "") : `${ok.length} PDFs`;
mail.body = " ";
for (const p of ok) mail.addFileAttachment(p);

await mail.send();   // öffnet die fertige Mail – nur noch "Senden" tippen
Script.complete();
