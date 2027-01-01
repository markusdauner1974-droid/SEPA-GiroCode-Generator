# AGENTS.md

Arbeitsanweisung für KI-Werkzeuge (Antigravity, Claude Code, Codex, Hermes-Profile) und für Menschen.
Diese Datei ist die einzige Regelquelle des Projekts — es gibt bewusst **kein** `CLAUDE.md`,
`.cursor/rules` oder `GEMINI.md` daneben.

---

## Startpunkt — vor dem ersten Schritt

1. Verlauf lesen, nicht raten:

   ```sh
   git log --oneline -15
   git log -3 --stat
   ```

2. Die letzten drei Pull Requests ansehen (`README` dieser Liste, PR-Beschreibungen):

   ```sh
   # ohne gh: per API, Token in ~/.hermes/.env
   ```

3. Erst dann planen. Was im Verlauf und in den PRs nicht steht, wird **erfragt**, nicht angenommen.

Der Grund: an diesem Projekt arbeiten wechselnde Werkzeuge. Das Repository ist das gemeinsame
Gedächtnis, nicht die Konfiguration eines einzelnen Assistenten.

---

## Was das Projekt ist

Linux-Desktopanwendung: Rechnung (PDF, JPG, PNG) einlesen, Zahlungsdaten prüfen, GiroCode anzeigen.
Oberfläche in Qt 6 Widgets (`plasma/`), Kern in Rust (`src/`), Verpackung als Flatpak.
Verarbeitung ausschließlich lokal. Die Anwendung überweist nichts — sie erzeugt nur den Code.

## Regeln für jede Änderung

- **Beweis statt Behauptung.** Jeder Befund nennt Befehl und Ausgabe. Ein Bericht ohne Messung zählt nicht.
  „Fertig" heißt: ausgeführt und geprüft.
- **Nur ändern, was gefragt ist.** Keine Umbenennungen, Formatierungen oder „Verbesserungen" nebenbei.
- **Sichtbare Texte deutsch.** Bezeichner, Kommentare, Commit- und PR-Texte englisch. Keine Emojis.
- **Versionen stehen an genau einer Stelle im Projekt.** Was daraus abgeleitet wird (Dialog, Manifest,
  Hilfe-Seite), liest sie von dort — niemals eintippen.
- **Neue Abhängigkeiten nur mit Begründung** im PR.
- **Keine Zugangsdaten ausgeben**, auch nicht gekürzt. Für GitHub existiert `GITHUB_TOKEN` in
  `~/.hermes/.env`; `gh` ist auf diesem Rechner nicht installiert.
- **Nichts installieren, was Root-Rechte braucht.** Den Befehl nennen, den Menschen entscheiden lassen.
- **Bei Unsicherheit fragen** statt eine plausible Annahme als Tatsache zu verkaufen.

## Besonderheiten dieses Projekts

**Version:** nur in `Cargo.toml`. `CMakeLists.txt` liest sie aus dem `[package]`-Abschnitt, prüft die
Form und reicht sie als `GIRO_VERSION` an Programm und Test weiter. `Cargo.toml` ist als
`CMAKE_CONFIGURE_DEPENDS` registriert — Änderungen lösen eine Neukonfiguration aus.

**Bauen und testen** (`cargo` liegt in `~/.cargo/bin`, in einer Nicht-Login-Shell nicht im PATH):

```sh
export PATH="$HOME/.cargo/bin:$PATH"
cargo test                                    # Rust-Kern
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build
ctest --test-dir build --output-on-failure    # Oberfläche, inkl. Drag-and-Drop
```

**Keine Netzverbindung zur Laufzeit**, keine Telemetrie, keine externen Aufrufe.

**Grenze der Anwendung:** Die IBAN-Prüfsumme bestätigt nur die formale Gültigkeit. Diese Aussage steht
in Oberfläche und README und wird nicht abgeschwächt.

## Änderungen einreichen

- Eigener Branch, **Entwurfs-PR** gegen `main`. Kein Merge, kein Push auf `main` (`main` ist geschützt:
  PR-Pflicht, Check `build`).
- Der PR nennt Ziel, Änderung und Prüfnachweis. Review-Befunde werden am Code nachgeprüft, bevor sie
  übernommen oder verworfen werden — eine Bot-Meinung ist ein Befund, kein Urteil.
- Fertig ist der PR erst mit grünem `build`.

## Eine Fassung veröffentlichen

1. Version in `Cargo.toml` erhöhen, PR, Merge.
2. CI-Lauf zu `main` abwarten; das Artefakt `SEPA-GiroCode-Generator-Plasma` enthält das Bundle.
3. Release anlegen, Bundle als Asset anhängen.
4. **SHA-256 aus der heruntergeladenen Datei** berechnen und in die Release-Notizen schreiben.
5. `README.md`: Download-Link auf den **Tag** festlegen (nicht `releases/latest`) und Prüfsumme
   ersetzen — im selben Durchgang, sonst zeigt die Startseite auf eine alte Datei.
6. Leere Vorab-Releases ohne Datei entfernen; der Git-Tag bleibt.

## Wie dieses Projekt entstanden ist

Idee und Konzept: Markus Dauner. Programmierung mit Unterstützung von KI-Assistenten
(OpenAI ChatGPT, Hermes Agent). Die Anwendung steht unter der GNU GPL v3; frühere MIT-Hinweise in
`LICENSE-MIT`, Tesseract und die Sprachmodelle unter Apache 2.0.
