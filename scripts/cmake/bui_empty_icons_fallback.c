/* Copyright 2026 The BUI Authors. SPDX-License-Identifier: GPL-2.0-or-later
 *
 * Weak empty Blender icon table for non-MSVC builds of libbui_kit. Kept in a
 * separate object so kit_draw.c itself only sees the normal extern declarations;
 * pulled in by the anchor reference injected by bui_empty_icons_include.h. When
 * justjavac/bui/icons_blender is linked, its strong table overrides these weak
 * definitions. */

#include "../../third_party/bui/kit/intern/kit_icons_svg.h"

/* Kept externally visible so the forced-include constructor can pull this
 * archive member out of libbui_kit on non-MSVC linkers. */
void mbx_bui_icons_anchor(void) {}

#if !defined(_MSC_VER)
__attribute__((weak)) const BKSvgIcon bk_svg_icons[1] = {{"", 0, ""}};
__attribute__((weak)) const int bk_svg_icon_count = 0;
#endif