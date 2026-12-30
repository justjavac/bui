# Build-time hook included through CMAKE_PROJECT_INCLUDE by scripts/build_kit.py.
#
# Keeps the two optional built-in assets out of the default C libraries without
# editing the curated third_party/bui snapshot:
#  - bui_gpu is compiled with BUI_NO_INTER, so gpu_raster.c omits the embedded
#    Inter variable font. The upstream gpu_raster.c is compiled through the
#    small build overlay scripts/cmake/bui_gpu_raster_optional.c, which adds
#    BUI_text_add_font_variable() so the justjavac/bui/font_inter MoonBit
#    subpackage can opt in with the original variable font at wght 400/700
#    (exact FreeType rounding, no pre-instanced static TTF).
#  - bui_kit omits intern/kit_icons_svg.c. The justjavac/bui/icons_blender
#    MoonBit subpackage carries the Blender SVG table; kit_draw.c gets a small
#    empty-table fallback from a forced include so default consumers still link
#    and optional consumers can provide the strong table.

add_compile_definitions(BUI_NO_INTER)

function(add_library)
  set(_bui_target)
  set(_bui_type)
  if(ARGC GREATER_EQUAL 2)
    set(_bui_target "${ARGV0}")
    set(_bui_type "${ARGV1}")
  endif()
  if(_bui_target STREQUAL "bui_gpu" AND _bui_type STREQUAL "STATIC")
    set(_bui_args ${ARGV})
    list(REMOVE_ITEM _bui_args "intern/gpu_raster.c")
    list(APPEND _bui_args "${BUI_GPU_RASTER_OVERLAY}")
    _add_library(${_bui_args})
    # The generated overlay lives under the build directory; let its quoted
    # "../extern/..." and "gpu_*.h" includes resolve from the upstream intern dir.
    target_include_directories(bui_gpu PRIVATE "${BUI_GPU_INTERN_INCLUDE}")
  elseif(_bui_target STREQUAL "bui_kit" AND _bui_type STREQUAL "STATIC")
    set(_bui_args ${ARGV})
    list(REMOVE_ITEM _bui_args "intern/kit_icons_svg.c")
    if(MSVC)
      set_source_files_properties(intern/kit_draw.c
        PROPERTIES COMPILE_OPTIONS "/FI${BUI_EMPTY_ICONS_FORCE_INCLUDE}")
    else()
      set_property(SOURCE intern/kit_draw.c APPEND PROPERTY COMPILE_OPTIONS
        "-include" "${BUI_EMPTY_ICONS_FORCE_INCLUDE}")
      list(APPEND _bui_args "${BUI_EMPTY_ICONS_FALLBACK_SRC}")
    endif()
    _add_library(${_bui_args})
  else()
    _add_library(${ARGV})
  endif()
endfunction()