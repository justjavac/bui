# `justjavac/bui/font_inter`

Optional built-in Inter font for BUI, packaged separately so applications that
do not use it carry no embedded font bytes.

- `install()` registers Inter regular (`wght=400`) and bold (`wght=700`) as the
  default UI face (`""` family). The `opsz` axis is preserved for optical sizing.
- Typical use: import `"justjavac/bui/font_inter" @font_inter` in `moon.pkg` and
  call `@font_inter.install()` once at startup before creating windows or
  headless sessions.
- The font data is the pinned upstream Inter variable font in
  `third_party/bui/gpu/extern/font_inter.h` (Inter, SIL Open Font License 1.1);
  the package registers it through `BUI_text_register_optional_inter_font` at
  `wght` 400 and 700 on the generic-sans default-face path, preserving
  FreeType's exact variable-font glyph rounding, the `opsz` optical-size axis,
  CSS generic-sans aliases (`Inter`, `sans-serif`, `system-ui`, Tk names) and
  synthesized italic.