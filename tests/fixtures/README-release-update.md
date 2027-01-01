# SEPA-GiroCode-Generator

<p align="center">
<!-- release-badge:begin -->
  <a href="https://github.com/markusdauner1974-droid/SEPA-GiroCode-Generator/releases/download/v0.0.0-fixture/SEPA-GiroCode-Generator-Plasma.flatpak"><strong>Flatpak herunterladen</strong></a>
  <sub>v0.0.0-fixture</sub>
<!-- release-badge:end -->
  ·
  <a href="https://github.com/markusdauner1974-droid/SEPA-GiroCode-Generator/releases">Alle Versionen</a>
</p>

## Was es macht

Rechnung einlesen, GiroCode erzeugen.

<!-- release:begin -->
## Installieren

**[SEPA-GiroCode-Generator-Plasma.flatpak](https://github.com/markusdauner1974-droid/SEPA-GiroCode-Generator/releases/download/v0.0.0-fixture/SEPA-GiroCode-Generator-Plasma.flatpak)** (ALT, Fassung `v0.0.0-fixture`) — die Fassung bringt alle Bibliotheken und beide OCR-Sprachmodelle mit, du brauchst sonst nichts zu installieren.

Laden, Prüfsumme vergleichen, installieren:

```sh
curl -LO https://github.com/markusdauner1974-droid/SEPA-GiroCode-Generator/releases/download/v0.0.0-fixture/SEPA-GiroCode-Generator-Plasma.flatpak

echo "0000000000000000000000000000000000000000000000000000000000000000  SEPA-GiroCode-Generator-Plasma.flatpak" | sha256sum -c -

flatpak install --user SEPA-GiroCode-Generator-Plasma.flatpak
flatpak run io.github.markusdauner1974_droid.SepaGiroCodeGenerator
```

Die Prüfsumme stammt aus genau dieser Datei.

**Neuere Fassungen** liegen unter **[Releases](https://github.com/markusdauner1974-droid/SEPA-GiroCode-Generator/releases)** — dort steht zu jeder Fassung die eigene Prüfsumme. Die Adresse hier ist bewusst auf `v0.0.0-fixture` festgelegt und nicht auf „latest", damit sich die Datei hinter dem Link nicht unbemerkt austauschen lässt.

Der Flatpak-Quelltext steht in `io.github.markusdauner1974_droid.SepaGiroCodeGenerator.yml`.
<!-- release:end -->

## Selbst bauen

```sh
cargo test
cmake -S . -B build -G Ninja
cmake --build build
ctest --test-dir build --output-on-failure
```
