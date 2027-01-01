# Testet packaging/update-readme-release.sh an einer festen Fixture.
#
# Erwartete Variablen: README, EXPECTED, SCRIPT, TEST_DIR

if(NOT DEFINED TEST_TAG)
    set(TEST_TAG "v0.9.9-testfixture")
endif()
if(NOT DEFINED TEST_SIZE)
    set(TEST_SIZE "1,23 MB")
endif()
if(NOT DEFINED TEST_SHA)
    set(TEST_SHA "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef")
endif()

if(NOT README)
    message(FATAL_ERROR "Variable README nicht gesetzt.")
endif()
if(NOT EXPECTED)
    message(FATAL_ERROR "Variable EXPECTED nicht gesetzt.")
endif()
if(NOT SCRIPT)
    message(FATAL_ERROR "Variable SCRIPT nicht gesetzt.")
endif()
if(NOT TEST_DIR)
    message(FATAL_ERROR "Variable TEST_DIR nicht gesetzt.")
endif()

set(TEST_README "${TEST_DIR}/readme-update-test.md")

file(COPY_FILE "${README}" "${TEST_README}")

# Skript ausfuehren.
execute_process(
    COMMAND "${SCRIPT}" "${TEST_README}" "${TEST_TAG}" "${TEST_SIZE}" "${TEST_SHA}"
    RESULT_VARIABLE SCRIPT_RESULT
)
if(NOT SCRIPT_RESULT EQUAL 0)
    message(FATAL_ERROR "update-readme-release.sh ist mit Exit-Code ${SCRIPT_RESULT} fehlgeschlagen.")
endif()

# Erzeugte Datei und erwartete Ausgabe zeilenweise einlesen.
file(STRINGS "${TEST_README}" ACTUAL_LINES)
file(STRINGS "${EXPECTED}" EXPECTED_LINES)

list(LENGTH ACTUAL_LINES ACTUAL_LEN)
list(LENGTH EXPECTED_LINES EXPECTED_LEN)

if(NOT ACTUAL_LEN EQUAL EXPECTED_LEN)
    message(FATAL_ERROR "Zeilenzahl stimmt nicht: erwartet ${EXPECTED_LEN}, erhalten ${ACTUAL_LEN}.")
endif()

math(EXPR LAST_INDEX "${ACTUAL_LEN} - 1")
foreach(INDEX RANGE ${LAST_INDEX})
    list(GET ACTUAL_LINES ${INDEX} ACTUAL_LINE)
    list(GET EXPECTED_LINES ${INDEX} EXPECTED_LINE)
    if(NOT ACTUAL_LINE STREQUAL EXPECTED_LINE)
        message(FATAL_ERROR "Zeile ${INDEX} unterscheidet sich:\nerwartet: ${EXPECTED_LINE}\nerhalten:  ${ACTUAL_LINE}")
    endif()
    # Keine Zeile darf mit einem ueberfluessigen Pipe-Zeichen beginnen.
    if(ACTUAL_LINE MATCHES "^\\|")
        message(FATAL_ERROR "Zeile ${INDEX} beginnt unerlaubterweise mit '|': ${ACTUAL_LINE}")
    endif()
endforeach()

message(STATUS "README-Update funktioniert: Ausgabe stimmt Zeile fuer Zeile mit der erwarteten Fixture ueberein und enthaelt keine fuehrenden '|'.")
