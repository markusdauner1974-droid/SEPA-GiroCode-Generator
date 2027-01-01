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

Zwei Stufen, beide ohne Handarbeit. Freigegeben von Markus ("da müssen wir das machen, was zu dem
zweiteiligen Weg passt").

**Stufe 1 — Testfassung, automatisch.** Jeder grüne Merge auf `main` löst
`.github/workflows/vorabfassung.yml` aus. Der Lauf baut das Flatpak-Bundle und ersetzt die Datei im
Release mit dem festen Tag `vorabfassung` (Titel „Vorabfassung (automatisch)", als Vorabfassung
markiert). Der Download-Link bleibt dadurch unverändert:

```
https://github.com/markusdauner1974-droid/SEPA-GiroCode-Generator/releases/download/vorabfassung/SEPA-GiroCode-Generator-Plasma.flatpak
```

Der Release-Text nennt Commit, Datum, SHA-256 und Größe der gerade hinterlegten Datei. Diese Stufe
ist zum Testen gedacht; sie erscheint nicht im `README.md`.

**Stufe 2 — Fassung für Anwender, gesammelt.** Erst auf Zuruf:

1. Release-PR: Version in `Cargo.toml` erhöhen und `packaging/release-notes/<tag>.md` mit den
   deutschen Notizen anlegen. Version und Beschreibung liegen zusammen in einem PR — sie können
   nicht auseinanderlaufen. Markus mergt.
2. Tag setzen und pushen (`v<version>`). `.github/workflows/release.yml` prüft, dass Tag und
   `Cargo.toml` übereinstimmen und die Notizdatei existiert, baut das Bundle, berechnet die SHA-256
   aus der fertigen Datei und legt das Release samt Asset an.
3. README-PR: Ein Skript ersetzt den Block zwischen `<!-- release:begin -->` und
   `<!-- release:end -->` (Tag, Prüfsumme, Größe). Diesen PR öffnet der Agent mit dem Agenten-Token,
   nicht der Workflow — PRs aus dem eingebauten `GITHUB_TOKEN` lösen keine CI aus und könnten den
   Pflicht-Check `build` nie erfüllen. Markus mergt.
4. Leere Vorab-Releases ohne Datei entfernen; der Git-Tag bleibt. Merges macht ausschließlich Markus,
   nie automatisch.

## Wie dieses Projekt entstanden ist

Idee und Konzept: Markus Dauner. Programmierung mit Unterstützung von KI-Assistenten
(OpenAI ChatGPT, Hermes Agent). Die Anwendung steht unter der GNU GPL v3; frühere MIT-Hinweise in
`LICENSE-MIT`, Tesseract und die Sprachmodelle unter Apache 2.0.
