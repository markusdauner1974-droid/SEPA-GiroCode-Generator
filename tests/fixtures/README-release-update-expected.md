# SEPA-GiroCode-Generator

<p align="center">
<!-- release-badge:begin -->
  <a href="https://github.com/markusdauner1974-droid/SEPA-GiroCode-Generator/releases/download/v0.9.9-testfixture/SEPA-GiroCode-Generator-Plasma.flatpak"><strong>Flatpak herunterladen</strong></a>
  <sub>v0.9.9-testfixture</sub>
<!-- release-badge:end -->
  ·
  <a href="https://github.com/markusdauner1974-droid/SEPA-GiroCode-Generator/releases">Alle Versionen</a>
</p>

## Was es macht

Rechnung einlesen, GiroCode erzeugen.

<!-- release:begin -->
## Installieren

**[SEPA-GiroCode-Generator-Plasma.flatpak](https://github.com/markusdauner1974-droid/SEPA-GiroCode-Generator/releases/download/v0.9.9-testfixture/SEPA-GiroCode-Generator-Plasma.flatpak)** (1,23 MB, Fassung `v0.9.9-testfixture`) — die Fassung bringt alle Bibliotheken und beide OCR-Sprachmodelle mit, du brauchst sonst nichts zu installieren.

Laden, Prüfsumme vergleichen, installieren:

```sh
curl -LO https://github.com/markusdauner1974-droid/SEPA-GiroCode-Generator/releases/download/v0.9.9-testfixture/SEPA-GiroCode-Generator-Plasma.flatpak

echo "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef  SEPA-GiroCode-Generator-Plasma.flatpak" | sha256sum -c -

flatpak install --user SEPA-GiroCode-Generator-Plasma.flatpak
flatpak run io.github.markusdauner1974_droid.SepaGiroCodeGenerator
```

Die Prüfsumme stammt aus genau dieser Datei: Sie wurde aus dem Release heruntergeladen und mit dem von der CI gebauten Bundle Byte für Byte verglichen. Sie steht auch in den Release-Notizen. Lädt jemand die Datei erneut und ändert sich ein einziges Byte, bricht `sha256sum -c -` ab, bevor irgendetwas installiert wird.

**Neuere Fassungen** liegen unter **[Releases](https://github.com/markusdauner1974-droid/SEPA-GiroCode-Generator/releases)** — dort steht zu jeder Fassung die eigene Prüfsumme. Die Adresse hier ist bewusst auf `v0.9.9-testfixture` festgelegt und nicht auf „latest", damit sich die Datei hinter dem Link nicht unbemerkt austauschen lässt.

Der Flatpak-Quelltext (Manifest, App-ID, Berechtigungen) steht in `io.github.markusdauner1974_droid.SepaGiroCodeGenerator.yml` — damit lässt sich das Bundle auch selbst bauen.

Im Flatpak öffnet der Dateidialog über das Desktop-Portal. Ziehen aus **Dokumente**, **Downloads** und **Bilder** funktioniert direkt; Dateien aus anderen Ordnern über *Datei → Öffnen*.
<!-- release:end -->

## Selbst bauen

```sh
cargo test
cmake -S . -B build -G Ninja
cmake --build build
ctest --test-dir build --output-on-failure
```
