cmake_minimum_required(VERSION 3.20)
project(bui_oracle C CXX)

cmake_policy(SET CMP0091 NEW)
set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded")
set(CMAKE_C_STANDARD 11)

set(KIT_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/..")
set(KIT_BUILD "${KIT_ROOT}/build/kit-full" CACHE PATH "Path to built BUI kit directory")

# Works with both Ninja single-config layout (<sub>/libfoo.a or <sub>/bui_foo.lib)
# and multi-config MSBuild layout (<sub>/Release/bui_foo.lib).
foreach(comp kit api gpu core)
  find_library(BUI_${comp}_LIB
    NAMES bui_${comp}
    HINTS "${KIT_BUILD}/${comp}" "${KIT_BUILD}/${comp}/Release"
    NO_DEFAULT_PATH)
  if(NOT BUI_${comp}_LIB)
    message(FATAL_ERROR "Could not find bui_${comp} library under ${KIT_BUILD}/${comp}; run scripts/build_kit.py first")
  endif()
endforeach()

set(KIT_ARCHIVES ${BUI_kit_LIB} ${BUI_api_LIB} ${BUI_gpu_LIB} ${BUI_core_LIB})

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
  if(WIN32)
    target_link_libraries(${oracle} PRIVATE ${KIT_ARCHIVES} user32 gdi32 imm32)
  elseif(APPLE)
    target_link_libraries(${oracle} PRIVATE ${KIT_ARCHIVES} m pthread "-lc++" objc
      "-framework Cocoa" "-framework CoreGraphics" "-framework CoreFoundation"
      "-Wl,-weak_framework,AVFoundation"
      "-Wl,-weak_framework,CoreMedia"
      "-Wl,-weak_framework,CoreVideo"
      "-Wl,-weak_framework,AudioToolbox"
      "-Wl,-weak_framework,ImageIO")
  else()
    target_link_libraries(${oracle} PRIVATE
      "-Wl,--start-group" ${KIT_ARCHIVES} "-Wl,--end-group" m pthread dl stdc++)
  endif()
  if(MSVC)
    target_compile_options(${oracle} PRIVATE /utf-8)
  endif()
endforeach()
