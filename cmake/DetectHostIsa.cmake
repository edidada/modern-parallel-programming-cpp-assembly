#-------------------------------------------------------------------------------
# DetectHostIsa.cmake
#
# Compiles and runs cmake/host_isa_probe.cpp at configure time to find the
# highest instruction set the host CPU and operating system can execute:
#
#   0 = SSE2 (x64 baseline), 1 = AVX, 2 = AVX2, 3 = AVX-512 (F/DQ/BW/VL)
#
# The result only decides which examples are executed; all of them are built.
#-------------------------------------------------------------------------------

set(MPP_HOST_ISA_PROBE_SOURCE "${CMAKE_CURRENT_LIST_DIR}/host_isa_probe.cpp")

function(mpp_detect_host_isa out_var)
    try_run(run_result compile_result
        "${CMAKE_BINARY_DIR}/host-isa-probe"
        "${MPP_HOST_ISA_PROBE_SOURCE}"
        COMPILE_OUTPUT_VARIABLE compile_output
        RUN_OUTPUT_VARIABLE probe_output)

    if(NOT compile_result)
        message(FATAL_ERROR
            "The host instruction set probe (${MPP_HOST_ISA_PROBE_SOURCE}) failed to compile:\n"
            "${compile_output}")
    endif()
    if(NOT run_result MATCHES "^[0-9]+$")
        message(FATAL_ERROR "The host instruction set probe failed to run: ${run_result}")
    endif()

    set(MPP_HOST_ISA_LEVEL ${run_result})
    mpp_isa_name(${MPP_HOST_ISA_LEVEL} MPP_HOST_ISA_NAME)
    string(STRIP "${probe_output}" probe_output)
    message(STATUS "Host CPU probe: ${probe_output}")

    set(${out_var} ${MPP_HOST_ISA_LEVEL} PARENT_SCOPE)
    set(MPP_HOST_ISA_NAME "${MPP_HOST_ISA_NAME}" PARENT_SCOPE)
endfunction()