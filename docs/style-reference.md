# `@style` Style Field Reference (Style -> ComputedStyle -> Layout / Paint / Animation)

Generated automatically by `python scripts/check_style_coverage.py --write`. Do not edit the tables by hand.

## Coverage Overview

- `Style` fields: **70**; corresponding `ComputedStyle` fields: 70/70; resolved by `apply_patch`: 70/70; referenced by at least one consumer: 70/70.
- Layout mapping (crater-layout): 53/66; paint/text/animation references: 66/66; unhandled gaps: **0**.
- Check command: `python scripts/check_style_coverage.py --check` (must pass in CI).

## Field Table

| Field | Style builder | ComputedStyle | apply_patch | Layout (crater) | Paint/Text/Anim | Notes |
|---|---|---|---|---|---|---|
| `display` | `display` | ✓ | ✓ | ✓ | ✓ |  |
| `position` | `position` | ✓ | ✓ | ✓ | ✓ |  |
| `z_index` | `z_index` | ✓ | ✓ | ✓ | ✓ | Stable painting order by z-index |
| `overflow_x` | `overflow / overflow_xy` | ✓ | ✓ | ✓ | ✓ | Layout mapping + subtree clipping + scroll container/scrollbar (Session scroll offset) |
| `overflow_y` | `overflow / overflow_xy` | ✓ | ✓ | ✓ | ✓ | Layout mapping + subtree clipping + scroll container/scrollbar (Session scroll offset) |
| `visible` | `visible` | ✓ | ✓ | ✓ | ✓ | Skips painting when visible=false |
| `pointer_events` | `pointer_events` | ✓ | ✓ | ✓ | ✓ | Hit testing ignores pointer-events:none |
| `width` | `width` | ✓ | ✓ | ✓ | ✓ |  |
| `height` | `height` | ✓ | ✓ | ✓ | ✓ |  |
| `min_width` | `min_width` | ✓ | ✓ | ✓ | ✓ |  |
| `min_height` | `min_height` | ✓ | ✓ | ✓ | ✓ |  |
| `max_width` | `max_width` | ✓ | ✓ | ✓ | ✓ |  |
| `max_height` | `max_height` | ✓ | ✓ | ✓ | ✓ |  |
| `padding` | `padding` | ✓ | ✓ | ✓ | ✓ |  |
| `margin` | `margin` | ✓ | ✓ | ✓ | ✓ |  |
| `box_sizing` | `box_sizing` | ✓ | ✓ | ✓ | ✓ |  |
| `aspect_ratio` | `aspect_ratio` | ✓ | ✓ | ✓ | ✓ |  |
| `direction` | `direction` | ✓ | ✓ | ✓ | ✓ |  |
| `wrap` | `wrap` | ✓ | ✓ | ✓ | ✓ |  |
| `justify` | `justify` | ✓ | ✓ | ✓ | ✓ |  |
| `align` | `align` | ✓ | ✓ | ✓ | ✓ |  |
| `align_content` | `align_content` | ✓ | ✓ | ✓ | ✓ |  |
| `align_self` | `align_self` | ✓ | ✓ | ✓ | ✓ |  |
| `row_gap` | `gap / gap_xy` | ✓ | ✓ | ✓ | ✓ | Shortcut for gap()/gap_xy() |
| `column_gap` | `gap / gap_xy` | ✓ | ✓ | ✓ | ✓ | Shortcut for gap()/gap_xy() |
| `grow` | `grow` | ✓ | ✓ | ✓ | ✓ |  |
| `shrink` | `shrink` | ✓ | ✓ | ✓ | ✓ |  |
| `basis` | `basis` | ✓ | ✓ | ✓ | ✓ |  |
| `order` | `order` | ✓ | ✓ | ✓ | ✓ |  |
| `grid_template_columns` | `grid_template_columns` | ✓ | ✓ | ✓ | ✓ |  |
| `grid_template_rows` | `grid_template_rows` | ✓ | ✓ | ✓ | ✓ |  |
| `grid_auto_rows` | `grid_auto_rows` | ✓ | ✓ | ✓ | ✓ |  |
| `grid_auto_columns` | `grid_auto_columns` | ✓ | ✓ | ✓ | ✓ |  |
| `grid_column` | `grid_column` | ✓ | ✓ | ✓ | ✓ |  |
| `grid_row` | `grid_row` | ✓ | ✓ | ✓ | ✓ |  |
| `top` | `top` | ✓ | ✓ | ✓ | ✓ |  |
| `right` | `right` | ✓ | ✓ | ✓ | ✓ |  |
| `bottom` | `bottom` | ✓ | ✓ | ✓ | ✓ |  |
| `left` | `left` | ✓ | ✓ | ✓ | ✓ |  |
| `bg` | `bg / bg_paint` | ✓ | ✓ | ✓ | ✓ | Solid color / gradient (four-corner sampling for `raster.gradient`, approximate angle) |
| `opacity` | `opacity` | ✓ | ✓ | ✓ | ✓ | Per-primitive alpha approximation of group opacity (no offscreen compositing layer) |
| `border` | `border` | ✓ | ✓ | ✓ | ✓ |  |
| `radius` | `radius` | ✓ | ✓ | — | ✓ |  |
| `shadow` | `shadow` | ✓ | ✓ | ✓ | ✓ | Outer and inset box_shadow (inset uses the upstream multi-ring model clipped to the padding box) |
| `color` | `fg` | ✓ | ✓ | ✓ | ✓ | Text / inheritance |
| `font_size` | `font_size` | ✓ | ✓ | ✓ | ✓ |  |
| `font_weight` | `font_weight / bold` | ✓ | ✓ | ✓ | ✓ |  |
| `font_family` | `font_family` | ✓ | ✓ | ✓ | ✓ |  |
| `italic` | `italic` | ✓ | ✓ | — | ✓ |  |
| `underline` | `underline` | ✓ | ✓ | ✓ | ✓ |  |
| `line_height` | `line_height` | ✓ | ✓ | ✓ | ✓ |  |
| `letter_spacing` | `letter_spacing` | ✓ | ✓ | ✓ | ✓ |  |
| `text_align` | `text_align` | ✓ | ✓ | ✓ | ✓ |  |
| `white_space` | `white_space` | ✓ | ✓ | ✓ | ✓ |  |
| `text_overflow` | `text_overflow` | ✓ | ✓ | ✓ | ✓ |  |
| `text_transform` | `text_transform` | ✓ | ✓ | — | ✓ | ASCII case mapping (preprocessing in layout_text) |
| `hover` | `hover` | ✓ | ✓ | — | — | State overlay (flags.hover) |
| `active` | `active` | ✓ | ✓ | — | — | State overlay (flags.active) |
| `focus` | `focus` | ✓ | ✓ | — | — | State overlay (flags.focus) |
| `disabled` | `disabled` | ✓ | ✓ | — | — | State overlay (flags.disabled) |
| `transition` | `transition` | ✓ | ✓ | — | ✓ | Runtime transition declaration (anim_runtime) |
| `animation` | `animation` | ✓ | ✓ | — | ✓ | Runtime keyframe declaration (anim_runtime) |
| `transform` | `transform` | ✓ | ✓ | — | ✓ | Offscreen layer + bilinear sampling via 2D/3D perspective homography inverse mapping |
| `filter` | `filter` | ✓ | ✓ | — | ✓ | Offscreen layer software filters (color matrix / Gaussian blur / drop shadow) |
| `corners` | `corners` | ✓ | ✓ | — | ✓ | Per-corner radius (approximate background/gradient/border/child clipping/shadow) |
| `transform_origin` | `transform_origin` | ✓ | ✓ | — | ✓ | Transform origin (Dim percent/pixels, default center) |
| `perspective` | `perspective` | ✓ | ✓ | — | ✓ | Parent 3D perspective distance (applies to child 3D transforms) |
| `clip_path` | `clip_path` | ✓ | ✓ | — | ✓ | Inset/Circle/Ellipse/Polygon layer alpha mask + hit testing |
| `mix_blend_mode` | `mix_blend_mode` | ✓ | ✓ | — | ✓ | Offscreen layer + 16 blend modes (blended against backdrop pixels) |
| `backdrop` | `—` | ✓ | ✓ | — | ✓ | Background pixels inside the element box are filtered first (corner radius / clip-path mask + expanded margin) |

## Value Types and Semantics

- **`Color`**: `rgb/rgba/hex/white/black/transparent/with_alpha`, 0-255 channels + alpha (0..1); interpolatable (per-channel sRGB).
- **`Dim`**: `Auto | Px(Double) | Percent(Double 0..100)`; percentages are divided by 100 when mapped to crater (crater uses 0..1); interpolates between matching units and switches discretely between mixed units.
- **`Paint`**: `Solid(Color)`, `LinearGradient(angle_deg, stops)`, `RadialGradient(cx_pct, cy_pct, radius_pct, stops)`; `Paint::sample(t)` interpolates linearly between stops. Linear gradients without rounded corners are approximated via four-corner `raster.gradient` sampling, while gradients with rounded corners or radial gradients use software per-pixel sampling (0deg = up, 90deg = right, radial 50% radius = half of the shorter side). Equal-length stop lists are interpolatable.
- **`Corners`**: `Corners::{new,all,zero}` plus `top_left/top_right/bottom_right/bottom_left/max/any/is_uniform`; `Style::corners(Corners)` / `.radius(r)` / `.corner_radius(tl,tr,br,bl)`. When `corners` is not explicitly set, it expands from `border.radius` with the same value on all four corners.
- **`ClipPath`**: `Inset(top,right,bottom,left,round?)`, `Circle(radius_pct,cx_pct?,cy_pct?)`, `Ellipse(rx_pct,ry_pct,cx_pct?,cy_pct?)`, `Polygon([(x_pct,y_pct)])` (percentages relative to the border box, circle radius normalized by `sqrt((w²+h²)/2)`); applies to the element and its subtree and participates in hit testing.
- **`Origin`**: `Origin::{center,top_left,top_right,bottom_left,bottom_right,px,percent,new}`; `Style::transform_origin(Origin)`. **`MixBlendMode`**: 16 CSS blend modes; `Style::mix_blend_mode(m)`. **`perspective`**: `Style::perspective(px)` on a parent applies to its children's 3D transforms.
- **`Edge`**: `all/xy/trbl/horizontal/vertical/zero`; `Border{width: Edge, color, radius}`; `Shadow{x,y,blur,spread,color,inset}`.
- **`Transform`**: `Transform::new/translate/translate_x/translate_y/translate_z/translate_3d/rotate/rotate_x/rotate_y/scale/scale_xy/scale_3d/skew/perspective/matrix/from_funcs/then`; the function list multiplies first in CSS order. `Transform::to_matrix(w, h)` returns a 2D affine `Matrix2D`, and `to_homography_origin(w, h, Origin)` / `to_homography(w, h)` return a full 3x3 projective `Homography` (supporting perspective/rotateX/rotateY/translateZ/scale3d; both `Matrix2D` and `Homography` provide `mul/apply/invert`). Percentage translations are relative to the element's own width and height. Style shorthands: `Style::{transform,translate,rotate,rotate_x,rotate_y,translate_z,translate_3d,scale,scale_xy,scale_3d,skew}`.
- **`Filter`**: `Blur/Brightness/Contrast/Grayscale/Sepia/Invert/Saturate/HueRotate/Opacity/DropShadow(Shadow)`; style methods `Style::{filter,filters,blur,brightness,contrast,grayscale,sepia,invert,saturate,hue_rotate,drop_shadow}` are applied sequentially on the same layer in declaration order.
- **`Theme`**: `dark()/light()` provide default background/foreground/border/font-size/font-family/line-height values; `resolve(style, parent?, theme?, flags?, anim?)` applies them in the order: theme defaults -> inherited text fields -> base style -> state overlays (hover->active->focus->disabled) -> animation patch.
- **Animation**: `Style::transition([Transition])` (property names matching `all/opacity/color/background(-color)/border-color/border-radius/border-corner-radius/width/height/padding/margin/font-size/line-height/letter-spacing/box-shadow/transform/transform-origin/filter/backdrop-filter/clip-path/mix-blend-mode/perspective`); `Style::animation(Animation)` / `.keyframes(Keyframes, ms)`; `Easing::{Linear,Ease,EaseIn,EaseOut,EaseInOut,CubicBezier,Steps}`; `AnimDirection::{Normal,Reverse,Alternate,AlternateReverse}`; `FillMode::{None,Forwards,Backwards,Both}`; `iterations < 0` means infinite iterations.

## Known Limitations and Follow-Up

- **Paint**: Solid/linear/radial gradient backgrounds, per-corner rounded rectangles, borders (per-side width + corner-radius difference masks), outer shadows and CSS `inset` box-shadows (multi-ring layers painted above the background inside the padding box, cached by geometry/style), per-primitive `opacity` alpha, sibling stacking by `z_index`, `overflow` subtree clipping (rounded mask when corners are rounded), scroll containers (`scroll/auto` + scrollbars + wheel/programmatic scrolling + inverse hit offset), `transform` (including projective homography sampling for 3D perspective/rotateX/Y and `transform-origin`), `filter` (blur/color matrix/drop-shadow), `backdrop-filter` (filters background pixels inside the box first, samples an expanded margin, and feathers by corner radius/clip-path), `clip-path` (inset/circle/ellipse/polygon), `mix-blend-mode` (16 modes), and `corners` per-corner radii are supported; hit testing applies matching inverse transform + clip-path + scroll offset. Remaining limitations: distinct per-side border colors/styles are not supported, multi-stop radial gradients are circle-only, `opacity` still approximates group opacity per primitive rather than compositing groups, and offscreen layers are allocated per node per frame (no cache reuse yet).
- **Layout**: Mapped through `mizchi/crater-layout`; inline text participates in flex/block layout but there is no full inline formatting context (baseline alignment, inline line-break fragment groups).
- **Text**: UAX#14 line breaking + whitespace modes + `letter_spacing` + `text_overflow: ellipsis` + ASCII `text_transform`; no bidirectional text, complex script shaping, or multi-font fallback.
- **Pseudo-classes / selectors**: No CSS selectors or cascade; state overlays are declared explicitly via `Style::hover/active/focus/disabled`, and styles are reused via MoonBit functions/constants.
