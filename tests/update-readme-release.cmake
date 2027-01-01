# Testet packaging/update-readme-release.sh an einer Kopie von README.md.
#
# Prueft:
# - Der Badge-Block zwischen <!-- release-badge:begin --> und <!-- release-badge:end -->
#   enthaelt den neuen Tag und die neue Download-URL.
# - Der Installations-Block zwischen <!-- release:begin --> und <!-- release:end -->
#   enthaelt den neuen Tag, die neue Groesse und die neue Pruefsumme.
# - Text ausserhalb beider Marker bleibt unveraendert, einschliesslich des
#   Bereichs zwischen Badge und Installations-Block.
#
# Erwartete Variablen: README, SCRIPT, TEST_DIR

set(TEST_TAG "v0.9.9-testfixture")
set(TEST_SIZE "1,23 MB")
set(TEST_SHA "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef")

set(TEST_README "${TEST_DIR}/readme-update-test.md")
set(ORIG_README "${README}")

file(COPY_FILE "${ORIG_README}" "${TEST_README}")

# Skript ausfuehren.
execute_process(
    COMMAND "${SCRIPT}" "${TEST_README}" "${TEST_TAG}" "${TEST_SIZE}" "${TEST_SHA}"
    RESULT_VARIABLE SCRIPT_RESULT
)
if(NOT SCRIPT_RESULT EQUAL 0)
    message(FATAL_ERROR "update-readme-release.sh ist mit Exit-Code ${SCRIPT_RESULT} fehlgeschlagen.")
endif()

# Inhalt pruefen.
file(READ "${TEST_README}" TEST_CONTENT)
file(READ "${ORIG_README}" ORIGINAL_CONTENT)

foreach(MARKER "release-badge:begin" "release-badge:end" "release:begin" "release:end")
    string(FIND "${TEST_CONTENT}" "<!-- ${MARKER} -->" POS)
    if(POS EQUAL -1)
        message(FATAL_ERROR "Marker <!-- ${MARKER} --> fehlt in der aktualisierten README.")
    endif()
endforeach()

# Positionen ermitteln.
string(FIND "${TEST_CONTENT}" "<!-- release-badge:begin -->" BADGE_BEGIN_POS)
string(FIND "${TEST_CONTENT}" "<!-- release-badge:end -->" BADGE_END_POS)
string(FIND "${TEST_CONTENT}" "<!-- release:begin -->" RELEASE_BEGIN_POS)
string(FIND "${TEST_CONTENT}" "<!-- release:end -->" RELEASE_END_POS)

math(EXPR BADGE_END_LEN "${BADGE_END_POS} + 27")
math(EXPR RELEASE_END_LEN "${RELEASE_END_POS} + 22")

# Text vor dem Badge mit Original vergleichen.
string(SUBSTRING "${TEST_CONTENT}" 0 ${BADGE_BEGIN_POS} TEST_BEFORE)
string(FIND "${ORIGINAL_CONTENT}" "<!-- release-badge:begin -->" ORIG_BADGE_BEGIN_POS)
string(SUBSTRING "${ORIGINAL_CONTENT}" 0 ${ORIG_BADGE_BEGIN_POS} ORIG_BEFORE)
if(NOT TEST_BEFORE STREQUAL ORIG_BEFORE)
    message(FATAL_ERROR "Text vor dem Badge-Block wurde veraendert.")
endif()

# Text zwischen Badge und Installations-Block mit Original vergleichen.
string(SUBSTRING "${TEST_CONTENT}" ${BADGE_END_LEN} -1 TEST_AFTER_BADGE)
string(FIND "${ORIGINAL_CONTENT}" "<!-- release-badge:end -->" ORIG_BADGE_END_POS)
math(EXPR ORIG_BADGE_END_LEN "${ORIG_BADGE_END_POS} + 27")
string(SUBSTRING "${ORIGINAL_CONTENT}" ${ORIG_BADGE_END_LEN} -1 ORIG_AFTER_BADGE)
string(FIND "${TEST_AFTER_BADGE}" "<!-- release:begin -->" TEST_MID_LEN)
string(SUBSTRING "${TEST_AFTER_BADGE}" 0 ${TEST_MID_LEN} TEST_MID)
string(FIND "${ORIG_AFTER_BADGE}" "<!-- release:begin -->" ORIG_MID_LEN)
string(SUBSTRING "${ORIG_AFTER_BADGE}" 0 ${ORIG_MID_LEN} ORIG_MID)
if(NOT TEST_MID STREQUAL ORIG_MID)
    message(FATAL_ERROR "Text zwischen Badge- und Installations-Block wurde veraendert.")
endif()

# Text nach dem Installations-Block mit Original vergleichen.
string(SUBSTRING "${TEST_CONTENT}" ${RELEASE_END_LEN} -1 TEST_AFTER)
string(FIND "${ORIGINAL_CONTENT}" "<!-- release:end -->" ORIG_RELEASE_END_POS)
math(EXPR ORIG_RELEASE_END_LEN "${ORIG_RELEASE_END_POS} + 22")
string(SUBSTRING "${ORIGINAL_CONTENT}" ${ORIG_RELEASE_END_LEN} -1 ORIG_AFTER)
if(NOT TEST_AFTER STREQUAL ORIG_AFTER)
    message(FATAL_ERROR "Text nach dem Installations-Block wurde veraendert.")
endif()

# Badge-Block pruefen.
math(EXPR BADGE_BLOCK_LEN "${BADGE_END_POS} - ${BADGE_BEGIN_POS} + 27")
string(SUBSTRING "${TEST_CONTENT}" ${BADGE_BEGIN_POS} ${BADGE_BLOCK_LEN} TEST_BADGE_BLOCK)

if(NOT TEST_BADGE_BLOCK MATCHES "${TEST_TAG}")
    message(FATAL_ERROR "Der aktualisierte Badge-Block enthaelt nicht den neuen Tag.")
endif()
if(NOT TEST_BADGE_BLOCK MATCHES "https://github.com/markusdauner1974-droid/SEPA-GiroCode-Generator/releases/download/${TEST_TAG}/SEPA-GiroCode-Generator-Plasma.flatpak")
    message(FATAL_ERROR "Der aktualisierte Badge-Block enthaelt nicht die neue Download-URL.")
endif()

# Installations-Block pruefen.
math(EXPR RELEASE_BLOCK_LEN "${RELEASE_END_POS} - ${RELEASE_BEGIN_POS} + 22")
string(SUBSTRING "${TEST_CONTENT}" ${RELEASE_BEGIN_POS} ${RELEASE_BLOCK_LEN} TEST_RELEASE_BLOCK)

if(NOT TEST_RELEASE_BLOCK MATCHES "${TEST_TAG}")
    message(FATAL_ERROR "Der aktualisierte Installations-Block enthaelt nicht den neuen Tag.")
endif()
if(NOT TEST_RELEASE_BLOCK MATCHES "${TEST_SHA}")
    message(FATAL_ERROR "Der aktualisierte Installations-Block enthaelt nicht die neue Pruefsumme.")
endif()
if(NOT TEST_RELEASE_BLOCK MATCHES "${TEST_SIZE}")
    message(FATAL_ERROR "Der aktualisierte Installations-Block enthaelt nicht die neue Groesse.")
endif()

message(STATUS "README-Update funktioniert: Badge und Installations-Block mit ${TEST_TAG}, ${TEST_SIZE}, ${TEST_SHA}")
