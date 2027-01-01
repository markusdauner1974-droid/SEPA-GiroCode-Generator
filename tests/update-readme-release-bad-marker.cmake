# Testet, dass packaging/update-readme-release.sh mit Exit-Code ungleich 0
# abbricht, wenn die Marker nicht allein auf einer Zeile stehen.
#
# Erwartete Variablen: README, SCRIPT, TEST_DIR

set(TEST_README "${TEST_DIR}/readme-bad-marker.md")
set(ORIG_README "${README}")

file(READ "${ORIG_README}" ORIGINAL_CONTENT)

# Marker eingerueckt umschreiben, damit weder grep -qx noch awk sie findet.
string(REPLACE "<!-- release-badge:begin -->" "  <!-- release-badge:begin -->" TAMPERED_CONTENT "${ORIGINAL_CONTENT}")
string(REPLACE "<!-- release-badge:end -->" "  <!-- release-badge:end -->" TAMPERED_CONTENT "${TAMPERED_CONTENT}")

file(WRITE "${TEST_README}" "${TAMPERED_CONTENT}")

execute_process(
    COMMAND "${SCRIPT}" "${TEST_README}" "v0.0.0-bad" "9,99 MB" "0000000000000000000000000000000000000000000000000000000000000000"
    RESULT_VARIABLE SCRIPT_RESULT
    OUTPUT_VARIABLE SCRIPT_OUTPUT
    ERROR_VARIABLE SCRIPT_ERROR
)

if(SCRIPT_RESULT EQUAL 0)
    message(FATAL_ERROR "update-readme-release.sh haette bei eingerueckten Markern fehlschlagen muessen, lief aber erfolgreich durch.")
endif()

message(STATUS "Marker-Validierung funktioniert: eingerueckte Marker fuehren zu Exit-Code ${SCRIPT_RESULT}.")
