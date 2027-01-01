# Testet check-release-version.sh mit einem passenden Tag, fuer den die
# Release-Notiz-Datei fehlt. Der Aufruf muss mit Exit-Code 1 abbrechen und
# die fehlende Notizdatei nennen.
#
# Erwartete Variablen: CHECK_SCRIPT, TEST_DIR

set(TEST_TAG "v9.9.9-missing-notes")
set(TEST_CARGO_TOML "${TEST_DIR}/Cargo.toml")
file(WRITE "${TEST_CARGO_TOML}" "[package]\nname = \"test\"\nversion = \"9.9.9-missing-notes\"\n")

set(TEST_NOTES_DIR "${TEST_DIR}/release-notes")
file(MAKE_DIRECTORY "${TEST_NOTES_DIR}")

execute_process(
    COMMAND "${CHECK_SCRIPT}"
        "${TEST_TAG}" "${TEST_CARGO_TOML}" "${TEST_NOTES_DIR}"
    RESULT_VARIABLE RESULT
    OUTPUT_VARIABLE OUTPUT
    ERROR_VARIABLE ERROR
)

set(FULL_OUTPUT "${OUTPUT}${ERROR}")
if(RESULT EQUAL 0)
    message(FATAL_ERROR "Skript haette wegen fehlender Notizdatei abbrechen muessen.")
endif()

if(NOT FULL_OUTPUT MATCHES "Release-Notizen fehlen")
    message(FATAL_ERROR "Fehlermeldung nennt nicht die fehlende Notizdatei: ${FULL_OUTPUT}")
endif()

message(STATUS "check-release-version.sh erkennt fehlende Notizdatei korrekt.")
