cmake_minimum_required(VERSION 3.20)
project(bui_oracle C)

cmake_policy(SET CMP0091 NEW)
set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded")
set(CMAKE_C_STANDARD 11)

set(KIT_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/..")

if(WIN32)
  set(KIT_LIBS
    "${KIT_ROOT}/build/kit-full/kit/Release/bui_kit.lib"
    "${KIT_ROOT}/build/kit-full/api/Release/bui_api.lib"
    "${KIT_ROOT}/build/kit-full/gpu/Release/bui_gpu.lib"
    "${KIT_ROOT}/build/kit-full/core/Release/bui_core.lib"
    user32 gdi32 imm32)
else()
  set(KIT_LIBS
    "${KIT_ROOT}/build/kit-full/kit/libbui_kit.a"
    "${KIT_ROOT}/build/kit-full/api/libbui_api.a"
    "${KIT_ROOT}/build/kit-full/gpu/libbui_gpu.a"
    "${KIT_ROOT}/build/kit-full/core/libbui_core.a"
    m pthread dl)
endif()

# One oracle executable per MoonBit example under src/examples/ (the C source
# mirrors the example's calls against the kit C API and prints/writes the same
# summary and PPM; scripts/check_oracle.py compares them byte for byte).
foreach(oracle kit_hello kit_headless kit_gallery kit_canvas kit_custom kit_screen)
  add_executable(${oracle} ${oracle}.c)
  target_include_directories(${oracle} PRIVATE
    "${CMAKE_CURRENT_SOURCE_DIR}"
    "${KIT_ROOT}/third_party/bui/kit/include"
    "${KIT_ROOT}/third_party/bui/gpu/include"
    "${KIT_ROOT}/third_party/bui/core/include")
  target_link_libraries(${oracle} PRIVATE ${KIT_LIBS})
  if(MSVC)
    target_compile_options(${oracle} PRIVATE /utf-8)
  endif()
endforeach()
