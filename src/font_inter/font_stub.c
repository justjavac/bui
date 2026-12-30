/* Copyright 2026 The BUI Authors. SPDX-License-Identifier: GPL-2.0-or-later
 *
 * MoonBit native stub for justjavac/bui/font_inter.
 * Compiled only when that optional subpackage is imported. */

#include <moonbit.h>
#include <stdint.h>

#include "../../third_party/bui/gpu/extern/font_inter.h"

/* Added by the build-time gpu raster overlay (scripts/build_kit.py): registers
 * the original Inter variable font as the generic-sans default face pair. */
extern int BUI_text_register_optional_inter_font(const void *data, int len);

static int g_bui_inter_installed = 0;

MOONBIT_FFI_EXPORT int32_t mbx_bui_font_inter_install(void) {
  if (g_bui_inter_installed) return 1;
  if (!BUI_text_register_optional_inter_font(g_font_inter_variable,
                                             (int)sizeof(g_font_inter_variable))) {
    return 0;
  }
  g_bui_inter_installed = 1;
  return 1;
}