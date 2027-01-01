#!/usr/bin/env bash
set -euo pipefail

# Prueft, ob ein Git-Tag zur Version in Cargo.toml passt und ob die
# zugehoerige Release-Notiz-Datei existiert. Wird vom Release-Workflow
# und von ctest aufgerufen.
#
# Aufruf: check-release-version.sh <tag> [cargo-toml] [release-notes-dir]

TAG="${1:-}"
CARGO_TOML="${2:-Cargo.toml}"
RELEASE_NOTES_DIR="${3:-packaging/release-notes}"

if [[ -z "${TAG}" ]]; then
    echo "Fehler: Kein Tag angegeben." >&2
    exit 1
fi

if [[ ! "${TAG}" =~ ^v ]]; then
    echo "Fehler: Tag '${TAG}' muss mit 'v' beginnen." >&2
    exit 1
fi

EXPECTED_VERSION="${TAG#v}"

if [[ ! -f "${CARGO_TOML}" ]]; then
    echo "Fehler: ${CARGO_TOML} nicht gefunden." >&2
    exit 1
fi

# Nur die Zeile version = "..." aus dem [package]-Abschnitt lesen.
PACKAGE_SECTION=$(awk '/^\[package\]/{flag=1; next} /^\[/{flag=0} flag' "${CARGO_TOML}")
CARGO_VERSION=$(echo "${PACKAGE_SECTION}" | sed -n 's/^[[:space:]]*version[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p')

if [[ -z "${CARGO_VERSION}" ]]; then
    echo "Fehler: Keine Version in ${CARGO_TOML} gefunden." >&2
    exit 1
fi

if [[ "${CARGO_VERSION}" != "${EXPECTED_VERSION}" ]]; then
    echo "Fehler: Tag '${TAG}' passt nicht zur Version in ${CARGO_TOML} ('${CARGO_VERSION}')." >&2
    exit 1
fi

RELEASE_NOTES_FILE="${RELEASE_NOTES_DIR}/${TAG}.md"
if [[ ! -f "${RELEASE_NOTES_FILE}" ]]; then
    echo "Fehler: Release-Notizen fehlen: ${RELEASE_NOTES_FILE}" >&2
    exit 1
fi

echo "Tag '${TAG}' passt zur Version '${CARGO_VERSION}' und ${RELEASE_NOTES_FILE} ist vorhanden."
