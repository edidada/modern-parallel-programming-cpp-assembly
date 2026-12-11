#-------------------------------------------------------------------------------
# Modern Parallel Programming with C++ and Assembly Language
#
# Top-level CMake build for the example programs of the book.  Each example is
# described by its Visual Studio project file; cmake/ExampleProject.cmake turns
# that manifest into a CMake executable target and (optionally) a CTest test.
#
# Typical use, Visual Studio 2022, x64:
#
#   cmake -S . -B build -G "Visual Studio 17 2022" -A x64
#   cmake --build build --config Release --parallel
#   ctest --test-dir build -C Release --output-on-failure
#-------------------------------------------------------------------------------

cmake_minimum_required(VERSION 3.21)

project(modern_parallel_programming_cpp_assembly
    DESCRIPTION "Example programs for Modern Parallel Programming with C++ and Assembly Language"
    LANGUAGES CXX)

if(NOT MSVC)
    message(FATAL_ERROR
        "The examples use MSVC intrinsics and Microsoft MASM syntax, so a Windows "
        "toolchain is required (Visual Studio 2022 with the C++ desktop workload).")
endif()

# MASM assembles the hand-written *.asm sources of the examples.
enable_language(ASM_MASM)

list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")
include(ExampleProject)
include(DetectHostIsa)

option(MPP_ENABLE_TESTS "Register every example that the host can execute with CTest" ON)
option(MPP_DETECT_HOST_ISA "Probe the host CPU for AVX/AVX2/AVX-512 support" ON)
set(MPP_TEST_TIMEOUT 600 CACHE STRING "CTest timeout for a single example in seconds")

if(MPP_ENABLE_TESTS)
    enable_testing()
endif()

if(MPP_DETECT_HOST_ISA)
    mpp_detect_host_isa(MPP_HOST_ISA_LEVEL)
else()
    set(MPP_HOST_ISA_LEVEL ${MPP_ISA_AVX512})
    mpp_isa_name(${MPP_HOST_ISA_LEVEL} MPP_HOST_ISA_NAME)
    message(STATUS "Host CPU probe disabled, assuming ${MPP_HOST_ISA_NAME}")
endif()
message(STATUS "Host instruction set: ${MPP_HOST_ISA_NAME}")

file(GLOB example_projects RELATIVE "${CMAKE_CURRENT_SOURCE_DIR}"
    "Chapter*/*/*.vcxproj"
    "AppendixA/*/*.vcxproj")
list(SORT example_projects)

if(NOT example_projects)
    message(FATAL_ERROR "No example projects (*.vcxproj) were found")
endif()

foreach(example_project IN LISTS example_projects)
    mpp_add_example("${CMAKE_CURRENT_SOURCE_DIR}/${example_project}")
endforeach()

if(MPP_ENABLE_TESTS)
    # Ch06_05 reads the result images written by Ch06_03 and Ch06_04.
    if(TARGET Ch06_05 AND TARGET Ch06_03 AND TARGET Ch06_04)
        set_tests_properties(Ch06_05 PROPERTIES DEPENDS "Ch06_03;Ch06_04")
    endif()
endif()

mpp_report_summary()
mpp_write_manifest("${CMAKE_BINARY_DIR}/mpp-examples.txt")