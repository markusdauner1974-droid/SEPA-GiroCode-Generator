# Prueft, dass die Flatpak-Laufzeitrechte im Manifest vollstaendig und
# unveraendert vorhanden sind. Die einzige erlaubte Aenderung in diesem
# Auftrag ist das Hinzufuegen von xdg-pictures:ro.

set(MANIFEST_PATH "${CMAKE_CURRENT_LIST_DIR}/../io.github.markusdauner1974_droid.SepaGiroCodeGenerator.yml")
if(NOT EXISTS "${MANIFEST_PATH}")
    message(FATAL_ERROR "Flatpak-Manifest nicht gefunden: ${MANIFEST_PATH}")
endif()

file(READ "${MANIFEST_PATH}" MANIFEST)

if(NOT MANIFEST MATCHES "--filesystem=xdg-pictures:ro")
    message(FATAL_ERROR "Manifest fehlt --filesystem=xdg-pictures:ro")
endif()

foreach(right IN ITEMS "--filesystem=xdg-documents:ro" "--filesystem=xdg-download:ro" "--filesystem=/tmp:ro")
    string(FIND "${MANIFEST}" "${right}" POS)
    if(POS EQUAL -1)
        message(FATAL_ERROR "Manifest fehlt bisheriges Recht: ${right}")
    endif()
endforeach()

message(STATUS "Flatpak-Manifest-Rechte ok")
