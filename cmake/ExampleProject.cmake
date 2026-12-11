#-------------------------------------------------------------------------------
# ExampleProject.cmake
#
# Creates one CMake target per Visual Studio example project.  The .vcxproj
# file is the manifest of an example:
#
#   <ClCompile Include="..."/>            translation units of the example
#   <MASM Include="..."/>                 hand-written assembly sources
#   <EnableEnhancedInstructionSet>...     instruction set the example needs
#
# Reading that manifest keeps the CMake build in sync with the repository, so a
# new example needs no CMake change.
#-------------------------------------------------------------------------------

# Instruction-set levels, ordered by increasing CPU requirement.  The numbering
# is shared with cmake/host_isa_probe.cpp.
set(MPP_ISA_SSE2 0)
set(MPP_ISA_AVX 1)
set(MPP_ISA_AVX2 2)
set(MPP_ISA_AVX512 3)

# Display name of an instruction-set level.
function(mpp_isa_name level out_var)
    if(level EQUAL ${MPP_ISA_AVX512})
        set(name "AVX-512")
    elseif(level EQUAL ${MPP_ISA_AVX2})
        set(name "AVX2")
    elseif(level EQUAL ${MPP_ISA_AVX})
        set(name "AVX")
    else()
        set(name "SSE2")
    endif()
    set(${out_var} "${name}" PARENT_SCOPE)
endfunction()

# Collects the Include="..." values of all <item_tag> items in a .vcxproj.
function(mpp_extract_items xml item_tag out_var)
    string(REGEX MATCHALL "<${item_tag} Include=\"[^\"]+\"" entries "${xml}")
    set(items "")
    foreach(entry IN LISTS entries)
        string(REGEX REPLACE "^<${item_tag} Include=\"" "" item "${entry}")
        string(REGEX REPLACE "\"$" "" item "${item}")
        list(APPEND items "${item}")
    endforeach()
    set(${out_var} "${items}" PARENT_SCOPE)
endfunction()

function(mpp_add_example vcxproj)
    get_filename_component(example_dir "${vcxproj}" DIRECTORY)
    get_filename_component(target "${example_dir}" NAME)
    get_filename_component(chapter_dir "${example_dir}" DIRECTORY)
    get_filename_component(chapter "${chapter_dir}" NAME)
    file(RELATIVE_PATH example_rel "${PROJECT_SOURCE_DIR}" "${example_dir}")

    file(READ "${vcxproj}" xml)
    mpp_extract_items("${xml}" "ClCompile" cpp_items)
    mpp_extract_items("${xml}" "MASM" asm_items)

    if(NOT cpp_items)
        message(FATAL_ERROR "${example_rel}: no ClCompile items in ${target}.vcxproj")
    endif()

    set(sources "")
    foreach(item IN LISTS cpp_items asm_items)
        if(NOT EXISTS "${example_dir}/${item}")
            message(FATAL_ERROR "${example_rel}: '${item}' is listed in ${target}.vcxproj but does not exist")
        endif()
        list(APPEND sources "${example_dir}/${item}")
    endforeach()

    # Instruction set the example was written for; an unset
    # EnableEnhancedInstructionSet means plain x64 code (SSE2 baseline).  The
    # setting can differ between the Debug/Release and Win32/x64 configurations,
    # so the highest requirement of the project is used.
    set(isa_level ${MPP_ISA_SSE2})
    string(REGEX MATCHALL "<EnableEnhancedInstructionSet>[^<]+" isa_settings "${xml}")
    foreach(isa_setting IN LISTS isa_settings)
        string(REPLACE "<EnableEnhancedInstructionSet>" "" isa_setting "${isa_setting}")
        if(isa_setting STREQUAL "AdvancedVectorExtensions")
            set(setting_level ${MPP_ISA_AVX})
        elseif(isa_setting STREQUAL "AdvancedVectorExtensions2")
            set(setting_level ${MPP_ISA_AVX2})
        elseif(isa_setting STREQUAL "AdvancedVectorExtensions512")
            set(setting_level ${MPP_ISA_AVX512})
        else()
            message(FATAL_ERROR
                "${example_rel}: unsupported EnableEnhancedInstructionSet '${isa_setting}'")
        endif()
        if(setting_level GREATER isa_level)
            set(isa_level ${setting_level})
        endif()
    endforeach()

    if(isa_level EQUAL ${MPP_ISA_AVX})
        set(arch_option "/arch:AVX")
    elseif(isa_level EQUAL ${MPP_ISA_AVX2})
        set(arch_option "/arch:AVX2")
    elseif(isa_level EQUAL ${MPP_ISA_AVX512})
        set(arch_option "/arch:AVX512")
    else()
        set(arch_option "")
    endif()
    mpp_isa_name(${isa_level} isa_name)

    add_executable(${target} ${sources})
    target_include_directories(${target} PRIVATE
        "${example_dir}"
        "${PROJECT_SOURCE_DIR}/Include")

    if(arch_option)
        target_compile_options(${target} PRIVATE
            "$<$<COMPILE_LANGUAGE:CXX>:${arch_option}>")
    endif()

    if(asm_items)
        # ml64 does not receive target_include_directories; the assembly sources
        # use angle-bracket includes for the shared *.asmh headers.
        target_compile_options(${target} PRIVATE
            "$<$<COMPILE_LANGUAGE:ASM_MASM>:/I${PROJECT_SOURCE_DIR}/Include>")
    endif()

    # A few examples address static data with 32-bit absolute relocations, which
    # only link when the image is not large-address-aware; their project files
    # say so explicitly.
    if(xml MATCHES "<LargeAddressAware>false</LargeAddressAware>")
        target_link_options(${target} PRIVATE /LARGEADDRESSAWARE:NO)
    endif()

    set_target_properties(${target} PROPERTIES
        CXX_STANDARD 14
        CXX_STANDARD_REQUIRED ON
        CXX_EXTENSIONS OFF
        FOLDER "${chapter}"
        RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")

    # Every example is built; only those whose instruction set the host CPU and
    # operating system can execute become tests.
    set(runnable TRUE)
    if(MPP_ENABLE_TESTS)
        if(isa_level GREATER MPP_HOST_ISA_LEVEL)
            set(runnable FALSE)
            message(STATUS "Not runnable on this host (needs ${isa_name}): ${target}")
        else()
            add_test(NAME ${target} COMMAND ${target})
            set_tests_properties(${target} PROPERTIES
                WORKING_DIRECTORY "${example_dir}"
                TIMEOUT ${MPP_TEST_TIMEOUT}
                LABELS "example;isa-${isa_name}"
                # Several examples report a mismatch on stdout without changing
                # their exit code, so their output is part of the pass criterion.
                FAIL_REGULAR_EXPRESSION "failed;FAILED;exception;Exception")
        endif()
    endif()

    set_property(GLOBAL APPEND PROPERTY MPP_EXAMPLES "${target}|${isa_name}|${runnable}")
endfunction()

function(mpp_report_summary)
    get_property(examples GLOBAL PROPERTY MPP_EXAMPLES)
    list(LENGTH examples total)
    set(skipped 0)
    set(per_isa "")
    foreach(entry IN LISTS examples)
        string(REPLACE "|" ";" fields "${entry}")
        list(GET fields 1 isa_name)
        list(GET fields 2 runnable)
        list(FIND per_isa "${isa_name}" index)
        if(index EQUAL -1)
            list(APPEND per_isa "${isa_name}")
        endif()
        if(NOT runnable)
            math(EXPR skipped "${skipped} + 1")
        endif()
    endforeach()
    message(STATUS "")
    message(STATUS "Example projects: ${total}")
    message(STATUS "Instruction sets: ${per_isa}")
    if(skipped GREATER 0)
        message(STATUS "Not runnable on this host: ${skipped} (host supports ${MPP_HOST_ISA_NAME})")
    endif()
endfunction()

function(mpp_write_manifest path)
    get_property(examples GLOBAL PROPERTY MPP_EXAMPLES)
    set(lines "host_isa|${MPP_HOST_ISA_NAME}\n")
    foreach(entry IN LISTS examples)
        string(APPEND lines "example|${entry}\n")
    endforeach()
    file(WRITE "${path}" "${lines}")
endfunction()