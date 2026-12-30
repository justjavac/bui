#!/usr/bin/env python3
"""Checks `@style.Style` field coverage across the style pipeline and writes
`docs/style-reference.md`.

For every field declared in `rabbita/src/style/style.mbt` the script verifies that:
  1. it exists on `ComputedStyle` (or is a state-overlay patch: hover/active/
     focus/disabled),
  2. `apply_patch` in `computed.mbt` consumes it,
  3. at least one consumer references it (crater bridge, paint/text runtime, or
     animation interpolation).

`--check` fails if any field is unhandled or if the generated doc is stale.
"""

from __future__ import annotations

import argparse
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DOC = os.path.join(ROOT, "docs", "style-reference.md")

SRC = {
    "style": "rabbita/src/style/style.mbt",
    "computed": "rabbita/src/style/computed.mbt",
    "bridge": "rabbita/src/style/bridge.mbt",
    "anim": "rabbita/src/style/anim.mbt",
    "runtime": "rabbita/src/runtime.mbt",
    "text": "rabbita/src/text_layout.mbt",
    "types": "rabbita/src/style/types.mbt",
}

STATE_FIELDS = {"hover", "active", "focus", "disabled"}
COMPUTED_ALIAS = {"bg": "bg_paint", "radius": "border.radius"}
BUILDER_ALIAS = {
    "color": "fg",
    "bg": "bg / bg_paint",
    "font_weight": "font_weight / bold",
    "row_gap": "gap / gap_xy",
    "column_gap": "gap / gap_xy",
    "shadow": "shadow",
    "overflow_x": "overflow / overflow_xy",
    "overflow_y": "overflow / overflow_xy",
}
NOTES = {
    "hover": "State overlay (flags.hover)",
    "active": "State overlay (flags.active)",
    "focus": "State overlay (flags.focus)",
    "disabled": "State overlay (flags.disabled)",
    "transition": "Runtime transition declaration (anim_runtime)",
    "animation": "Runtime keyframe declaration (anim_runtime)",
    "shadow": "Outer and inset box_shadow (inset uses the upstream multi-ring model clipped to the padding box)",
    "bg": "Solid color / gradient (four-corner sampling for `raster.gradient`, approximate angle)",
    "color": "Text / inheritance",
    "opacity": "Per-primitive alpha approximation of group opacity (no offscreen compositing layer)",
    "overflow_x": "Layout mapping + subtree clipping + scroll container/scrollbar (Session scroll offset)",
    "overflow_y": "Layout mapping + subtree clipping + scroll container/scrollbar (Session scroll offset)",
    "pointer_events": "Hit testing ignores pointer-events:none",
    "visible": "Skips painting when visible=false",
    "z_index": "Stable painting order by z-index",
    "text_transform": "ASCII case mapping (preprocessing in layout_text)",
    "transform": "Offscreen layer + bilinear sampling via 2D/3D perspective homography inverse mapping",
    "filter": "Offscreen layer software filters (color matrix / Gaussian blur / drop shadow)",
    "transform_origin": "Transform origin (Dim percent/pixels, default center)",
    "perspective": "Parent 3D perspective distance (applies to child 3D transforms)",
    "corners": "Per-corner radius (approximate background/gradient/border/child clipping/shadow)",
    "clip_path": "Inset/Circle/Ellipse/Polygon layer alpha mask + hit testing",
    "mix_blend_mode": "Offscreen layer + 16 blend modes (blended against backdrop pixels)",
    "backdrop": "Background pixels inside the element box are filtered first (corner radius / clip-path mask + expanded margin)",
    "row_gap": "Shortcut for gap()/gap_xy()",
    "column_gap": "Shortcut for gap()/gap_xy()",
}


def read(rel: str) -> str:
    return open(os.path.join(ROOT, rel), encoding="utf-8").read()


def strip_mbt_comments(text: str) -> str:
    """Strip comments so doc/prose mentions never count as code consumer references."""
    return re.sub(r"/\*.*?\*/|^[ \t]*//[^\n]*", "", text, flags=re.S | re.M)


def parse_fields(text: str, struct: str) -> list[str]:
    m = re.search(rf"pub\(all\) struct {struct} \{{(.*?)\n\}}", text, re.S)
    if not m:
        raise SystemExit(f"struct {struct} not found")
    return re.findall(r"^\s*([a-z_][a-z0-9_]*)\s*:", m.group(1), re.M)


def analyze() -> list[dict]:
    style_txt = strip_mbt_comments(read(SRC["style"]))
    comp_txt = strip_mbt_comments(read(SRC["computed"]))
    bridge_txt = strip_mbt_comments(read(SRC["bridge"]))
    anim_txt = strip_mbt_comments(read(SRC["anim"]))
    runtime_txt = strip_mbt_comments(read(SRC["runtime"]))
    text_txt = strip_mbt_comments(read(SRC["text"]))
    fields = parse_fields(style_txt, "Style")
    comp_fields = set(parse_fields(comp_txt, "ComputedStyle"))
    builders = set(re.findall(r"pub fn Style::([a-z_][a-z0-9_]*)\(", style_txt))
    rows = []
    for f in fields:
        cfield = COMPUTED_ALIAS.get(f, f)
        if f in STATE_FIELDS:
            computed = True
        elif f in COMPUTED_ALIAS and cfield == "border.radius":
            computed = "border : Border" in comp_txt
        else:
            computed = cfield in comp_fields
        resolve = (f"p.{f}" in comp_txt) or (f in STATE_FIELDS and f"style.{f}" in comp_txt)
        # word search for consumers
        pat = re.compile(r"\b" + re.escape(cfield) + r"\b")
        layout = bool(pat.search(bridge_txt)) and f not in STATE_FIELDS
        paint = bool(pat.search(runtime_txt) or pat.search(text_txt)) and f not in STATE_FIELDS
        anim = bool(pat.search(anim_txt)) and f not in STATE_FIELDS
        consumer = layout or paint or anim or f in STATE_FIELDS
        builder = BUILDER_ALIAS.get(f, f if f in builders else "—")
        rows.append(
            {
                "field": f,
                "builder": builder,
                "computed": computed,
                "resolve": resolve,
                "layout": layout,
                "paint": paint or anim,
                "consumer": consumer,
                "ok": computed and resolve and consumer,
            }
        )
    return rows


def render(rows: list[dict]) -> str:
    ok_n = sum(1 for r in rows if r["ok"])
    core = [r for r in rows if r["field"] not in STATE_FIELDS]
    layout_n = sum(1 for r in core if r["layout"])
    paint_n = sum(1 for r in core if r["paint"])
    comp_ok = sum(1 for r in rows if r["computed"])
    res_ok = sum(1 for r in rows if r["resolve"])
    L = []
    L.append("# `@style` Style Field Reference (Style -> ComputedStyle -> Layout / Paint / Animation)")
    L.append("")
    L.append("Generated automatically by `python scripts/check_style_coverage.py --write`. Do not edit the tables by hand.")
    L.append("")
    L.append("## Coverage Overview")
    L.append("")
    L.append(f"- `Style` fields: **{len(rows)}**; corresponding `ComputedStyle` fields: {comp_ok}/{len(rows)}; resolved by `apply_patch`: {res_ok}/{len(rows)}; referenced by at least one consumer: {sum(1 for r in rows if r['consumer'])}/{len(rows)}.")
    L.append(f"- Layout mapping (crater-layout): {layout_n}/{len(core)}; paint/text/animation references: {paint_n}/{len(core)}; unhandled gaps: **{len(rows) - ok_n}**.")
    L.append("- Check command: `python scripts/check_style_coverage.py --check` (must pass in CI).")
    L.append("")
    L.append("## Field Table")
    L.append("")
    L.append("| Field | Style builder | ComputedStyle | apply_patch | Layout (crater) | Paint/Text/Anim | Notes |")
    L.append("|---|---|---|---|---|---|---|")
    for r in rows:
        note = NOTES.get(r["field"], "")
        y = lambda b: "✓" if b else "—"  # noqa: E731
        L.append(
            f"| `{r['field']}` | `{r['builder']}` | {y(r['computed'])} | {y(r['resolve'])} | {y(r['layout'])} | {y(r['paint'])} | {note} |"
        )
    L.append("")
    L.append("## Value Types and Semantics")
    L.append("")
    L.append("- **`Color`**: `rgb/rgba/hex/white/black/transparent/with_alpha`, 0-255 channels + alpha (0..1); interpolatable (per-channel sRGB).")
    L.append("- **`Dim`**: `Auto | Px(Double) | Percent(Double 0..100)`; percentages are divided by 100 when mapped to crater (crater uses 0..1); interpolates between matching units and switches discretely between mixed units.")
    L.append("- **`Paint`**: `Solid(Color)`, `LinearGradient(angle_deg, stops)`, `RadialGradient(cx_pct, cy_pct, radius_pct, stops)`; `Paint::sample(t)` interpolates linearly between stops. Linear gradients without rounded corners are approximated via four-corner `raster.gradient` sampling, while gradients with rounded corners or radial gradients use software per-pixel sampling (0deg = up, 90deg = right, radial 50% radius = half of the shorter side). Equal-length stop lists are interpolatable.")
    L.append("- **`Corners`**: `Corners::{new,all,zero}` plus `top_left/top_right/bottom_right/bottom_left/max/any/is_uniform`; `Style::corners(Corners)` / `.radius(r)` / `.corner_radius(tl,tr,br,bl)`. When `corners` is not explicitly set, it expands from `border.radius` with the same value on all four corners.")
    L.append("- **`ClipPath`**: `Inset(top,right,bottom,left,round?)`, `Circle(radius_pct,cx_pct?,cy_pct?)`, `Ellipse(rx_pct,ry_pct,cx_pct?,cy_pct?)`, `Polygon([(x_pct,y_pct)])` (percentages relative to the border box, circle radius normalized by `sqrt((w²+h²)/2)`); applies to the element and its subtree and participates in hit testing.")
    L.append("- **`Origin`**: `Origin::{center,top_left,top_right,bottom_left,bottom_right,px,percent,new}`; `Style::transform_origin(Origin)`. **`MixBlendMode`**: 16 CSS blend modes; `Style::mix_blend_mode(m)`. **`perspective`**: `Style::perspective(px)` on a parent applies to its children's 3D transforms.")
    L.append("- **`Edge`**: `all/xy/trbl/horizontal/vertical/zero`; `Border{width: Edge, color, radius}`; `Shadow{x,y,blur,spread,color,inset}`.")
    L.append("- **`Transform`**: `Transform::new/translate/translate_x/translate_y/translate_z/translate_3d/rotate/rotate_x/rotate_y/scale/scale_xy/scale_3d/skew/perspective/matrix/from_funcs/then`; the function list multiplies first in CSS order. `Transform::to_matrix(w, h)` returns a 2D affine `Matrix2D`, and `to_homography_origin(w, h, Origin)` / `to_homography(w, h)` return a full 3x3 projective `Homography` (supporting perspective/rotateX/rotateY/translateZ/scale3d; both `Matrix2D` and `Homography` provide `mul/apply/invert`). Percentage translations are relative to the element's own width and height. Style shorthands: `Style::{transform,translate,rotate,rotate_x,rotate_y,translate_z,translate_3d,scale,scale_xy,scale_3d,skew}`.")
    L.append("- **`Filter`**: `Blur/Brightness/Contrast/Grayscale/Sepia/Invert/Saturate/HueRotate/Opacity/DropShadow(Shadow)`; style methods `Style::{filter,filters,blur,brightness,contrast,grayscale,sepia,invert,saturate,hue_rotate,drop_shadow}` are applied sequentially on the same layer in declaration order.")
    L.append("- **`Theme`**: `dark()/light()` provide default background/foreground/border/font-size/font-family/line-height values; `resolve(style, parent?, theme?, flags?, anim?)` applies them in the order: theme defaults -> inherited text fields -> base style -> state overlays (hover->active->focus->disabled) -> animation patch.")
    L.append("- **Animation**: `Style::transition([Transition])` (property names matching `all/opacity/color/background(-color)/border-color/border-radius/border-corner-radius/width/height/padding/margin/font-size/line-height/letter-spacing/box-shadow/transform/transform-origin/filter/backdrop-filter/clip-path/mix-blend-mode/perspective`); `Style::animation(Animation)` / `.keyframes(Keyframes, ms)`; `Easing::{Linear,Ease,EaseIn,EaseOut,EaseInOut,CubicBezier,Steps}`; `AnimDirection::{Normal,Reverse,Alternate,AlternateReverse}`; `FillMode::{None,Forwards,Backwards,Both}`; `iterations < 0` means infinite iterations.")
    L.append("")
    L.append("## Known Limitations and Follow-Up")
    L.append("")
    L.append("- **Paint**: Solid/linear/radial gradient backgrounds, per-corner rounded rectangles, borders (per-side width + corner-radius difference masks), outer shadows and CSS `inset` box-shadows (multi-ring layers painted above the background inside the padding box, cached by geometry/style), per-primitive `opacity` alpha, sibling stacking by `z_index`, `overflow` subtree clipping (rounded mask when corners are rounded), scroll containers (`scroll/auto` + scrollbars + wheel/programmatic scrolling + inverse hit offset), `transform` (including projective homography sampling for 3D perspective/rotateX/Y and `transform-origin`), `filter` (blur/color matrix/drop-shadow), `backdrop-filter` (filters background pixels inside the box first, samples an expanded margin, and feathers by corner radius/clip-path), `clip-path` (inset/circle/ellipse/polygon), `mix-blend-mode` (16 modes), and `corners` per-corner radii are supported; hit testing applies matching inverse transform + clip-path + scroll offset. Remaining limitations: distinct per-side border colors/styles are not supported, multi-stop radial gradients are circle-only, `opacity` still approximates group opacity per primitive rather than compositing groups, and offscreen layers are allocated per node per frame (no cache reuse yet).")
    L.append("- **Layout**: Mapped through `mizchi/crater-layout`; inline text participates in flex/block layout but there is no full inline formatting context (baseline alignment, inline line-break fragment groups).")
    L.append("- **Text**: UAX#14 line breaking + whitespace modes + `letter_spacing` + `text_overflow: ellipsis` + ASCII `text_transform`; no bidirectional text, complex script shaping, or multi-font fallback.")
    L.append("- **Pseudo-classes / selectors**: No CSS selectors or cascade; state overlays are declared explicitly via `Style::hover/active/focus/disabled`, and styles are reused via MoonBit functions/constants.")
    L.append("")
    return "\n".join(L)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--write", action="store_true")
    ap.add_argument("--check", action="store_true")
    args = ap.parse_args()
    rows = analyze()
    bad = [r for r in rows if not r["ok"]]
    for r in bad:
        print(
            f"gap: {r['field']} computed={r['computed']} resolve={r['resolve']} consumer={r['consumer']}"
        )
    text = render(rows)
    if args.write:
        open(DOC, "w", encoding="utf-8", newline="\n").write(text)
        print(f"wrote {DOC} ({len(rows)} fields, {len(bad)} gaps)")
    if args.check:
        if bad:
            return 1
        cur = open(DOC, encoding="utf-8").read() if os.path.isfile(DOC) else ""
        if cur != text:
            print("docs/style-reference.md is out of date; run check_style_coverage.py --write")
            return 1
        print(f"check_style_coverage: OK ({len(rows)} fields, 0 gaps, doc in sync)")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
