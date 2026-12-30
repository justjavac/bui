/* Copyright 2026 The BUI Authors. SPDX-License-Identifier: GPL-2.0-or-later
 *
 * MoonBit native stub for justjavac/bui/icons_blender.
 * Compiled only when that optional subpackage is imported. Including the
 * generated table here defines the strong `bk_svg_icons` / `bk_svg_icon_count`
 * symbols that override the empty fallback in bui_kit. */

#include <moonbit.h>
#include <stdint.h>
#include <string.h>

#include "../../third_party/bui/kit/intern/kit_icons_svg.c"

static moonbit_string_t mbx_blender_utf8_to_moonbit(const char *u) {
  int32_t len = (int32_t)strlen(u);
  int32_t units = 0;
  for (int32_t i = 0; i < len;) {
    uint32_t c = (unsigned char)u[i];
    int adv = 1;
    if (c >= 0x80) {
      if ((c & 0xE0) == 0xC0 && i + 1 < len) {
        c = ((c & 0x1F) << 6) | ((unsigned char)u[i + 1] & 0x3F);
        adv = 2;
      } else if ((c & 0xF0) == 0xE0 && i + 2 < len) {
        c = ((c & 0x0F) << 12) | (((unsigned char)u[i + 1] & 0x3F) << 6) |
            ((unsigned char)u[i + 2] & 0x3F);
        adv = 3;
      } else if ((c & 0xF8) == 0xF0 && i + 3 < len) {
        c = ((c & 0x07) << 18) | (((unsigned char)u[i + 1] & 0x3F) << 12) |
            (((unsigned char)u[i + 2] & 0x3F) << 6) |
            ((unsigned char)u[i + 3] & 0x3F);
        adv = 4;
      }
    }
    units += (c >= 0x10000) ? 2 : 1;
    i += adv;
  }
  moonbit_string_t out = moonbit_make_string(units, 0);
  int32_t k = 0;
  for (int32_t i = 0; i < len;) {
    uint32_t c = (unsigned char)u[i];
    int adv = 1;
    if (c >= 0x80) {
      if ((c & 0xE0) == 0xC0 && i + 1 < len) {
        c = ((c & 0x1F) << 6) | ((unsigned char)u[i + 1] & 0x3F);
        adv = 2;
      } else if ((c & 0xF0) == 0xE0 && i + 2 < len) {
        c = ((c & 0x0F) << 12) | (((unsigned char)u[i + 1] & 0x3F) << 6) |
            ((unsigned char)u[i + 2] & 0x3F);
        adv = 3;
      } else if ((c & 0xF8) == 0xF0 && i + 3 < len) {
        c = ((c & 0x07) << 18) | (((unsigned char)u[i + 1] & 0x3F) << 12) |
            (((unsigned char)u[i + 2] & 0x3F) << 6) |
            ((unsigned char)u[i + 3] & 0x3F);
        adv = 4;
      }
    }
    if (c >= 0x10000) {
      c -= 0x10000;
      out[k++] = (uint16_t)(0xD800 + (c >> 10));
      out[k++] = (uint16_t)(0xDC00 + (c & 0x3FF));
    } else {
      out[k++] = (uint16_t)c;
    }
    i += adv;
  }
  return out;
}

static const BKSvgIcon *mbx_blender_icon(int32_t index) {
  if (index < 0 || index >= bk_svg_icon_count) return NULL;
  return &bk_svg_icons[index];
}

MOONBIT_FFI_EXPORT int32_t mbx_bui_icons_blender_count(void) {
  return bk_svg_icon_count;
}

MOONBIT_FFI_EXPORT int32_t mbx_bui_icons_blender_activate(void) {
  /* No runtime registration is needed: the strong symbol table in this object
   * is linked into the executable as soon as this function is referenced.
   * Returning the count lets callers verify the table is present. */
  return bk_svg_icon_count;
}

MOONBIT_FFI_EXPORT moonbit_string_t mbx_bui_icons_blender_name(int32_t index) {
  const BKSvgIcon *icon = mbx_blender_icon(index);
  return mbx_blender_utf8_to_moonbit(icon ? icon->name : "");
}

MOONBIT_FFI_EXPORT int32_t mbx_bui_icons_blender_kind(int32_t index) {
  const BKSvgIcon *icon = mbx_blender_icon(index);
  return icon ? icon->kind : 0;
}

MOONBIT_FFI_EXPORT moonbit_string_t mbx_bui_icons_blender_svg(int32_t index) {
  const BKSvgIcon *icon = mbx_blender_icon(index);
  return mbx_blender_utf8_to_moonbit(icon ? icon->svg : "");
}