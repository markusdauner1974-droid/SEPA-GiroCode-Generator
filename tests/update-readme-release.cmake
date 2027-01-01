# Testet packaging/update-readme-release.sh an einer Kopie von README.md.
#
# Prueft:
# - Der Block zwischen <!-- release:begin --> und <!-- release:end --> enthaelt
#   den neuen Tag und die neue Pruefsumme.
# - Der Text ausserhalb der Marker bleibt unveraendert.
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

string(FIND "${TEST_CONTENT}" "<!-- release:begin -->" BEGIN_POS)
string(FIND "${TEST_CONTENT}" "<!-- release:end -->" END_POS)
if(BEGIN_POS EQUAL -1 OR END_POS EQUAL -1)
    message(FATAL_ERROR "Marker fehlen in der aktualisierten README.")
endif()

# Text vor und nach dem Marker extrahieren und mit Original vergleichen.
string(SUBSTRING "${TEST_CONTENT}" 0 ${BEGIN_POS} TEST_BEFORE)
file(READ "${ORIG_README}" ORIGINAL_CONTENT)
string(FIND "${ORIGINAL_CONTENT}" "<!-- release:begin -->" ORIG_BEGIN_POS)
string(SUBSTRING "${ORIGINAL_CONTENT}" 0 ${ORIG_BEGIN_POS} ORIG_BEFORE)
if(NOT TEST_BEFORE STREQUAL ORIG_BEFORE)
    message(FATAL_ERROR "Text vor dem Release-Block wurde veraendert.")
endif()

math(EXPR END_LEN "${END_POS} + 22")
string(SUBSTRING "${TEST_CONTENT}" ${END_LEN} -1 TEST_AFTER)
string(FIND "${ORIGINAL_CONTENT}" "<!-- release:end -->" ORIG_END_POS)
math(EXPR ORIG_END_LEN "${ORIG_END_POS} + 22")
string(SUBSTRING "${ORIGINAL_CONTENT}" ${ORIG_END_LEN} -1 ORIG_AFTER)
if(NOT TEST_AFTER STREQUAL ORIG_AFTER)
    message(FATAL_ERROR "Text nach dem Release-Block wurde veraendert.")
endif()

# Blockinhalt pruefen.
math(EXPR BLOCK_LEN "${END_POS} - ${BEGIN_POS} + 22")
string(SUBSTRING "${TEST_CONTENT}" ${BEGIN_POS} ${BLOCK_LEN} TEST_BLOCK)

if(NOT TEST_BLOCK MATCHES "${TEST_TAG}")
    message(FATAL_ERROR "Der aktualisierte Block enthaelt nicht den neuen Tag.")
endif()
if(NOT TEST_BLOCK MATCHES "${TEST_SHA}")
    message(FATAL_ERROR "Der aktualisierte Block enthaelt nicht die neue Pruefsumme.")
endif()
if(NOT TEST_BLOCK MATCHES "${TEST_SIZE}")
    message(FATAL_ERROR "Der aktualisierte Block enthaelt nicht die neue Groesse.")
endif()

message(STATUS "README-Release-Block-Update funktioniert: ${TEST_TAG}, ${TEST_SIZE}, ${TEST_SHA}")
