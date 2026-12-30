// Variables used by Scriptable.
// icon-color: deep-gray; icon-glyph: book-open;
//
// "An Kindle Scribe" – Scriptable-Skript fürs iPhone   (Version siehe VERSION unten, Changelog in CHANGELOG.md)
// - Als Widget: Tippen öffnet die Dateiauswahl (PDFs, Bilder, Textdateien)
// - Im Teilen-Menü (Share Sheet): schickt geteilte Dateien, Fotos, Texte oder PDF-Links
// - Prüft jede Datei: Ist es ein echtes PDF? Wenn nein, wird umgewandelt:
//     Bilder (JPG, PNG, HEIC, GIF …) -> PDF-Seite (DIN A4, Hoch- oder Querformat)
//     Text / Textdateien            -> PDF in DIN A4
//   Word, Excel, Webseiten kann Scriptable nicht umwandeln -> dafür den Kurzbefehl nutzen.
// - Grenzen: max. 50 MB pro Datei, max. 25 Anhänge pro Mail
// - Öffnet eine fertig ausgefüllte Mail an den Scribe – du tippst nur noch "Senden"
//   (Scriptable darf Mails aus Sicherheitsgründen nicht unbemerkt verschicken)
//
// Einstellungen des Skripts -> Share Sheet Inputs: File URLs, Images, Text, URLs einschalten.

const VERSION = "1.3.1";
const KINDLE_ADRESSE = "DEIN-NAME@kindle.com";   // <- deine Send-to-Kindle-Adresse
// Name des Ordner-Lesezeichens in Scriptable (Einstellungen -> File Bookmarks), z. B. auf einen OneDrive-Ordner.
// Gibt es das Lesezeichen, zeigt das Widget direkt die Dateien darin. Sonst öffnet sich die normale Dateiauswahl.
const LESEZEICHEN = "Kindle";
const MAX_BYTES = 50 * 1024 * 1024;
const MAX_ANHAENGE = 25;

const BILD_ENDUNGEN = ["jpg", "jpeg", "png", "heic", "heif", "gif", "bmp", "tif", "tiff", "webp"];
const TEXT_ENDUNGEN = ["txt", "md", "csv", "log"];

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
  const s = w.addText("Tippen → Datei senden");
  s.font = Font.systemFont(11);
  s.textColor = new Color("#C8C8C8");
  const v = w.addText("v" + VERSION);
  v.font = Font.systemFont(8);
  v.textColor = new Color("#8A94A0");
  w.url = URLScheme.forRunningScript();
  Script.setWidget(w);
  Script.complete();
  return;
}

const fm = FileManager.local();
const tmp = fm.joinPath(fm.temporaryDirectory(), "KindleScribe");
if (!fm.fileExists(tmp)) fm.createDirectory(tmp, true);

// ================= PDF-Werkzeuge =================

function istPdf(data) {
  // "%PDF-" als Base64 beginnt mit "JVBERi0"
  return !!data && data.toBase64String().startsWith("JVBERi0");
}

function asciiBytes(s) {
  const b = new Array(s.length);
  for (let i = 0; i < s.length; i++) b[i] = s.charCodeAt(i) & 0xff;
  return b;
}
function anhaengen(ziel, quelle) {
  for (let i = 0; i < quelle.length; i++) ziel.push(quelle[i]);
}

// Text für PDF-Standardschrift (WinAnsi): Umlaute & Sonderzeichen korrekt, Rest als "?"
const WIN_ANSI = { 0x20AC: 0x80, 0x201A: 0x82, 0x201E: 0x84, 0x2026: 0x85, 0x2018: 0x91, 0x2019: 0x92,
  0x201C: 0x93, 0x201D: 0x94, 0x2022: 0x95, 0x2013: 0x96, 0x2014: 0x97, 0x2122: 0x99 };
function pdfString(s) {
  let out = "(";
  for (const ch of s) {
    let c = ch.codePointAt(0);
    if (WIN_ANSI[c]) c = WIN_ANSI[c];
    else if (c > 255 || (c > 126 && c < 160)) c = 63; // "?"
    if (c === 40 || c === 41 || c === 92) out += "\\" + String.fromCharCode(c);
    else if (c < 32 || c > 126) out += "\\" + c.toString(8).padStart(3, "0");
    else out += String.fromCharCode(c);
  }
  return out + ")";
}

// Echte Pixelgröße und Farbkanäle aus dem JPEG lesen (SOF-Marker)
function jpegInfo(b) {
  let i = 2;
  while (i < b.length) {
    if (b[i] !== 0xFF) { i++; continue; }
    const m = b[i + 1];
    if (m >= 0xC0 && m <= 0xCF && m !== 0xC4 && m !== 0xC8 && m !== 0xCC) {
      return { h: (b[i + 5] << 8) | b[i + 6], w: (b[i + 7] << 8) | b[i + 8], comp: b[i + 9] };
    }
    i += 2 + ((b[i + 2] << 8) | b[i + 3]);
  }
  throw new Error("JPEG-Größe nicht lesbar");
}

// Baut ein PDF aus Seiten: { w, h, inhalt: "PDF-Befehle", bild?: { bytes, w, h, comp } }
function baueePdf(seiten) {
  const objekte = {};
  objekte[3] = asciiBytes("<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>");
  let id = 4;
  const seitenIds = [];
  for (const s of seiten) {
    const seiteId = id++, inhaltId = id++, bildId = s.bild ? id++ : null;
    seitenIds.push(seiteId);
    const xobj = bildId ? ` /XObject << /Im1 ${bildId} 0 R >>` : "";
    objekte[seiteId] = asciiBytes(`<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${s.w} ${s.h}] /Resources << /Font << /F1 3 0 R >>${xobj} >> /Contents ${inhaltId} 0 R >>`);
    const inhalt = asciiBytes(s.inhalt);
    const o = asciiBytes(`<< /Length ${inhalt.length} >>\nstream\n`);
    anhaengen(o, inhalt); anhaengen(o, asciiBytes("\nendstream"));
    objekte[inhaltId] = o;
    if (bildId) {
      const cs = s.bild.comp === 1 ? "/DeviceGray" : (s.bild.comp === 4 ? "/DeviceCMYK" : "/DeviceRGB");
      const b = asciiBytes(`<< /Type /XObject /Subtype /Image /Width ${s.bild.w} /Height ${s.bild.h} /ColorSpace ${cs} /BitsPerComponent 8 /Filter /DCTDecode /Length ${s.bild.bytes.length} >>\nstream\n`);
      anhaengen(b, s.bild.bytes); anhaengen(b, asciiBytes("\nendstream"));
      objekte[bildId] = b;
    }
  }
  objekte[1] = asciiBytes("<< /Type /Catalog /Pages 2 0 R >>");
  objekte[2] = asciiBytes(`<< /Type /Pages /Kids [${seitenIds.map(x => x + " 0 R").join(" ")}] /Count ${seitenIds.length} >>`);

  const out = asciiBytes("%PDF-1.4\n%\xE2\xE3\xCF\xD3\n");
  const offsets = [];
  for (let n = 1; n < id; n++) {
    offsets[n] = out.length;
    anhaengen(out, asciiBytes(`${n} 0 obj\n`));
    anhaengen(out, objekte[n]);
    anhaengen(out, asciiBytes("\nendobj\n"));
  }
  const xref = out.length;
  let x = `xref\n0 ${id}\n0000000000 65535 f \n`;
  for (let n = 1; n < id; n++) x += String(offsets[n]).padStart(10, "0") + " 00000 n \n";
  x += `trailer\n<< /Size ${id} /Root 1 0 R >>\nstartxref\n${xref}\n%%EOF\n`;
  anhaengen(out, asciiBytes(x));
  return Data.fromBytes(out);
}

function bildZuPdf(image) {
  const jpg = Data.fromJPEG(image).getBytes();
  const info = jpegInfo(jpg);
  const quer = info.w > info.h;
  const W = quer ? 842 : 595, H = quer ? 595 : 842, rand = 20;
  const f = Math.min((W - 2 * rand) / info.w, (H - 2 * rand) / info.h);
  const bw = info.w * f, bh = info.h * f;
  const x = (W - bw) / 2, y = (H - bh) / 2;
  return baueePdf([{ w: W, h: H, bild: { bytes: jpg, w: info.w, h: info.h, comp: info.comp },
    inhalt: `q ${bw.toFixed(2)} 0 0 ${bh.toFixed(2)} ${x.toFixed(2)} ${y.toFixed(2)} cm /Im1 Do Q` }]);
}

function textZuPdf(text, titel) {
  const ZEICHEN = 85, PRO_SEITE = 52;
  const zeilen = [];
  if (titel) { zeilen.push(titel); zeilen.push(""); }
  for (const absatz of text.replace(/\r/g, "").split("\n")) {
    if (absatz.length === 0) { zeilen.push(""); continue; }
    let rest = absatz;
    while (rest.length > ZEICHEN) {
      let cut = rest.lastIndexOf(" ", ZEICHEN);
      if (cut < ZEICHEN * 0.5) cut = ZEICHEN;
      zeilen.push(rest.slice(0, cut)); rest = rest.slice(cut).replace(/^ /, "");
    }
    zeilen.push(rest);
  }
  const seiten = [];
  for (let i = 0; i < Math.max(zeilen.length, 1); i += PRO_SEITE) {
    const teil = zeilen.slice(i, i + PRO_SEITE);
    let c = "BT /F1 11 Tf 14 TL 50 792 Td\n";
    for (const z of teil) c += pdfString(z) + " Tj T*\n";
    c += "ET";
    seiten.push({ w: 595, h: 842, inhalt: c });
  }
  return baueePdf(seiten);
}

function sicherName(n) {
  return (n || "Dokument").replace(/\.[^.]+$/, "").replace(/[\\/:*?"<>|]/g, "_").slice(0, 80) || "Dokument";
}
function zeitstempel() {
  const d = new Date(), p = v => String(v).padStart(2, "0");
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}_${p(d.getHours())}${p(d.getMinutes())}`;
}
function speichere(data, name) {
  const pfad = fm.joinPath(tmp, sicherName(name) + ".pdf");
  fm.write(pfad, data);
  return pfad;
}


// Zeigt die Dateien aus dem Lesezeichen-Ordner (neueste oben).
// Rückgabe: Liste mit Pfad(en), null (kein Lesezeichen / andere Datei wählen) oder "abbruch".
async function auswahlAusLesezeichen() {
  let ordner;
  try {
    if (!fm.bookmarkExists(LESEZEICHEN)) return null;
    ordner = fm.bookmarkedPath(LESEZEICHEN);
  } catch (e) { return null; }

  let dateien = [];
  try {
    dateien = fm.listContents(ordner)
      .filter(n => !n.startsWith("."))
      .map(n => fm.joinPath(ordner, n))
      .filter(p => !fm.isDirectory(p))
      .map(p => { let d = 0; try { d = fm.modificationDate(p).getTime(); } catch (e) {} return { p, d }; })
      .sort((a, b) => b.d - a.d)
      .slice(0, 15);
  } catch (e) {
    const f = new Alert();
    f.title = "Ordner nicht lesbar";
    f.message = `Das Lesezeichen „${LESEZEICHEN}“ ist nicht erreichbar (${e.message}).\nEs öffnet sich die normale Dateiauswahl.`;
    f.addAction("OK"); await f.presentAlert();
    return null;
  }

  const a = new Alert();
  a.title = "An Kindle Scribe";
  a.message = dateien.length ? `Ordner „${ordner.split("/").pop()}“ – neueste zuerst` : `Ordner „${ordner.split("/").pop()}“ ist leer.`;
  for (const x of dateien) a.addAction(x.p.split("/").pop());
  a.addAction("Andere Datei wählen …");
  a.addCancelAction("Abbrechen");
  const r = await a.presentSheet();
  if (r === -1) return "abbruch";
  if (r >= dateien.length) return null;

  const pfad = dateien[r].p;
  // Datei aus der Cloud laden, falls sie noch nicht auf dem iPhone liegt (iCloud); andere Anbieter laden beim Lesen
  try { const ic = FileManager.iCloud(); if (!ic.isFileDownloaded(pfad)) await ic.downloadFileFromiCloud(pfad); } catch (e) {}
  return [pfad];
}

// ================= Eingaben sammeln =================
const fertig = [];     // Pfade fertiger PDFs
const abgelehnt = [];  // Hinweise
const umgewandelt = [];

async function verarbeiteDatei(pfad) {
  const name = pfad.split("/").pop();
  const endung = (name.split(".").pop() || "").toLowerCase();
  let data;
  try { data = Data.fromFile(pfad); } catch (e) { abgelehnt.push(`${name} – nicht lesbar`); return; }
  if (!data) { abgelehnt.push(`${name} – nicht lesbar`); return; }
  if (istPdf(data)) { fertig.push(pfad); return; }
  try {
    if (BILD_ENDUNGEN.includes(endung)) {
      const img = Image.fromFile(pfad);
      if (!img) throw new Error("Bild nicht lesbar");
      fertig.push(speichere(bildZuPdf(img), name)); umgewandelt.push(name);
    } else if (TEXT_ENDUNGEN.includes(endung)) {
      fertig.push(speichere(textZuPdf(data.toRawString() || "", name), name)); umgewandelt.push(name);
    } else {
      abgelehnt.push(`${name} – kein PDF; Word/Excel/PowerPoint bitte über den Kurzbefehl senden`);
    }
  } catch (e) {
    abgelehnt.push(`${name} – Umwandlung fehlgeschlagen (${e.message})`);
  }
}

const hatEingabe = (args.fileURLs && args.fileURLs.length) || (args.images && args.images.length) ||
                   (args.plainTexts && args.plainTexts.length) || (args.urls && args.urls.length);

if (hatEingabe) {
  for (const u of (args.fileURLs || [])) await verarbeiteDatei(decodeURIComponent(u.replace(/^file:\/\//, "")));

  (args.images || []).forEach((img, i) => {
    try { fertig.push(speichere(bildZuPdf(img), `Foto_${zeitstempel()}_${i + 1}`)); umgewandelt.push(`Foto ${i + 1}`); }
    catch (e) { abgelehnt.push(`Foto ${i + 1} – Umwandlung fehlgeschlagen (${e.message})`); }
  });

  const urls = (args.urls || []);
  for (const url of urls) {
    // Link auf ein PDF? Dann herunterladen und prüfen
    try {
      const data = await new Request(url).load();
      if (istPdf(data)) {
        let name = sicherName(decodeURIComponent(url.split("?")[0].split("/").pop()));
        fertig.push(speichere(data, name));
      } else {
        abgelehnt.push(`${url} – Webseite, kein PDF; bitte über den Kurzbefehl senden (wandelt Webseiten um)`);
      }
    } catch (e) { abgelehnt.push(`${url} – nicht abrufbar`); }
  }

  const texte = (args.plainTexts || []).filter(t => t && t.trim() && !urls.includes(t.trim()));
  if (texte.length) {
    try { fertig.push(speichere(textZuPdf(texte.join("\n\n"), "Notiz " + zeitstempel()), "Notiz_" + zeitstempel())); umgewandelt.push("Text"); }
    catch (e) { abgelehnt.push(`Text – Umwandlung fehlgeschlagen (${e.message})`); }
  }
} else if (config.runsInActionExtension) {
  // Über "Teilen" gestartet, aber nichts übergeben -> Einstellung fehlt
  const h = new Alert();
  h.title = "Nichts empfangen";
  h.message = "Das Foto bzw. die Datei ist nicht beim Skript angekommen.\n\nIn Scriptable: Skript öffnen → unten links Einstellungen (Schieberegler) → „Share Sheet Inputs“ → Images, File URLs, Text und URLs einschalten.\n\nAn Kindle Scribe v" + VERSION;
  h.addAction("OK");
  await h.presentAlert();
  Script.complete();
  return;
} else {
  let pfade = [];
  const ausOrdner = await auswahlAusLesezeichen();
  if (ausOrdner === "abbruch") { Script.complete(); return; }
  if (ausOrdner) {
    pfade = ausOrdner;
  } else {
  // Keine Typ-Vorgabe: iOS meldete sonst "The UTI of the file is not supported".
  // Die Prüfung (PDF? umwandelbar?) übernimmt das Skript selbst.
  try { pfade = await DocumentPicker.open(); }
  catch (e) {
    try { pfade = [await DocumentPicker.openFile()]; }
    catch (e2) { Script.complete(); return; }
  }
  }
  for (const p of pfade) await verarbeiteDatei(p);
}

// ================= Größe & Anzahl prüfen =================
const versand = [];
for (const p of fertig) {
  const bytes = fm.fileSize(p) * 1024; // fileSize liefert KB
  if (bytes > MAX_BYTES) abgelehnt.push(`${p.split("/").pop()} – größer als 50 MB`);
  else versand.push(p);
}
if (versand.length > MAX_ANHAENGE) {
  abgelehnt.push(`${versand.length - MAX_ANHAENGE} Datei(en) über dem Limit von ${MAX_ANHAENGE} pro Mail`);
  versand.length = MAX_ANHAENGE;
}

if (abgelehnt.length > 0) {
  const a = new Alert();
  a.title = versand.length ? "Nicht alles wird gesendet" : "Nichts zu senden";
  a.message = abgelehnt.join("\n\n") + `\n\nAn Kindle Scribe v${VERSION}`;
  a.addAction(versand.length ? "Rest senden" : "OK");
  if (versand.length) a.addCancelAction("Abbrechen");
  const r = await a.presentAlert();
  if (!versand.length || r === -1) { Script.complete(); return; }
}

// ================= Mail =================
const mail = new Mail();
mail.toRecipients = [KINDLE_ADRESSE];
// Betreff bewusst NICHT "convert" – sonst wird das PDF umgewandelt und ist nicht mehr direkt beschreibbar
mail.subject = versand.length === 1 ? versand[0].split("/").pop().replace(/\.pdf$/i, "") : `${versand.length} Dokumente`;
mail.body = (umgewandelt.length ? `In PDF umgewandelt: ${umgewandelt.join(", ")}\n\n` : "") + `An Kindle Scribe v${VERSION}`;
for (const p of versand) mail.addFileAttachment(p);

await mail.send();   // öffnet die fertige Mail – nur noch "Senden" tippen

// Zwischendateien aufräumen
try { for (const f of fm.listContents(tmp)) fm.remove(fm.joinPath(tmp, f)); } catch (e) {}
Script.complete();
