# `justjavac/bui/icons_blender`

Optional built-in Blender SVG icon table (781 icons, GPL-2.0-or-later) packaged
separately so applications that do not use it carry none of the SVG strings.

- `install()` links and activates the table for `@kit.icon_id`,
  `@kit.icon_name`, `@kit.icon_list_count` and `@kit.icon_list_name`. Call it
  once at startup before using Blender icon names with kit.
- Direct data APIs: `count()`, `name(i)`, `kind(i)`, `svg(i)`, `find(name)`,
  `names()`, `all()`. `kind` is one of `ICON_KIND_*` (`-1` colored, `0` mono,
  `1..8` theme-tinted groups).
- The table is generated upstream from `third_party/bui/kit/intern/kit_icons_svg.c`;
  `docs/icons-gallery.html` previews every icon grouped by kind.
- Without this package, kit's own vector icons remain available and Blender
  icon names resolve to `0` / no icon.