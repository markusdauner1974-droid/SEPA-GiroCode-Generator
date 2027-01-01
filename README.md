<p align="center">
  <img src="packaging/io.github.markusdauner1974_droid.SepaGiroCodeGenerator.png" width="168" alt="Symbol der Anwendung: QR-Code mit gelbem Kreis und G€">
</p>

<h1 align="center">SEPA-GiroCode-Generator</h1>

<p align="center">
  <strong>Aus einer Rechnung wird ein scanbarer GiroCode.</strong><br>
  Rechnung ins Fenster ziehen, erkannte Zahlungsdaten mit dem Original vergleichen,
  Code mit der Banking-App scannen.<br>
  Alles läuft auf dem eigenen Rechner — keine Anmeldung, kein Konto, keine Cloud.
</p>

<p align="center">
<!-- release-badge:begin -->
  <a href="https://github.com/markusdauner1974-droid/SEPA-GiroCode-Generator/releases/download/v0.1.0-alpha.3/SEPA-GiroCode-Generator-Plasma.flatpak"><strong>Flatpak herunterladen</strong></a>
  <sub>v0.1.0-alpha.3</sub>
<!-- release-badge:end -->
  ·
  <a href="https://github.com/markusdauner1974-droid/SEPA-GiroCode-Generator/releases">Alle Versionen</a>
  ·
  <a href="#selbst-bauen">Selbst bauen</a>
</p>

<p align="center">
  Linux-Desktopanwendung · GiroCode nach EPC-Standard · Euro-Überweisungen
</p>

---

## Was es macht

- Öffnet **PDF, JPG und PNG** — Rechnung aus dem Dateimanager ziehen, aus dem Mail-Programm ziehen oder über *Datei → Öffnen* auswählen.
- Erkennt **Empfänger, IBAN, BIC, Betrag und Verwendungszweck** aus beschrifteten Zahlungsfeldern und einfachen zweispaltigen Briefköpfen. Was fehlt, tippst du selbst ein.
- Zeigt den **GiroCode** direkt unter den Eingabefeldern. Änderst du eine Zahlungsangabe, verschwindet die alte Vorschau — du scannst nie einen veralteten Code.
- Bei Fotos und Scans übernimmt **Tesseract** die Texterkennung, lokal und ohne Netz.
- Markiere Text auf der Rechnung mit gedrückter linker Maustaste; **Strg+C** oder *Auswahl kopieren* legt ihn in die Zwischenablage (`Datei → PDF-Text per OCR neu erkennen`, wenn die Textebene fehlt).

## So benutzt du es

1. Rechnung ins Fenster ziehen. Die erkannten Felder erscheinen rechts, die Rechnung links.
2. **Vergleichen.** Empfänger, IBAN, Betrag und Verwendungszweck gegen das Original prüfen, Abweichungen korrigieren.
3. GiroCode mit der Banking-App scannen und die Überweisung dort bestätigen.

<!-- release:begin -->
## Installieren

**[SEPA-GiroCode-Generator-Plasma.flatpak](https://github.com/markusdauner1974-droid/SEPA-GiroCode-Generator/releases/download/v0.1.0-alpha.3/SEPA-GiroCode-Generator-Plasma.flatpak)** (9,34 MB, Fassung `v0.1.0-alpha.3`) — die Fassung bringt alle Bibliotheken und beide OCR-Sprachmodelle mit, du brauchst sonst nichts zu installieren.

Laden, Prüfsumme vergleichen, installieren:

```sh
curl -LO https://github.com/markusdauner1974-droid/SEPA-GiroCode-Generator/releases/download/v0.1.0-alpha.3/SEPA-GiroCode-Generator-Plasma.flatpak

echo "ae6509a0076351f8969bf5d3cf666ac962f22d0ab570858d5c8b883667beec93  SEPA-GiroCode-Generator-Plasma.flatpak" | sha256sum -c -

flatpak install --user SEPA-GiroCode-Generator-Plasma.flatpak
flatpak run io.github.markusdauner1974_droid.SepaGiroCodeGenerator
```

Die Prüfsumme stammt aus genau dieser Datei: Sie wurde aus dem Release heruntergeladen und mit dem von der CI gebauten Bundle Byte für Byte verglichen. Sie steht auch in den Release-Notizen. Lädt jemand die Datei erneut und ändert sich ein einziges Byte, bricht `sha256sum -c -` ab, bevor irgendetwas installiert wird.

**Neuere Fassungen** liegen unter **[Releases](https://github.com/markusdauner1974-droid/SEPA-GiroCode-Generator/releases)** — dort steht zu jeder Fassung die eigene Prüfsumme. Die Adresse hier ist bewusst auf `v0.1.0-alpha.3` festgelegt und nicht auf „latest", damit sich die Datei hinter dem Link nicht unbemerkt austauschen lässt.

Der Flatpak-Quelltext (Manifest, App-ID, Berechtigungen) steht in `io.github.markusdauner1974_droid.SepaGiroCodeGenerator.yml` — damit lässt sich das Bundle auch selbst bauen.

Im Flatpak öffnet der Dateidialog über das Desktop-Portal. Ziehen aus **Dokumente**, **Downloads** und **Bilder** funktioniert direkt; Dateien aus anderen Ordnern über *Datei → Öffnen*.
<!-- release:end -->

## Selbst bauen

Benötigt: stabile Rust-Toolchain mit Cargo, C++-Compiler, CMake, Ninja und die Entwicklungspakete von **Qt 6 Widgets**, **Qt 6 Concurrent**, **Poppler-GLib**, **Cairo** und **Tesseract** (auf Ubuntu beispielsweise `libpoppler-glib-dev` und `libtesseract-dev`).

```sh
cargo test
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build
ctest --test-dir build --output-on-failure
./build/rechnung-zu-girocode
```

Beim nativen Start lässt sich der Ordner der Sprachmodelle mit `SEPA_GIROCODE_TESSDATA` festlegen.

## Was es bewusst nicht macht

- **Es überweist nichts.** Die App erzeugt nur den Code; die Überweisung gibst du in deiner Banking-App frei.
- **Die IBAN-Prüfsumme bestätigt nur die formale Gültigkeit** — nicht, ob die IBAN zu diesem Empfänger gehört.
- **Es liest keine beliebigen Layouts.** Erkannt werden beschriftete Zahlungsfelder und einfache zweispaltige Briefköpfe; bei ungewöhnlichen Rechnungen bleibt Handarbeit.
- **Es sendet nichts.** Kein Konto, keine Telemetrie, keine Netzverbindung.

Prüfe Empfänger, Betrag und Verwendungszweck immer selbst, bevor du scannst.

## Technik

| Baustein | Rolle |
|---|---|
| Rust | Kern: PDF-Auslesen, Feldzuordnung, IBAN-Prüfung, GiroCode-Erzeugung (`qrcode`), Texterkennung |
| Qt 6 Widgets + Concurrent | Oberfläche (Plasma), Nebenläufigkeit beim Lesen |
| Poppler | Textebene und Seitenbild aus PDF |
| Tesseract + Leptonica | OCR für Fotos und Scans |
| CMake + Ninja | Build der Oberfläche, Tests über `ctest` |

## Entwicklung und Tests

```sh
cargo test                              # Rust-Kern, inkl. Testrechnungen unter tests/invoices
ctest --test-dir build --output-on-failure   # Qt-Oberfläche, inkl. Drag-and-Drop-Tests
```

Ein Push auf `main` läuft in der GitHub-Actions-Pipeline (`.github/workflows/linux.yml`): `cargo test`, Build, `ctest` und ein Flatpak-Build. `main` ist geschützt — Änderungen kommen als Pull Request.

## Lizenz und Drittanbieter

Die Anwendung steht unter der **GNU GPL v3**. Frühere MIT-Hinweise sind in `LICENSE-MIT` dokumentiert. Tesseract und die mitgelieferten Sprachmodelle stehen unter **Apache 2.0**.

Unter **Hilfe → Open-Source-Lizenzen** findest du eine Übersicht und alle mitgelieferten Lizenztexte. Beim Bau entsteht aus `cargo metadata` ein Verzeichnis der aufgelösten Rust-Pakete mit Lizenzangaben; es kann Bau- und optionale Abhängigkeiten enthalten, fehlende Lizenztexte sind ausdrücklich gekennzeichnet. Die separat installierte KDE-Flatpak-Laufzeit hat eigene Lizenz- und Drittanbieterhinweise und ist in diesem Verzeichnis nicht vollständig inventorisiert. Die Übersicht ersetzt keine Prüfung der Lizenzbedingungen einer konkreten Veröffentlichung.

## Stand

Vorabfassung (Alpha): Praxistests unter Plasma und GNOME sowie ein Test mit einer echten Banking-App stehen noch aus. Welche Fassung aktuell ist, steht unter **[Releases](https://github.com/markusdauner1974-droid/SEPA-GiroCode-Generator/releases)**. Rückmeldungen gern als Issue.
