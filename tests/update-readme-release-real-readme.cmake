# Testet packaging/update-readme-release.sh an einer Kopie der echten README.md.
# Die originale README.md wird nicht veraendert.
#
# Erwartete Variablen: README, SCRIPT, TEST_DIR

if(NOT README)
    message(FATAL_ERROR "Variable README nicht gesetzt.")
endif()
if(NOT SCRIPT)
    message(FATAL_ERROR "Variable SCRIPT nicht gesetzt.")
endif()
if(NOT TEST_DIR)
    message(FATAL_ERROR "Variable TEST_DIR nicht gesetzt.")
endif()

file(READ "${README}" ORIGINAL_CONTENT)
string(LENGTH "${ORIGINAL_CONTENT}" ORIGINAL_LEN)

set(MARKERS
    "<!-- release-badge:begin -->"
    "<!-- release-badge:end -->"
    "<!-- release:begin -->"
    "<!-- release:end -->"
)

# (a) Alle vier Marker muessen als eigene Zeile stehen.
foreach(MARKER ${MARKERS})
    string(FIND "${ORIGINAL_CONTENT}" "${MARKER}" MARKER_POS)
    if(MARKER_POS EQUAL -1)
        message(FATAL_ERROR "Marker ${MARKER} fehlt in ${README}.")
    endif()

    string(LENGTH "${MARKER}" MARKER_LEN)

    # Zeichen vor dem Marker muss Dateianfang oder Zeilenumbruch sein.
    if(MARKER_POS GREATER 0)
        math(EXPR BEFORE_POS "${MARKER_POS} - 1")
        string(SUBSTRING "${ORIGINAL_CONTENT}" ${BEFORE_POS} 1 BEFORE_CHAR)
        if(NOT BEFORE_CHAR STREQUAL "\n")
            message(FATAL_ERROR "Marker ${MARKER} steht nicht allein auf einer Zeile in ${README} (Zeichen davor: '${BEFORE_CHAR}').")
        endif()
    endif()

    # Zeichen nach dem Marker muss Dateiende oder Zeilenumbruch sein.
    math(EXPR AFTER_POS "${MARKER_POS} + ${MARKER_LEN}")
    if(AFTER_POS LESS ORIGINAL_LEN)
        string(SUBSTRING "${ORIGINAL_CONTENT}" ${AFTER_POS} 1 AFTER_CHAR)
        if(NOT AFTER_CHAR STREQUAL "\n")
            message(FATAL_ERROR "Marker ${MARKER} steht nicht allein auf einer Zeile in ${README} (Zeichen danach: '${AFTER_CHAR}').")
        endif()
    endif()
endforeach()

set(TEST_README "${TEST_DIR}/readme-real-update-test.md")

file(COPY_FILE "${README}" "${TEST_README}")

# Plausible Werte fuer Tag, Groesse (Bytes) und Pruefsumme.
set(TEST_TAG "v9.9.9-real-readme")
set(TEST_SIZE "12345678")
set(TEST_SHA "abcdefabcdefabcdefabcdefabcdefabcdefabcdefabcdefabcdefabcdefabcdef")

# (b) Skript auf Kopie aufrufen und Exit 0 erwarten.
execute_process(
    COMMAND "${SCRIPT}" "${TEST_README}" "${TEST_TAG}" "${TEST_SIZE}" "${TEST_SHA}"
    RESULT_VARIABLE SCRIPT_RESULT
    OUTPUT_VARIABLE SCRIPT_OUTPUT
    ERROR_VARIABLE SCRIPT_ERROR
)
if(NOT SCRIPT_RESULT EQUAL 0)
    message(FATAL_ERROR "update-readme-release.sh ist mit Exit-Code ${SCRIPT_RESULT} fehlgeschlagen: ${SCRIPT_OUTPUT} ${SCRIPT_ERROR}")
endif()

file(READ "${TEST_README}" UPDATED_CONTENT)

# (c) Die aktualisierte Datei muss sich tatsaechlich vom Original unterscheiden.
if(UPDATED_CONTENT STREQUAL ORIGINAL_CONTENT)
    message(FATAL_ERROR "UPDATED_CONTENT unterscheidet sich nicht vom Original: Das Skript hat die markierten Bloecke nicht ersetzt.")
endif()

# (d) Die Werte, die das Skript einsetzen soll, muessen im Inhalt stehen.
set(FORMATTED_SIZE "11,77 MB")
set(EXPECTED_URL "https://github.com/markusdauner1974-droid/SEPA-GiroCode-Generator/releases/download/${TEST_TAG}/SEPA-GiroCode-Generator-Plasma.flatpak")

foreach(NEEDLE IN ITEMS "${TEST_TAG}" "${FORMATTED_SIZE}" "${TEST_SHA}")
    string(FIND "${UPDATED_CONTENT}" "${NEEDLE}" NEEDLE_POS)
    if(NEEDLE_POS EQUAL -1)
        message(FATAL_ERROR "UPDATED_CONTENT enthaelt den erwarteten Wert '${NEEDLE}' nicht.")
    endif()
endforeach()

string(FIND "${UPDATED_CONTENT}" "${EXPECTED_URL}" URL_POS)
if(URL_POS EQUAL -1)
    message(FATAL_ERROR "UPDATED_CONTENT enthaelt die erwartete Download-URL '${EXPECTED_URL}' nicht.")
endif()

# (e) Ausserhalb der beiden markierten Bloecke darf sich kein Byte geaendert haben.
# Dazu werden die drei Aussenbereiche (vor Badge, zwischen Badge und Release,
# nach Release) aus Original und Kopie extrahiert und verglichen.
set(BADGE_BEGIN "<!-- release-badge:begin -->")
set(BADGE_END "<!-- release-badge:end -->")
set(RELEASE_BEGIN "<!-- release:begin -->")
set(RELEASE_END "<!-- release:end -->")

function(extract_outer_parts INPUT OUT_PREFIX OUT_MIDDLE OUT_SUFFIX)
    string(FIND "${INPUT}" "${BADGE_BEGIN}" POS_BADGE_BEGIN)
    string(FIND "${INPUT}" "${BADGE_END}" POS_BADGE_END)
    string(FIND "${INPUT}" "${RELEASE_BEGIN}" POS_RELEASE_BEGIN)
    string(FIND "${INPUT}" "${RELEASE_END}" POS_RELEASE_END)

    if(POS_BADGE_BEGIN EQUAL -1 OR POS_BADGE_END EQUAL -1 OR POS_RELEASE_BEGIN EQUAL -1 OR POS_RELEASE_END EQUAL -1)
        message(FATAL_ERROR "Konnte Marker zum Vergleich der Aussenbereiche nicht finden.")
    endif()

    string(LENGTH "${BADGE_BEGIN}" LEN_BADGE_BEGIN)
    string(LENGTH "${BADGE_END}" LEN_BADGE_END)
    string(LENGTH "${RELEASE_END}" LEN_RELEASE_END)
    string(LENGTH "${INPUT}" INPUT_LEN)

    # Vor dem Badge-Block.
    string(SUBSTRING "${INPUT}" 0 ${POS_BADGE_BEGIN} PREFIX)

    # Zwischen Badge-Ende und Release-Beginn.
    math(EXPR MIDDLE_START "${POS_BADGE_END} + ${LEN_BADGE_END}")
    math(EXPR MIDDLE_LEN "${POS_RELEASE_BEGIN} - ${MIDDLE_START}")
    string(SUBSTRING "${INPUT}" ${MIDDLE_START} ${MIDDLE_LEN} MIDDLE)

    # Nach dem Release-Block.
    math(EXPR SUFFIX_START "${POS_RELEASE_END} + ${LEN_RELEASE_END}")
    math(EXPR SUFFIX_LEN "${INPUT_LEN} - ${SUFFIX_START}")
    string(SUBSTRING "${INPUT}" ${SUFFIX_START} ${SUFFIX_LEN} SUFFIX)

    set(${OUT_PREFIX} "${PREFIX}" PARENT_SCOPE)
    set(${OUT_MIDDLE} "${MIDDLE}" PARENT_SCOPE)
    set(${OUT_SUFFIX} "${SUFFIX}" PARENT_SCOPE)
endfunction()

extract_outer_parts("${ORIGINAL_CONTENT}" ORIG_PREFIX ORIG_MIDDLE ORIG_SUFFIX)
extract_outer_parts("${UPDATED_CONTENT}" UPD_PREFIX UPD_MIDDLE UPD_SUFFIX)

if(NOT ORIG_PREFIX STREQUAL UPD_PREFIX)
    message(FATAL_ERROR "Bereich vor <!-- release-badge:begin --> hat sich geaendert.")
endif()
if(NOT ORIG_MIDDLE STREQUAL UPD_MIDDLE)
    message(FATAL_ERROR "Bereich zwischen <!-- release-badge:end --> und <!-- release:begin --> hat sich geaendert.")
endif()
if(NOT ORIG_SUFFIX STREQUAL UPD_SUFFIX)
    message(FATAL_ERROR "Bereich nach <!-- release:end --> hat sich geaendert.")
endif()

message(STATUS "README-Update an echter README.md funktioniert: Marker stehen allein auf einer Zeile, das Skript lief erfolgreich, die markierten Bloecke wurden ersetzt, die erwarteten Werte und Download-URL stehen im Inhalt und ausserhalb der markierten Bloecke wurde nichts veraendert.")
