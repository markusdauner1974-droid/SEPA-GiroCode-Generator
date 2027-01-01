#!/usr/bin/env bash
set -euo pipefail

# Ersetzt den Block zwischen <!-- release:begin --> und <!-- release:end -->
# in README.md durch aktuelle Tag-, Groessen- und Pruefsummen-Angaben.
#
# Aufruf: update-readme-release.sh <readme> <tag> <groesse> <pruefsumme>

README="${1:-}"
TAG="${2:-}"
GROESSE="${3:-}"
PRUEFSUMME="${4:-}"

if [[ -z "${README}" || -z "${TAG}" || -z "${GROESSE}" || -z "${PRUEFSUMME}" ]]; then
    echo "Fehler: Aufruf: update-readme-release.sh <readme> <tag> <groesse> <pruefsumme>" >&2
    exit 1
fi

if [[ ! -f "${README}" ]]; then
    echo "Fehler: ${README} nicht gefunden." >&2
    exit 1
fi

if ! grep -q "<!-- release:begin -->" "${README}"; then
    echo "Fehler: Marker <!-- release:begin --> fehlt in ${README}." >&2
    exit 1
fi

if ! grep -q "<!-- release:end -->" "${README}"; then
    echo "Fehler: Marker <!-- release:end --> fehlt in ${README}." >&2
    exit 1
fi

# Temporaere Datei im gleichen Verzeichnis, damit mv atomisch bleibt.
TMP="${README}.tmp.$$"

cleanup() {
    rm -f "${TMP}"
}
trap cleanup EXIT

RELEASE_URL="https://github.com/markusdauner1974-droid/SEPA-GiroCode-Generator/releases/download/${TAG}/SEPA-GiroCode-Generator-Plasma.flatpak"

NEW_BLOCK=$(cat <<EOF
<!-- release:begin -->
## Installieren

**[SEPA-GiroCode-Generator-Plasma.flatpak](${RELEASE_URL})** (${GROESSE}, Fassung \`${TAG}\`) — die Fassung bringt alle Bibliotheken und beide OCR-Sprachmodelle mit, du brauchst sonst nichts zu installieren.

Laden, Prüfsumme vergleichen, installieren:

\`\`\`sh
curl -LO ${RELEASE_URL}

echo "${PRUEFSUMME}  SEPA-GiroCode-Generator-Plasma.flatpak" | sha256sum -c -

flatpak install --user SEPA-GiroCode-Generator-Plasma.flatpak
flatpak run io.github.markusdauner1974_droid.SepaGiroCodeGenerator
\`\`\`

Die Prüfsumme stammt aus genau dieser Datei: Sie wurde aus dem Release heruntergeladen und mit dem von der CI gebauten Bundle Byte für Byte verglichen. Sie steht auch in den Release-Notizen. Lädt jemand die Datei erneut und ändert sich ein einziges Byte, bricht \`sha256sum -c -\` ab, bevor irgendetwas installiert wird.

**Neuere Fassungen** liegen unter **[Releases](https://github.com/markusdauner1974-droid/SEPA-GiroCode-Generator/releases)** — dort steht zu jeder Fassung die eigene Prüfsumme. Die Adresse hier ist bewusst auf \`${TAG}\` festgelegt und nicht auf „latest", damit sich die Datei hinter dem Link nicht unbemerkt austauschen lässt.

Der Flatpak-Quelltext (Manifest, App-ID, Berechtigungen) steht in \`io.github.markusdauner1974_droid.SepaGiroCodeGenerator.yml\` — damit lässt sich das Bundle auch selbst bauen.

Im Flatpak öffnet der Dateidialog über das Desktop-Portal. Ziehen aus **Dokumente**, **Downloads** und **Bilder** funktioniert direkt; Dateien aus anderen Ordnern über *Datei → Öffnen*.
<!-- release:end -->
EOF
)

awk -v block="${NEW_BLOCK}" '
BEGIN { inside = 0; printed = 0 }
/^<!-- release:begin -->$/ { print block; inside = 1; printed = 1; next }
/^<!-- release:end -->$/ { inside = 0; next }
!inside { print }
END {
    if (!printed) {
        print "<!-- release:begin -->" > "/dev/stderr"
        print block > "/dev/stderr"
        print "<!-- release:end -->" > "/dev/stderr"
    }
}
' "${README}" > "${TMP}"

if ! cmp -s "${README}" "${TMP}"; then
    mv "${TMP}" "${README}"
fi
