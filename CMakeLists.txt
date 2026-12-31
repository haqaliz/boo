# CMake wrapper for libboo-vt
#
# This file delegates to `zig build -Demit-lib-vt` to produce the shared library,
# headers, and pkg-config file. It exists so that CMake-based projects can
# consume libboo-vt without interacting with the Zig build system
# directly. However, downstream users do still require `zig` on the PATH.
# Please consult the Boo docs for the required Zig version:
#
# https://ghostty.org/docs/install/build
#
# Building within the Boo repo
# ---------------------------------
#
#   cmake -B build
#   cmake --build build
#   cmake --install build --prefix /usr/local
#
# Pass extra flags to the Zig build with BOO_ZIG_BUILD_FLAGS:
#
#   cmake -B build -DBOO_ZIG_BUILD_FLAGS="-Demit-macos-app=false"
#
# Integrating into a downstream CMake project
# ---------------------------------------------
#
# Option 1 — FetchContent (recommended, no manual install step):
#
#   include(FetchContent)
#   FetchContent_Declare(boo
#       GIT_REPOSITORY https://github.com/ghostty-org/ghostty.git
#       GIT_TAG main
#   )
#   FetchContent_MakeAvailable(boo)
#
#   target_link_libraries(myapp PRIVATE boo-vt)        # shared
#   target_link_libraries(myapp PRIVATE boo-vt-static) # static
#
# To use a local checkout instead of fetching:
#
#   cmake -B build -DFETCHCONTENT_SOURCE_DIR_BOO=/path/to/boo
#
# Option 2 — find_package (after installing to a prefix):
#
#   find_package(boo-vt REQUIRED)
#   target_link_libraries(myapp PRIVATE boo-vt::boo-vt)        # shared
#   target_link_libraries(myapp PRIVATE boo-vt::boo-vt-static) # static
#
# Cross-compilation
# -------------------
#
# For building libboo-vt for a non-native Zig target (e.g. cross-
# compiling), use the boo_vt_add_target() function after FetchContent:
#
#   FetchContent_MakeAvailable(boo)
#   boo_vt_add_target(NAME linux-amd64 ZIG_TARGET x86_64-linux-gnu)
#
#   target_link_libraries(myapp PRIVATE boo-vt-static-linux-amd64) # static
#   target_link_libraries(myapp PRIVATE boo-vt-linux-amd64)        # shared
#
# This handles zig discovery, build-type-to-optimize mapping, and output
# path conventions internally. Extra flags can be forwarded with ZIG_FLAGS:
#
#   boo_vt_add_target(NAME linux-amd64 ZIG_TARGET x86_64-linux-gnu
#                         ZIG_FLAGS -Dsimd=false)
#
# See dist/cmake/README.md for more details, example/c-vt-cmake/ for a
# complete working example, and example/c-vt-cmake-cross/ for a cross-
# compilation example.

cmake_minimum_required(VERSION 3.19)
project(boo-vt VERSION 0.1.0 LANGUAGES C)

# --- Options ----------------------------------------------------------------

set(BOO_ZIG_BUILD_FLAGS "" CACHE STRING "Additional flags to pass to zig build")

# Map CMake build types to Zig optimization levels. The result is stored in
# _BOO_ZIG_OPT_FLAG so both the native build and boo_vt_add_target()
# can reuse it without duplicating the mapping logic.
set(_BOO_ZIG_OPT_FLAG "")
if(CMAKE_BUILD_TYPE)
    string(TOUPPER "${CMAKE_BUILD_TYPE}" _bt)
    if(_bt STREQUAL "RELEASE" OR _bt STREQUAL "MINSIZEREL" OR _bt STREQUAL "RELWITHDEBINFO")
        set(_BOO_ZIG_OPT_FLAG "-Doptimize=ReleaseFast")
    endif()
    unset(_bt)
endif()

if(_BOO_ZIG_OPT_FLAG)
    list(APPEND BOO_ZIG_BUILD_FLAGS "${_BOO_ZIG_OPT_FLAG}")
endif()

# --- Find Zig ----------------------------------------------------------------

find_program(ZIG_EXECUTABLE zig REQUIRED)
message(STATUS "Found zig: ${ZIG_EXECUTABLE}")

# --- Build via zig build -----------------------------------------------------

# The zig build installs into zig-out/ relative to the source tree.
set(ZIG_OUT_DIR "${CMAKE_CURRENT_SOURCE_DIR}/zig-out")

# Shared library names (zig build produces both shared and static).
if(APPLE)
    set(BOO_VT_LIBNAME "${CMAKE_SHARED_LIBRARY_PREFIX}boo-vt${CMAKE_SHARED_LIBRARY_SUFFIX}")
    set(BOO_VT_SONAME "${CMAKE_SHARED_LIBRARY_PREFIX}boo-vt.0${CMAKE_SHARED_LIBRARY_SUFFIX}")
    set(BOO_VT_REALNAME "${CMAKE_SHARED_LIBRARY_PREFIX}boo-vt.0.1.0${CMAKE_SHARED_LIBRARY_SUFFIX}")
elseif(WIN32)
    set(BOO_VT_LIBNAME "boo-vt.dll")
    set(BOO_VT_REALNAME "boo-vt.dll")
    set(BOO_VT_IMPLIB "boo-vt.lib")
else()
    set(BOO_VT_LIBNAME "${CMAKE_SHARED_LIBRARY_PREFIX}boo-vt${CMAKE_SHARED_LIBRARY_SUFFIX}")
    set(BOO_VT_SONAME "${CMAKE_SHARED_LIBRARY_PREFIX}boo-vt${CMAKE_SHARED_LIBRARY_SUFFIX}.0")
    set(BOO_VT_REALNAME "${CMAKE_SHARED_LIBRARY_PREFIX}boo-vt${CMAKE_SHARED_LIBRARY_SUFFIX}.0.1.0")
endif()

if(WIN32)
    set(BOO_VT_SHARED_LIBRARY "${ZIG_OUT_DIR}/bin/${BOO_VT_REALNAME}")
else()
    set(BOO_VT_SHARED_LIBRARY "${ZIG_OUT_DIR}/lib/${BOO_VT_REALNAME}")
endif()

# Static library name.
# On Windows, the static lib is named "boo-vt-static.lib" to avoid
# colliding with the DLL import library "boo-vt.lib".
if(WIN32)
    set(BOO_VT_STATIC_REALNAME "boo-vt-static.lib")
else()
    set(BOO_VT_STATIC_REALNAME "libboo-vt.a")
endif()
set(BOO_VT_STATIC_LIBRARY "${ZIG_OUT_DIR}/lib/${BOO_VT_STATIC_REALNAME}")

# Ensure the output directories exist so CMake doesn't reject the
# INTERFACE_INCLUDE_DIRECTORIES before the zig build has run.
file(MAKE_DIRECTORY "${ZIG_OUT_DIR}/include")

# Custom command: run zig build -Demit-lib-vt (produces both shared and static)
add_custom_command(
    OUTPUT "${BOO_VT_SHARED_LIBRARY}" "${BOO_VT_STATIC_LIBRARY}" "${ZIG_OUT_DIR}/lib/${BOO_VT_IMPLIB}"
    COMMAND "${ZIG_EXECUTABLE}" build -Demit-lib-vt ${BOO_ZIG_BUILD_FLAGS}
    WORKING_DIRECTORY "${CMAKE_CURRENT_SOURCE_DIR}"
    COMMENT "Building libboo-vt via zig build..."
    USES_TERMINAL
)

add_custom_target(zig_build_lib_vt ALL
    DEPENDS "${BOO_VT_SHARED_LIBRARY}" "${BOO_VT_STATIC_LIBRARY}"
)

# Tell CMake's clean target to also remove Zig's output directory.
set_property(DIRECTORY APPEND PROPERTY
    ADDITIONAL_CLEAN_FILES "${ZIG_OUT_DIR}"
)

# --- IMPORTED library targets ------------------------------------------------

# Shared
add_library(boo-vt SHARED IMPORTED GLOBAL)
set_target_properties(boo-vt PROPERTIES
    IMPORTED_LOCATION "${BOO_VT_SHARED_LIBRARY}"
    INTERFACE_INCLUDE_DIRECTORIES "${ZIG_OUT_DIR}/include"
)
if(APPLE)
    set_target_properties(boo-vt PROPERTIES
        IMPORTED_SONAME "@rpath/${BOO_VT_SONAME}"
    )
elseif(WIN32)
    set_target_properties(boo-vt PROPERTIES
        IMPORTED_IMPLIB "${ZIG_OUT_DIR}/lib/${BOO_VT_IMPLIB}"
    )
else()
    set_target_properties(boo-vt PROPERTIES
        IMPORTED_SONAME "${BOO_VT_SONAME}"
    )
endif()
add_dependencies(boo-vt zig_build_lib_vt)

# Static
#
# On Linux and macOS, the static library is a fat archive that bundles
# the vendored SIMD dependencies (highway, simdutf). Consumers
# only need to link libc.
#
# On Windows, the SIMD dependencies are not bundled and must be linked
# separately.
#
# Building with -Dsimd=false removes all runtime dependencies.
add_library(boo-vt-static STATIC IMPORTED GLOBAL)
set_target_properties(boo-vt-static PROPERTIES
    IMPORTED_LOCATION "${BOO_VT_STATIC_LIBRARY}"
    INTERFACE_INCLUDE_DIRECTORIES "${ZIG_OUT_DIR}/include"
    INTERFACE_COMPILE_DEFINITIONS "BOO_STATIC"
)
if(WIN32)
    # On Windows, the Zig standard library uses NT API functions
    # (NtClose, NtCreateSection, etc.) and kernel32 functions that
    # consumers must link when using the static library.
    set_target_properties(boo-vt-static PROPERTIES
        INTERFACE_LINK_LIBRARIES "ntdll;kernel32"
    )
endif()
add_dependencies(boo-vt-static zig_build_lib_vt)

# --- Install ------------------------------------------------------------------

include(GNUInstallDirs)

# Install shared library
if(WIN32)
    # On Windows, install the DLL and PDB to bin/ and the import library to lib/
    install(FILES "${BOO_VT_SHARED_LIBRARY}" "${ZIG_OUT_DIR}/bin/boo-vt.pdb" TYPE BIN)
    install(FILES "${ZIG_OUT_DIR}/lib/${BOO_VT_IMPLIB}" TYPE LIB)
else()
    install(FILES "${BOO_VT_SHARED_LIBRARY}" TYPE LIB)
    # Install symlinks
    install(CODE "
        execute_process(COMMAND \${CMAKE_COMMAND} -E create_symlink
            \"${BOO_VT_REALNAME}\"
            \"\$ENV{DESTDIR}\${CMAKE_INSTALL_PREFIX}/${CMAKE_INSTALL_LIBDIR}/${BOO_VT_SONAME}\")
        execute_process(COMMAND \${CMAKE_COMMAND} -E create_symlink
            \"${BOO_VT_SONAME}\"
            \"\$ENV{DESTDIR}\${CMAKE_INSTALL_PREFIX}/${CMAKE_INSTALL_LIBDIR}/${BOO_VT_LIBNAME}\")
    ")
endif()

# Install static library
install(FILES "${BOO_VT_STATIC_LIBRARY}" TYPE LIB)

# Install headers
install(DIRECTORY "${ZIG_OUT_DIR}/include/boo" DESTINATION "${CMAKE_INSTALL_INCLUDEDIR}")

# --- CMake package config for find_package() ----------------------------------

include(CMakePackageConfigHelpers)

# Generate the config file
configure_package_config_file(
    "${CMAKE_CURRENT_SOURCE_DIR}/dist/cmake/boo-vt-config.cmake.in"
    "${CMAKE_CURRENT_BINARY_DIR}/boo-vt-config.cmake"
    INSTALL_DESTINATION "${CMAKE_INSTALL_LIBDIR}/cmake/boo-vt"
)

# Generate the version file
write_basic_package_version_file(
    "${CMAKE_CURRENT_BINARY_DIR}/boo-vt-config-version.cmake"
    VERSION "${PROJECT_VERSION}"
    COMPATIBILITY SameMajorVersion
)

# Install the config files
install(
    FILES
        "${CMAKE_CURRENT_BINARY_DIR}/boo-vt-config.cmake"
        "${CMAKE_CURRENT_BINARY_DIR}/boo-vt-config-version.cmake"
    DESTINATION "${CMAKE_INSTALL_LIBDIR}/cmake/boo-vt"
)

# --- Cross-compilation helper ------------------------------------------------
#
# For downstream projects that need to build libboo-vt for a specific
# Zig target triple. For native builds, use the IMPORTED targets above
# (boo-vt, boo-vt-static) directly.
#
# Usage (in a downstream CMakeLists.txt after FetchContent_MakeAvailable):
#
#   boo_vt_add_target(NAME linux-amd64 ZIG_TARGET x86_64-linux-gnu)
#
# Creates:
#   boo-vt-static-linux-amd64   (IMPORTED STATIC library)
#   boo-vt-linux-amd64          (IMPORTED SHARED library)
#
# Optional ZIG_FLAGS to pass additional flags to zig build:
#
#   boo_vt_add_target(NAME linux-amd64 ZIG_TARGET x86_64-linux-gnu
#                         ZIG_FLAGS -Dsimd=false)

function(boo_vt_add_target)
    cmake_parse_arguments(PARSE_ARGV 0 _GVT "" "NAME;ZIG_TARGET" "ZIG_FLAGS")

    if(NOT _GVT_NAME)
        message(FATAL_ERROR "boo_vt_add_target: NAME is required")
    endif()
    if(NOT _GVT_ZIG_TARGET)
        message(FATAL_ERROR "boo_vt_add_target: ZIG_TARGET is required")
    endif()

    set(_src_dir "${CMAKE_CURRENT_FUNCTION_LIST_DIR}")
    set(_prefix "${CMAKE_CURRENT_BINARY_DIR}/boo-${_GVT_NAME}")

    # Build flags
    set(_flags
        -Demit-lib-vt
        -Dtarget=${_GVT_ZIG_TARGET}
        --prefix "${_prefix}"
    )

    # Default to ReleaseFast when no build type is set. Debug builds enable
    # UBSan in zig, and the sanitizer runtime is not available for all
    # cross-compilation targets.
    if(_BOO_ZIG_OPT_FLAG)
        list(APPEND _flags "${_BOO_ZIG_OPT_FLAG}")
    else()
        list(APPEND _flags "-Doptimize=ReleaseFast")
    endif()

    if(_GVT_ZIG_FLAGS)
        list(APPEND _flags ${_GVT_ZIG_FLAGS})
    endif()

    # Output paths
    set(_include_dir "${_prefix}/include")

    if(_GVT_ZIG_TARGET MATCHES "windows")
        set(_static_lib "${_prefix}/lib/boo-vt-static.lib")
        set(_shared_lib "${_prefix}/bin/boo-vt.dll")
        set(_implib "${_prefix}/lib/boo-vt.lib")
    elseif(_GVT_ZIG_TARGET MATCHES "darwin|macos")
        set(_static_lib "${_prefix}/lib/libboo-vt.a")
        set(_shared_lib "${_prefix}/lib/libboo-vt.0.1.0.dylib")
    else()
        set(_static_lib "${_prefix}/lib/libboo-vt.a")
        set(_shared_lib "${_prefix}/lib/libboo-vt.so.0.1.0")
    endif()

    file(MAKE_DIRECTORY "${_include_dir}")

    # Custom command: invoke zig build
    add_custom_command(
        OUTPUT "${_static_lib}" "${_shared_lib}"
        COMMAND "${ZIG_EXECUTABLE}" build ${_flags}
        WORKING_DIRECTORY "${_src_dir}"
        COMMENT "Building libboo-vt for ${_GVT_ZIG_TARGET}..."
        USES_TERMINAL
    )

    set(_build_target "zig_build_lib_vt_${_GVT_NAME}")
    add_custom_target(${_build_target} ALL
        DEPENDS "${_static_lib}" "${_shared_lib}"
    )

    # Static target
    set(_static_target "boo-vt-static-${_GVT_NAME}")
    add_library(${_static_target} STATIC IMPORTED GLOBAL)
    set_target_properties(${_static_target} PROPERTIES
        IMPORTED_LOCATION "${_static_lib}"
        INTERFACE_INCLUDE_DIRECTORIES "${_include_dir}"
        INTERFACE_COMPILE_DEFINITIONS "BOO_STATIC"
    )
    if(_GVT_ZIG_TARGET MATCHES "windows")
        set_target_properties(${_static_target} PROPERTIES
            INTERFACE_LINK_LIBRARIES "ntdll;kernel32"
        )
    endif()
    add_dependencies(${_static_target} ${_build_target})

    # Shared target
    set(_shared_target "boo-vt-${_GVT_NAME}")
    add_library(${_shared_target} SHARED IMPORTED GLOBAL)
    set_target_properties(${_shared_target} PROPERTIES
        IMPORTED_LOCATION "${_shared_lib}"
        INTERFACE_INCLUDE_DIRECTORIES "${_include_dir}"
    )
    if(_GVT_ZIG_TARGET MATCHES "windows")
        set_target_properties(${_shared_target} PROPERTIES
            IMPORTED_IMPLIB "${_implib}"
        )
    elseif(_GVT_ZIG_TARGET MATCHES "darwin|macos")
        set_target_properties(${_shared_target} PROPERTIES
            IMPORTED_SONAME "@rpath/libboo-vt.0.dylib"
        )
    else()
        set_target_properties(${_shared_target} PROPERTIES
            IMPORTED_SONAME "libboo-vt.so.0"
        )
    endif()
    add_dependencies(${_shared_target} ${_build_target})
endfunction()
