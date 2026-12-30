/* Copyright 2026 The BUI Authors. SPDX-License-Identifier: GPL-2.0-or-later
 *
 * Forced include for kit/intern/kit_draw.c when bui_kit is built without
 * kit/intern/kit_icons_svg.c. Provides an empty icon table by default; linking
 * the optional justjavac/bui/icons_blender package provides a strong table and
 * overrides this fallback at link time. */

#ifdef _MSC_VER

#include "kit_icons_svg.h"

const BKSvgIcon mbx_bui_empty_svg_icons[1] = {{"", 0, ""}};
const int mbx_bui_empty_svg_icon_count = 0;
#pragma comment(linker, "/alternatename:bk_svg_icons=mbx_bui_empty_svg_icons")
#pragma comment(linker, "/alternatename:bk_svg_icon_count=mbx_bui_empty_svg_icon_count")

#else

/* Pull scripts/cmake/bui_empty_icons_fallback.c out of libbui_kit through a
 * real relocation in a constructor; that object then supplies the weak empty
 * table, while kit_draw.c itself keeps only the normal extern declarations so
 * optimizing compilers cannot fold the fallback count into 0. */
extern void mbx_bui_icons_anchor(void);
static void __attribute__((constructor, used)) mbx_bui_icons_anchor_ctor(void)
{
  mbx_bui_icons_anchor();
}

#endif