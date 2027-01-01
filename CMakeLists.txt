cmake_minimum_required(VERSION 3.22)
project(SepaGiroCodeGenerator LANGUAGES CXX)

find_package(Qt6 REQUIRED COMPONENTS Widgets Concurrent)
find_package(PkgConfig REQUIRED)
find_package(Threads REQUIRED)
pkg_check_modules(PDF REQUIRED IMPORTED_TARGET poppler-glib cairo cairo-gobject gio-2.0 gobject-2.0 glib-2.0)
find_library(TESSERACT_LIBRARY NAMES tesseract REQUIRED)
find_program(CARGO_EXECUTABLE cargo REQUIRED)

file(READ "${CMAKE_CURRENT_SOURCE_DIR}/Cargo.toml" CARGO_TOML_CONTENT)
# Cargo.toml ist die einzige Versionsquelle: Aenderungen daran muessen ein
# Neu-Konfigurieren ausloesen, sonst baut ein laufendes Build-Verzeichnis
# weiter mit der alten GIRO_VERSION.
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS
    "${CMAKE_CURRENT_SOURCE_DIR}/Cargo.toml")

# Nur den [package]-Abschnitt durchsuchen und die Zeile verankern. Unverankert
# wuerde auch "rust-version = \"1.85\"" oder eine version-Angabe aus
# [dependencies] treffen und als Projektversion durchgehen.
string(REGEX MATCH "\\[package\\][^[]*" CARGO_PACKAGE_SECTION "${CARGO_TOML_CONTENT}")
set(CARGO_PACKAGE_SECTION "\n${CARGO_PACKAGE_SECTION}")
string(REGEX MATCH "\n[ \t]*version[ \t]*=[ \t]*\"([^\"]+)\"" _ "${CARGO_PACKAGE_SECTION}")
set(GIRO_VERSION "${CMAKE_MATCH_1}")
# Der Treffer muss wie eine Versionsnummer aussehen (Ziffern und Punkt).
if(NOT GIRO_VERSION MATCHES "^[0-9]+(\\.[0-9]+)+")
    message(FATAL_ERROR "Konnte die Version aus dem [package]-Abschnitt von Cargo.toml nicht auslesen (gefunden: '${GIRO_VERSION}').")
endif()

option(GIRO_OFFLINE "Build from vendored Rust dependencies" OFF)
if(GIRO_OFFLINE)
    set(CARGO_FLAGS --locked --offline)
endif()

set(CARGO_TARGET_DIR "${CMAKE_CURRENT_BINARY_DIR}/cargo")
set(RUST_LIBRARY "${CARGO_TARGET_DIR}/release/libsepa_girocode_generator.a")
file(GLOB RUST_SOURCES CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/src/*.rs")
add_custom_command(
    OUTPUT "${RUST_LIBRARY}"
    COMMAND "${CMAKE_COMMAND}" -E env "CARGO_TARGET_DIR=${CARGO_TARGET_DIR}"
        "${CARGO_EXECUTABLE}" build --release --lib ${CARGO_FLAGS}
    DEPENDS ${RUST_SOURCES} "${CMAKE_CURRENT_SOURCE_DIR}/Cargo.toml"
    WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}"
    VERBATIM
)
add_custom_target(giro_core DEPENDS "${RUST_LIBRARY}")

set(RUST_LICENSE_REPORT "${CMAKE_CURRENT_BINARY_DIR}/rust-dependencies-and-licenses.txt")
set(LICENSE_ENV "CARGO_TARGET_DIR=${CARGO_TARGET_DIR}")
if(GIRO_OFFLINE)
    list(APPEND LICENSE_ENV "GIRO_LICENSE_OFFLINE=1")
endif()
add_custom_command(
    OUTPUT "${RUST_LICENSE_REPORT}"
    COMMAND "${CMAKE_COMMAND}" -E env ${LICENSE_ENV} "${CARGO_EXECUTABLE}"
        run --release --bin license_inventory ${CARGO_FLAGS} -- "${RUST_LICENSE_REPORT}"
    DEPENDS giro_core "${CMAKE_CURRENT_SOURCE_DIR}/src/bin/license_inventory.rs" "${CMAKE_CURRENT_SOURCE_DIR}/Cargo.toml"
    WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}"
    VERBATIM
)
add_custom_target(giro_licenses ALL DEPENDS "${RUST_LICENSE_REPORT}")

qt_add_executable(rechnung-zu-girocode plasma/main.cpp plasma/preview.cpp)
add_dependencies(rechnung-zu-girocode giro_core giro_licenses)
target_compile_features(rechnung-zu-girocode PRIVATE cxx_std_17)
target_compile_definitions(rechnung-zu-girocode PRIVATE GIRO_VERSION="${GIRO_VERSION}")
target_link_options(rechnung-zu-girocode PRIVATE "LINKER:--gc-sections")
target_link_libraries(rechnung-zu-girocode PRIVATE Qt6::Widgets Qt6::Concurrent
    "${RUST_LIBRARY}" PkgConfig::PDF "${TESSERACT_LIBRARY}" Threads::Threads ${CMAKE_DL_LIBS})
install(TARGETS rechnung-zu-girocode RUNTIME DESTINATION bin)
install(FILES "${RUST_LICENSE_REPORT}" DESTINATION share/licenses/sepa-girocode-generator)
install(FILES packaging/THIRD-PARTY-NOTICES.txt DESTINATION share/licenses/sepa-girocode-generator)
install(FILES packaging/io.github.markusdauner1974_droid.SepaGiroCodeGenerator.png
    DESTINATION share/icons/hicolor/512x512/apps)
install(FILES packaging/io.github.markusdauner1974_droid.SepaGiroCodeGenerator.svg
    DESTINATION share/icons/hicolor/scalable/apps
    RENAME io.github.markusdauner1974_droid.SepaGiroCodeGenerator.ProjectQR.svg)
install(FILES packaging/DejaVu-font-license.txt
    DESTINATION share/licenses/sepa-girocode-generator)

include(CTest)
set(CMAKE_AUTOMOC ON)
if(BUILD_TESTING)
    find_package(Qt6 REQUIRED COMPONENTS Test)
    qt_add_executable(giro-ui-test plasma/ui_test.cpp plasma/preview.cpp)
    add_dependencies(giro-ui-test giro_core giro_licenses)
    target_compile_features(giro-ui-test PRIVATE cxx_std_17)
    target_compile_definitions(giro-ui-test PRIVATE GIRO_VERSION="${GIRO_VERSION}")
    target_link_options(giro-ui-test PRIVATE "LINKER:--gc-sections")
    target_link_libraries(giro-ui-test PRIVATE Qt6::Widgets Qt6::Concurrent Qt6::Test
        "${RUST_LIBRARY}" PkgConfig::PDF "${TESSERACT_LIBRARY}" Threads::Threads ${CMAKE_DL_LIBS})
    add_test(NAME plasma-workflow COMMAND giro-ui-test)
    add_test(NAME rust-license-inventory COMMAND "${CMAKE_COMMAND}" "-DREPORT=${RUST_LICENSE_REPORT}"
        -P "${CMAKE_CURRENT_SOURCE_DIR}/tests/check-license-report.cmake")
    add_test(NAME flatpak-manifest-rights COMMAND "${CMAKE_COMMAND}"
        -P "${CMAKE_CURRENT_SOURCE_DIR}/tests/check-flatpak-manifest.cmake")
    add_test(NAME release-version-matches
        COMMAND "${CMAKE_CURRENT_SOURCE_DIR}/packaging/check-release-version.sh"
            "v${GIRO_VERSION}"
            "${CMAKE_CURRENT_SOURCE_DIR}/Cargo.toml"
            "${CMAKE_CURRENT_SOURCE_DIR}/packaging/release-notes")
    add_test(NAME release-version-mismatch
        COMMAND "${CMAKE_CURRENT_SOURCE_DIR}/packaging/check-release-version.sh"
            "v0.0.0-mismatch"
            "${CMAKE_CURRENT_SOURCE_DIR}/Cargo.toml"
            "${CMAKE_CURRENT_SOURCE_DIR}/packaging/release-notes")
    set_tests_properties(release-version-mismatch PROPERTIES WILL_FAIL TRUE)
    add_test(NAME release-version-missing-notes
        COMMAND "${CMAKE_COMMAND}"
            -DCHECK_SCRIPT=${CMAKE_CURRENT_SOURCE_DIR}/packaging/check-release-version.sh
            -DTEST_DIR=${CMAKE_CURRENT_BINARY_DIR}/missing-notes-test
            -P "${CMAKE_CURRENT_SOURCE_DIR}/tests/check-release-version-missing-notes.cmake")
    add_test(NAME update-readme-release
        COMMAND "${CMAKE_COMMAND}"
            -DREADME=${CMAKE_CURRENT_SOURCE_DIR}/tests/fixtures/README-release-update.md
            -DEXPECTED=${CMAKE_CURRENT_SOURCE_DIR}/tests/fixtures/README-release-update-expected.md
            -DSCRIPT=${CMAKE_CURRENT_SOURCE_DIR}/packaging/update-readme-release.sh
            -DTEST_DIR=${CMAKE_CURRENT_BINARY_DIR}
            "-DTEST_SIZE=1,23 MB"
            -P "${CMAKE_CURRENT_SOURCE_DIR}/tests/update-readme-release.cmake")
    add_test(NAME update-readme-release-bytes
        COMMAND "${CMAKE_COMMAND}"
            -DREADME=${CMAKE_CURRENT_SOURCE_DIR}/tests/fixtures/README-release-update.md
            -DEXPECTED=${CMAKE_CURRENT_SOURCE_DIR}/tests/fixtures/README-release-update-bytes-expected.md
            -DSCRIPT=${CMAKE_CURRENT_SOURCE_DIR}/packaging/update-readme-release.sh
            -DTEST_DIR=${CMAKE_CURRENT_BINARY_DIR}
            -DTEST_TAG=v0.9.9-bytes
            "-DTEST_SIZE=9792904"
            -DTEST_SHA=0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef
            -P "${CMAKE_CURRENT_SOURCE_DIR}/tests/update-readme-release.cmake")
    add_test(NAME update-readme-release-bad-marker
        COMMAND "${CMAKE_COMMAND}"
            -DREADME=${CMAKE_CURRENT_SOURCE_DIR}/README.md
            -DSCRIPT=${CMAKE_CURRENT_SOURCE_DIR}/packaging/update-readme-release.sh
            -DTEST_DIR=${CMAKE_CURRENT_BINARY_DIR}
            -P "${CMAKE_CURRENT_SOURCE_DIR}/tests/update-readme-release-bad-marker.cmake")
    add_test(NAME update-readme-release-real-readme
        COMMAND "${CMAKE_COMMAND}"
            -DREADME=${CMAKE_CURRENT_SOURCE_DIR}/README.md
            -DSCRIPT=${CMAKE_CURRENT_SOURCE_DIR}/packaging/update-readme-release.sh
            -DTEST_DIR=${CMAKE_CURRENT_BINARY_DIR}
            -P "${CMAKE_CURRENT_SOURCE_DIR}/tests/update-readme-release-real-readme.cmake")
    set_tests_properties(plasma-workflow PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")
endif()
