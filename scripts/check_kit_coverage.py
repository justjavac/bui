#!/usr/bin/env python3
"""K12: every @bui C symbol is either wrapped by @kit or excluded with a reason.

Inputs:
  scripts/api_spec.json      the 448 C functions of the four public headers
  src/kit/*.mbt              (non-test) module sources, scanned for `@bui.<name>`
  docs/kit-coverage.md       generated concept matrix + per-symbol table
                             (written by --write, verified by --check)

Excluded symbols (KIT_PLAN.md appendix B) are listed below with their reason;
the Android embedding entry points are not in api_spec at all. Every other C
function must be reachable from a @kit module (through its @bui binding, or one
of the documented manual-wrapper aliases).

Usage:
  python scripts/check_kit_coverage.py [--write | --check]
"""

from __future__ import annotations

import json
import re
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
API = json.load(open(os.path.join(ROOT, "scripts", "api_spec.json"), encoding="utf-8"))

EXCLUDED = {
    # api/bui_c_api.h render-sink layer (another layer, @bui has it)
    "bui_get_version": "versioning: @kit.version has the same values",
    "bui_version_string": "versioning: @kit.version_string",
    "bui_set_render_sink": "render sink layer: bound in @bui, not part of kit widgets",
    "bui_get_render_sink": "render sink layer: bound in @bui, not part of kit widgets",
    "bui_set_viewport": "render sink layer: bound in @bui, not part of kit widgets",
    # raw host pointer hooks (C bindings only)
    "BK_node_set_ref": "raw void* host ref hook: @kit uses integer tokens",
    "BK_node_ref": "raw void* host ref hook: @kit uses integer tokens",
    "BK_node_set_borrowed_ref": "raw void* borrowed ref hook: @kit uses integer tokens",
    "BK_node_borrowed_ref": "raw void* borrowed ref hook: @kit uses integer tokens",
    "BK_tree_item_set_ref": "raw void* host ref hook: @kit hides item refs",
    "BK_tree_item_ref": "raw void* host ref hook: @kit hides item refs",
    "BK_set_ref_hooks": "raw host ref hooks: @bui installs its own records",
    # native window handle
    "BK_window_handle": "native HWND/X11/NSWindow pointer: @bui escape hatch only",
}

# C symbol -> @bui function the module actually calls where it differs from the
# plain short name (strip BUI_/BK_).
ALIASES = {
    "BK_tween": "tween_node",
    "BK_canvas_set_item": "canvas_apply_item",
    "BK_canvas_add_item": "canvas_apply_item",
    "BK_canvas_put_item": "canvas_apply_item",
    "BK_file_dialog_free": "file_dialog",
    "BUI_pixmap_read": "pixmap_read_rgba",
    "BK_window_set_stop_check": "window_set_stop_check",
    "BK_window_wake_init": "window_wake_init",
    # Hand-written @bui wrappers in src/manual_*.mbt (wrap manual C helpers
    # `mbx_*` in src/wrapper_manual.c that call the C symbol). Verified chain.
    "BK_timeline": "timeline_with_events",
    "BUI_raster_image": "raster_image_pixels",
    "BUI_raster_mesh": "raster_mesh_arrays",
    "BUI_raster_widget": "raster_widget_opts",
    "BUI_texture_create": "texture_create_nullable",
}

# C symbols for which no @bui call appears in a module but @kit wraps the
# feature through another documented entry (manual helper names).
MANUAL_ENTRIES = {}


def short(name: str) -> str:
    if name.startswith("BUI_"):
        return name[4:]
    if name.startswith("BK_"):
        return name[3:]
    return name


def main() -> int:
    kit_dir = os.path.join(ROOT, "src", "kit")
    mods = {}
    for n in sorted(os.listdir(kit_dir)):
        if n.endswith(".mbt") and not n.endswith("_test.mbt"):
            raw = open(os.path.join(kit_dir, n), encoding="utf-8").read()
            # Strip full-line comments so doc examples are never counted as calls.
            mods[n] = re.sub(r"(?m)^[ \t]*//.*$", "", raw)

    mapped = {}
    missing = []
    for fn in API:
        name = fn["name"]
        if name in EXCLUDED:
            mapped[name] = ("excluded", EXCLUDED[name])
            continue
        key = ALIASES.get(name, MANUAL_ENTRIES.get(name, short(name)))
        # Word boundary after binding name: `@bui.raster_image_pixels` must not
        # count for `BUI_raster_image` unless listed explicitly in ALIASES.
        pat = re.compile(r"@bui\." + re.escape(key) + r"(?![A-Za-z0-9_])")
        found = None
        for mod, text in mods.items():
            if pat.search(text):
                found = mod
                break
        if found is None:
            missing.append(name)
        else:
            mapped[name] = ("module", found)

    wrapped = sum(1 for v in mapped.values() if v[0] == "module")
    excluded = sum(1 for v in mapped.values() if v[0] == "excluded")
    print(f"check_kit_coverage: wrapped={wrapped} excluded={excluded} missing={len(missing)} (of {len(API)})")

    test_files = [n for n in os.listdir(kit_dir) if n.endswith("_test.mbt")]
    test_text = "".join(open(os.path.join(kit_dir, n), encoding="utf-8").read() for n in test_files)
    zero_test = []
    for mod, text in mods.items():
        base = mod[:-4]
        if (base + "_test.mbt") in test_files:
            continue
        # a module without a same-named test file is covered when at least one
        # of its public entries is exercised by some test file
        keys = re.findall(r"^pub(?:\(all\))?\s+(?:fn|struct|enum)\s+([A-Za-z_][A-Za-z0-9_]*)", text, re.M)
        if not any(k and k in test_text for k in keys):
            zero_test.append(mod)

    doc = os.path.join(ROOT, "docs", "kit-coverage.md")
    text = render_doc(mapped)
    doc_stale = False
    if "--write" in sys.argv:
        os.makedirs(os.path.dirname(doc), exist_ok=True)
        with open(doc, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
        print("wrote docs/kit-coverage.md")
    elif "--check" in sys.argv:
        cur = open(doc, encoding="utf-8").read() if os.path.isfile(doc) else None
        if cur != text:
            doc_stale = True
            print("docs/kit-coverage.md is out of date; run `python scripts/check_kit_coverage.py --write`")

    ok = True
    if missing:
        ok = False
        print("Unclassified C symbols (no @kit module uses them):")
        for m in missing:
            print("  " + m)
    if zero_test:
        ok = False
        print("Kit modules without a test file:")
        for m in zero_test:
            print("  " + m)
    if doc_stale:
        ok = False
    return 0 if ok else 1


def render_doc(mapped) -> str:
    """Returns the full content of docs/kit-coverage.md (generated file)."""
    header = """# `@kit` Concept Coverage Matrix (K12)

This document is generated in full by `python scripts/check_kit_coverage.py --write` (the concept matrix is maintained in the `header` of `render_doc` in that script). Do not edit it by hand.
Criterion: the 448 C functions in `scripts/api_spec.json` = wrapped (a `@kit` module calls the corresponding `@bui` binding) + excluded (13 exclusions with documented reasons, listed in the per-symbol table below).

## Concept Matrix (17 kit Concept Domains)

| Concept | Primary `@kit` module | Tests / examples | Status |
|---|---|---|---|
| Nodes | `node.mbt` | `node_test.mbt`, `kit_hello` | Wrapped |
| Properties | `node.mbt` | `node_test.mbt` | Wrapped |
| Geometry | `node.mbt` | `node_test.mbt`, `kit_gallery` | Wrapped |
| Context | `context.mbt` | `context_test.mbt`, `integration_test.mbt` | Wrapped |
| Host | `host.mbt` | `host_test.mbt` | Wrapped |
| Events | `event.mbt` | `event_test.mbt` | Wrapped |
| Windows | `window.mbt` | `window_test.mbt` | Wrapped (window runtime verified via manual checklist) |
| Theme | `theme.mbt` | `theme_test.mbt`, `kit_gallery` | Wrapped |
| Text | `text.mbt` | `text_test.mbt`, `kit_headless` | Wrapped |
| Raster alpha | `raster.mbt` | `raster_test.mbt` | Wrapped |
| Specialised | `canvas.mbt`, `textarea.mbt`, `tree.mbt`, `menu.mbt`, `specialised.mbt`, `context.mbt` | respective `*_test.mbt` files | Wrapped |
| Custom nodes | `custom.mbt` | `custom_test.mbt`, `kit_custom` | Wrapped |
| File browser | `filebrowser.mbt` | `specialised_test.mbt` (mode mapping) | Wrapped (dialogs require a display environment) |
| Accessibility | `a11y.mbt` | `a11y_test.mbt` | Wrapped (semantics with `BUI_A11Y=OFF` in this build) |
| GPU rendering | `window.mbt`, `gpu.mbt` | `gpu_test.mbt`, `window_test.mbt` | Wrapped |
| Meshes and textures | `gpu.mbt` | `gpu_test.mbt` | Wrapped |
| GPU effects | `effect.mbt` | `gpu_test.mbt` | Wrapped (fallback path) |

## Per-Symbol Assignment (Auto-Generated, Do Not Edit)

| C symbol | Status / `@kit` module |
|---|---|
"""
    rows = []
    for fn in API:
        name = fn["name"]
        kind, val = mapped[name]
        if kind == "excluded":
            rows.append(f"| `{name}` | Excluded: {val} |")
        else:
            rows.append(f"| `{name}` | `{val}` |")
    return header + "\n".join(rows) + "\n"


if __name__ == "__main__":
    sys.exit(main())
