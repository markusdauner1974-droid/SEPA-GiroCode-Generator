#!/usr/bin/env bash
set -euo pipefail

# Ersetzt die beiden markierten Bloecke in README.md:
#   <!-- release-badge:begin --> ... <!-- release-badge:end -->
#   <!-- release:begin --> ... <!-- release:end -->
# durch aktuelle Tag-, Download-, Groessen- und Pruefsummen-Angaben.
#
# Aufruf: update-readme-release.sh <readme> <tag> <groesse> <pruefsumme>
#
# <groesse> ist entweder eine reine Byte-Zahl (nur Ziffern, z. B. 9792904)
# oder eine bereits formatierte Angabe (z. B. "9,34 MB").
# Reine Zahlen werden als Bytes interpretiert und fuer den README-Block in
# Megabyte umgerechnet: Divisor 1048576, deutsches Dezimalkomma, zwei
# Nachkommastellen. Bereits formatierte Angaben werden unveraendert uebernommen.
# Der GitHub-Release-Text wird von diesem Skript nicht beruehrt.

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

# Reine Byte-Zahlen werden fuer den README-Block lesbar formatiert;
# bereits formatierte Angaben (z. B. "9,34 MB") bleiben unveraendert.
format_size() {
    local value="$1"
    if [[ "${value}" =~ ^[0-9]+$ ]]; then
        awk -v bytes="${value}" 'BEGIN {
            mb = bytes / 1048576
            formatted = sprintf("%.2f", mb)
            gsub(/\./, ",", formatted)
            print formatted " MB"
        }'
    else
        printf "%s" "${value}"
    fi
}

GROESSE_FORMATIERT=$(format_size "${GROESSE}")

# Exakte Zeilenpruefung, damit eingerueckte Marker nicht stillschweigend akzeptiert werden.
for marker in "<!-- release-badge:begin -->" "<!-- release-badge:end -->" \
              "<!-- release:begin -->" "<!-- release:end -->"; do
    if ! grep -qx "${marker}" "${README}"; then
        echo "Fehler: Marker ${marker} fehlt oder steht nicht allein auf einer Zeile in ${README}." >&2
        exit 1
    fi
done

# Temporaere Datei im gleichen Verzeichnis, damit mv atomisch bleibt.
TMP="${README}.tmp.$$"

cleanup() {
    rm -f "${TMP}"
}
trap cleanup EXIT

RELEASE_URL="https://github.com/markusdauner1974-droid/SEPA-GiroCode-Generator/releases/download/${TAG}/SEPA-GiroCode-Generator-Plasma.flatpak"

BADGE_BLOCK=$(cat <<EOF
<!-- release-badge:begin -->
  <a href="${RELEASE_URL}"><strong>Flatpak herunterladen</strong></a>
  <sub>${TAG}</sub>
<!-- release-badge:end -->
EOF
)

RELEASE_BLOCK=$(cat <<EOF
<!-- release:begin -->
## Installieren

**[SEPA-GiroCode-Generator-Plasma.flatpak](${RELEASE_URL})** (${GROESSE_FORMATIERT}, Fassung \`${TAG}\`) — die Fassung bringt alle Bibliotheken und beide OCR-Sprachmodelle mit, du brauchst sonst nichts zu installieren.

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

awk -v badge="${BADGE_BLOCK}" -v release="${RELEASE_BLOCK}" '
BEGIN { badge_printed = 0; release_printed = 0 }
/^<!-- release-badge:begin -->$/ { print badge; badge_inside = 1; badge_printed = 1; next }
/^<!-- release-badge:end -->$/ { badge_inside = 0; next }
/^<!-- release:begin -->$/ { print release; release_inside = 1; release_printed = 1; next }
/^<!-- release:end -->$/ { release_inside = 0; next }
!badge_inside && !release_inside { print }
END {
    if (!badge_printed || !release_printed) {
        print "Fehler: Mindestens ein Markerpaar wurde nicht auf einer eigenen Zeile gefunden." > "/dev/stderr"
        exit 1
    }
}
' "${README}" > "${TMP}"

if ! cmp -s "${README}" "${TMP}"; then
    mv "${TMP}" "${README}"
fi
