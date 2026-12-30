#!/usr/bin/env python3
"""Generate the 1:1 @bui bindings for the BUI C API.

Inputs (checked in):
  scripts/api_spec.json     function declarations extracted from the 4 public headers plus GPU_backend_sink.h
  scripts/structs_spec.json struct field lists extracted from the same headers
  scripts/api_docs.json     curated English docs/examples for functions, constants and structs lacking
                            complete header docs (merged by gen_bindings.py; header /* */ comments are
                            extracted by scripts/c_header_docs.py from HEADERS)

Outputs (machine generated, do not edit by hand):
  src/wrapper_gen.c     C wrappers: handle boxes, struct boxes, 1:1 functions
  src/ffi_gen.mbt       private extern "c" declarations
  src/bindings_gen.mbt  public 1:1 functions (`BK_node_new` -> `node_new`)
  src/structs_gen.mbt   struct handle types + field accessors
  src/constants_gen.mbt enum and #define constants

Usage:
  python scripts/gen_bindings.py [--check]
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
import textwrap

import c_header_docs

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "src")
HEADERS = [
    "third_party/bui/kit/include/BUI_kit.h",
    "third_party/bui/kit/include/BUI_anim.h",
    "third_party/bui/gpu/include/GPU_raster.h",
    "third_party/bui/api/bui_c_api.h",
    "third_party/bui/gpu/include/GPU_backend_sink.h",
]

API = json.load(open(os.path.join(ROOT, "scripts", "api_spec.json"), encoding="utf-8"))
STRUCTS_RAW = json.load(open(os.path.join(ROOT, "scripts", "structs_spec.json"), encoding="utf-8"))


def load_api_docs() -> dict:
    path = os.path.join(ROOT, "scripts", "api_docs.json")
    if not os.path.isfile(path):
        return {"functions": {}, "constants": {}, "structs": {}}
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    return {
        "functions": data.get("functions", {}),
        "constants": data.get("constants", {}),
        "structs": data.get("structs", {}),
    }


API_DOCS = load_api_docs()
HEADER_DOCS = c_header_docs.HeaderDocs(ROOT, HEADERS)

# (C base type, MoonBit type, C free function or None)
HANDLES = [
    ("BKNode", "Node", "BK_node_free"),
    ("BKContext", "Context", "BK_context_free"),
    ("BKWindow", "Window", "BK_window_free"),
    ("BuiRaster", "Raster", "BUI_raster_free"),
    ("BKTreeItem", "TreeItem", "BK_tree_item_free"),
    ("BKImBuf", "ImBuf", "BK_imbuf_free"),
    ("BKAnim", "AnimFrames", "BK_anim_free"),
    ("BKVideo", "Video", "BK_video_free"),
    ("BKSound", "Sound", "BK_sound_free"),
    ("BKTray", "Tray", "BK_tray_free"),
    ("BKMotion", "Motion", "BK_motion_release"),
    ("BuiTextRun", "TextRun", None),
    ("BuiGpuSink", "GpuSink", None),
]
HANDLE_BY_BASE = {h[0]: h for h in HANDLES}
FREE_FUNC_TO_HANDLE = {h[2]: h for h in HANDLES if h[2]}

# Functions whose returned handle is owned by the caller (finalizer/…_free releases it).
OWNED_RETURN = {
    "BK_node_new",
    "BK_context_new",
    "BK_window_new",
    "BUI_raster_create",
    "BK_tree_item_new",
    "BK_imbuf_decode",
    "BK_imbuf_decode_frame",
    "BK_imbuf_load",
    "BK_imbuf_from_argb",
    "BK_imbuf_from_rgba",
    "BK_anim_open",
    "BK_anim_next",
    "BK_video_new",
    "BK_sound_new",
    "BK_tray_new",
    "BK_tween",
    "BK_timeline",
}

# Functions written by hand in wrapper_manual.c / src/manual_*.mbt.
MANUAL_FUNCS = {
    # callback registration / callback structs
    "BK_set_ref_hooks",
    "BK_anim_set_clock",
    "BK_anim_set_wake",
    "BK_image_set_notify",
    "BK_timeline_call",
    "BK_tree_set_row_icon",
    "BK_video_set_listener",
    "BK_window_set_stop_check",
    "BK_window_wake_init",
    "BK_tween",
    "BK_context_set_host",
    "BK_window_set_callbacks",
    "BK_shell_set_callbacks",
    "BK_custom_set",
    # struct arrays / handle arrays
    "BK_open_menu",
    "BK_open_pie",
    "BK_menubutton_set_items",
    "BK_tray_set_menu",
    "BK_a11y_set_subtree",
    "BK_a11y_tree",
    "BK_tree_set_roots",
    "BK_link_fields",
    # out params needing shapes MoonBit cannot express 1:1
    "BK_file_dialog",
    "BK_file_dialog_free",
    "BUI_text_font_dir",
    "BUI_text_run_mask",
    "BUI_text_default_font",
    "BUI_raster_damage",
    "BK_clipboard_get",
    "BUI_raster_pixels",
    "BK_imbuf_pixels",
    # nullable handle params
    "BK_context_set_header",
    "BK_focus_node",
    "BK_tree_select",
    # GPU_backend_sink.h render-sink entry points (manual_gpu_sink.mbt: nullable sink, snake_case names)
    "GPU_backend_sink_set",
    "GPU_backend_sink_get",
    "GPU_viewport_size_set",
}

MB_KEYWORDS = {
    "type", "in", "fn", "let", "mut", "pub", "priv", "if", "else", "match", "for", "while",
    "loop", "return", "break", "continue", "raise", "try", "catch", "guard", "as", "is",
    "not", "true", "false", "import", "extern", "struct", "enum", "impl", "trait", "const",
    "test", "main", "init", "defer", "with", "derive", "async", "noraise", "supertrait",
    "typealias", "traitalias", "fnalias", "using", "packed", "where", "ref", "bench", "internal",
}

# ---------------------------------------------------------------------------
# constants (enums and numeric #defines)
# ---------------------------------------------------------------------------

def strip_comments(s: str) -> str:
    s = re.sub(r"/\*.*?\*/", " ", s, flags=re.S)
    s = re.sub(r"//[^\n]*", " ", s)
    return s


def eval_const_expr(expr: str, env: dict[str, int]) -> int:
    e = expr.strip()
    e = re.sub(r"'(.)'", lambda m: str(ord(m.group(1))), e)

    def repl(m):
        n = m.group(0)
        if n in env:
            return str(env[n])
        raise ValueError(f"unknown identifier {n!r} in {expr!r}")

    e = re.sub(r"\b[A-Za-z_][A-Za-z0-9_]*\b", repl, e)
    e = e.replace("/", "//")
    if not re.fullmatch(r"[0-9xXa-fA-F\s<>&|^~+\-*/().]+", e):
        raise ValueError(f"unsafe expression {expr!r} -> {e!r}")
    val = eval(e, {"__builtins__": {}}, {})  # noqa: S307 - sanitized above
    return int(val)


def collect_constants():
    env: dict[str, int] = {}
    items: list[tuple[str, int]] = []
    str_items: list[tuple[str, str]] = []
    for rel in HEADERS:
        raw = open(os.path.join(ROOT, rel), encoding="utf-8").read()
        # C phase 2 line splicing happens before comment removal (phase 3):
        # join backslash-newline continuations so multi-line #defines are seen whole.
        s = strip_comments(re.sub(r"\\\r?\n", " ", raw))
        for m in re.finditer(r"enum(?:\s+\w+)?\s*\{([^}]*)\}", s):
            body = m.group(1)
            prev = -1
            for raw_item in body.split(","):
                item = " ".join(raw_item.split())
                if not item:
                    continue
                if "=" in item:
                    name, expr = item.split("=", 1)
                    name = name.strip()
                    try:
                        val = eval_const_expr(expr, env)
                    except Exception as ex:
                        raise SystemExit(f"cannot evaluate enum constant {name} ({expr}): {ex}")
                else:
                    name = item.strip()
                    val = prev + 1
                prev = val
                if not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", name):
                    continue
                if name not in env:
                    items.append((name, val))
                env[name] = val
    define_order: list[str] = []
    define_exprs: dict[str, str] = {}
    for rel in HEADERS:
        raw = open(os.path.join(ROOT, rel), encoding="utf-8").read()
        s = strip_comments(re.sub(r"\\\r?\n", " ", raw))
        for m in re.finditer(r"#define\s+((?:BK|BUI)_[A-Z0-9_]+)\s+([^\n]+)", s):
            name, expr = m.group(1), m.group(2).strip()
            if expr.startswith('"'):
                sm = re.fullmatch(r'"([^"\\]*)"', expr)
                if sm and all(prev_name != name for prev_name, _ in str_items):
                    str_items.append((name, sm.group(1)))
                continue
            expr = re.sub(r"/\*.*", "", expr).strip()
            if not expr or expr.endswith("\\"):
                continue
            if name not in define_exprs:
                define_order.append(name)
                define_exprs[name] = expr

    # Resolve #defines to a fixpoint so forward alias references
    # (`#define A B` before `B` is defined) resolve instead of being dropped.
    unresolved = [n for n in define_order if n not in env]
    while unresolved:
        next_unresolved: list[str] = []
        for name in unresolved:
            expr = define_exprs[name]
            try:
                val = eval_const_expr(expr, env)
            except ValueError:
                next_unresolved.append(name)
                continue
            if name not in env:
                env[name] = val
        if len(next_unresolved) == len(unresolved):
            sample = ", ".join(f"{n}={define_exprs[n]}" for n in next_unresolved[:12])
            raise SystemExit(f"unresolved numeric #defines ({len(next_unresolved)}): {sample}")
        unresolved = next_unresolved

    for name in define_order:
        items.append((name, env[name]))
    return items, env, str_items


CONSTANTS, CONST_ENV, STRING_CONSTANTS = collect_constants()

# ---------------------------------------------------------------------------
# structs
# ---------------------------------------------------------------------------

INT_TYPES = {
    "int", "int32_t", "uint32_t", "uint16_t", "uint8_t", "int8_t", "unsigned char",
    "unsigned int", "unsigned short", "short", "long",
}
UINT64_TYPES = {"uint64_t", "size_t"}


def struct_mb_name(cname: str) -> str:
    if cname.startswith("Bui"):
        return cname[3:]
    if cname.startswith("BK"):
        return cname[2:]
    return cname


STRUCT_MB = {c: struct_mb_name(c) for c in STRUCTS_RAW}


def parse_struct_fields(cname: str, raw_fields: list[str]):
    out = []
    for decl in raw_fields:
        decl = " ".join(decl.split())
        if "(*" in decl.replace(" ", ""):
            continue  # function pointer
        m = re.match(
            r"^(?P<qual>(?:const\s+|unsigned\s+|signed\s+|struct\s+)*)(?P<base>[A-Za-z_][A-Za-z0-9_]*)\s*(?P<stars>\**)\s*(?P<decls>.+)$",
            decl,
        )
        if not m:
            continue
        base = m.group("base")
        stars = m.group("stars")
        decls = [d.strip() for d in m.group("decls").split(",") if d.strip()]
        for d in decls:
            dm = re.match(r"^([A-Za-z_][A-Za-z0-9_]*)\s*(?:\[([^\]]+)\])?$", d)
            if not dm:
                out.append({"name": d, "kind": "skip", "why": "declarator"})
                continue
            fname = dm.group(1)
            arr = dm.group(2)
            if stars or (base == "void" and not m.group("qual").strip().startswith("const")):
                if base == "char" and arr is None:
                    out.append({"name": fname, "kind": "skip", "why": "string"})
                else:
                    out.append({"name": fname, "kind": "skip", "why": "pointer"})
                continue
            if base == "char":
                out.append({"name": fname, "kind": "skip", "why": "char"})
                continue
            length = None
            if arr is not None:
                arr = arr.strip()
                if arr in CONST_ENV:
                    length = CONST_ENV[arr]
                else:
                    try:
                        length = int(arr)
                    except ValueError:
                        out.append({"name": fname, "kind": "skip", "why": f"array len {arr}"})
                        continue
            if base in INT_TYPES:
                out.append({"name": fname, "kind": "array" if length else "int", "ctype": base, "len": length, "mb": "Int"})
            elif base in UINT64_TYPES:
                out.append({"name": fname, "kind": "array" if length else "uint64", "ctype": base, "len": length, "mb": "UInt64"})
            elif base == "float":
                out.append({"name": fname, "kind": "array" if length else "float", "ctype": base, "len": length, "mb": "Float"})
            elif base == "double":
                out.append({"name": fname, "kind": "array" if length else "double", "ctype": base, "len": length, "mb": "Double"})
            elif base in STRUCTS_RAW:
                if length:
                    out.append({"name": fname, "kind": "skip", "why": "struct array"})
                else:
                    out.append({"name": fname, "kind": "nested", "ctype": base, "len": None, "mb": STRUCT_MB[base]})
            else:
                out.append({"name": fname, "kind": "skip", "why": f"type {base}"})
    return out


STRUCT_FIELDS = {c: parse_struct_fields(c, f) for c, f in STRUCTS_RAW.items()}

# ---------------------------------------------------------------------------
# type classification
# ---------------------------------------------------------------------------

def short_name(name: str) -> str:
    if name.startswith("BUI_"):
        return name[4:]
    if name.startswith("BK_"):
        return name[3:]
    return name


def norm_type(t: str) -> str:
    return " ".join(t.replace("struct ", "").split())


def base_of_ptr(t: str) -> str:
    t = norm_type(t).replace("const ", "").replace("*", "").strip()
    return t


def classify_param(c_type: str, fname: str, idx: int):
    t = norm_type(c_type)
    if t == "int":
        return {"kind": "int", "mb": "Int", "cparam": "int32_t", "carg": "(int){p}", "borrow": False}
    if t == "float":
        return {"kind": "float", "mb": "Float", "cparam": "float", "carg": "{p}", "borrow": False}
    if t == "double":
        return {"kind": "double", "mb": "Double", "cparam": "double", "carg": "{p}", "borrow": False}
    if t in ("size_t", "uint64_t"):
        cast = "(size_t)" if t == "size_t" else ""
        return {"kind": "uint64", "mb": "UInt64", "cparam": "uint64_t", "carg": f"{cast}{{p}}", "borrow": False}
    if t == "int *":
        return {"kind": "farr_int", "mb": "FixedArray[Int]", "cparam": "int32_t *", "carg": "(int *){p}", "borrow": True, "farr": "Int"}
    if t == "const int *":
        return {"kind": "farr_int", "mb": "FixedArray[Int]", "cparam": "int32_t *", "carg": "(const int *){p}", "borrow": True, "farr": "Int"}
    if t == "uint32_t *":
        return {"kind": "farr_int", "mb": "FixedArray[Int]", "cparam": "int32_t *", "carg": "(uint32_t *){p}", "borrow": True, "farr": "Int"}
    if t in ("float *", "const float *"):
        return {"kind": "farr_float", "mb": "FixedArray[Float]", "cparam": "float *", "carg": "{p}", "borrow": True, "farr": "Float"}
    if t == "double *":
        return {"kind": "farr_double", "mb": "FixedArray[Double]", "cparam": "double *", "carg": "{p}", "borrow": True, "farr": "Double"}
    if t == "uint64_t *":
        return {"kind": "farr_uint64", "mb": "FixedArray[UInt64]", "cparam": "uint64_t *", "carg": "{p}", "borrow": True, "farr": "UInt64"}
    if t == "const float (*)[2]":
        return {"kind": "farr_float", "mb": "FixedArray[Float]", "cparam": "float *", "carg": "(const float (*)[2]){p}", "borrow": True, "farr": "Float"}
    if t == "const float (*)[4]":
        return {"kind": "farr_float", "mb": "FixedArray[Float]", "cparam": "float *", "carg": "(const float (*)[4]){p}", "borrow": True, "farr": "Float"}
    if t == "const char *":
        return {"kind": "string", "mb": "String", "cparam": "moonbit_string_t", "carg": "c_{name}", "borrow": True}
    if t == "const char *const *":
        return {"kind": "str_array", "mb": "FixedArray[String]", "cparam": "moonbit_string_t *", "carg": "(const char *const *)c_{name}", "borrow": True}
    if t in ("const void *", "const unsigned char *"):
        return {"kind": "bytes_in", "mb": "Bytes", "cparam": "moonbit_bytes_t", "carg": "(const void *){p}", "borrow": True}
    if t == "unsigned char *":
        return {"kind": "bytes_out", "mb": "Bytes", "cparam": "moonbit_bytes_t", "carg": "(unsigned char *){p}", "borrow": True}
    if t == "const uint32_t *":
        return {"kind": "bytes_u32", "mb": "Bytes", "cparam": "moonbit_bytes_t", "carg": "(const uint32_t *){p}", "borrow": True}
    if t == "void *":
        return {"kind": "raw", "mb": "UInt64", "cparam": "uint64_t", "carg": "(void *)(uintptr_t){p}", "borrow": False}
    if t in ("BuiGpuApi", "BuiGpuAdapter", "BKDock", "BKScreenAxis"):
        return {"kind": "enum", "mb": "Int", "cparam": "int32_t", "carg": f"({t}){{p}}", "borrow": False}
    if "*" in t:
        base = base_of_ptr(t)
        if base in HANDLE_BY_BASE:
            mb, _free = HANDLE_BY_BASE[base][1], HANDLE_BY_BASE[base][2]
            return {"kind": "handle", "mb": mb, "cparam": "void *", "carg": "c_{name}", "borrow": True, "base": base}
        if base in STRUCT_MB:
            return {"kind": "struct", "mb": STRUCT_MB[base], "cparam": "void *", "carg": "c_{name}", "borrow": True, "base": base}
    raise ValueError(f"{fname}: unsupported parameter type {c_type!r}")


def classify_return(fname: str, qual: str):
    r = qual.split("(")[0].strip()
    r = norm_type(r)
    if r == "void":
        return {"kind": "void"}
    if r == "int":
        return {"kind": "int"}
    if r == "float":
        return {"kind": "float"}
    if r == "double":
        return {"kind": "double"}
    if r == "size_t":
        return {"kind": "uint64"}
    if r == "unsigned int":
        return {"kind": "uint32int"}
    if r in ("const char *", "char *"):
        return {"kind": "cstr", "c": "const void *"}
    if r == "void *":
        return {"kind": "raw"}
    if r in ("BuiGpuApi", "BuiGpuAdapter"):
        return {"kind": "enum"}
    if r in STRUCTS_RAW:
        return {"kind": "struct", "base": r}
    if r.endswith("*"):
        base = base_of_ptr(r)
        if base in HANDLE_BY_BASE:
            mb, _free = HANDLE_BY_BASE[base][1], HANDLE_BY_BASE[base][2]
            owned = fname in OWNED_RETURN
            return {"kind": "handle", "mb": mb, "base": base, "owned": owned}
        if base in STRUCT_MB:  # pointer to struct: not used by the API
            return {"kind": "struct_ptr", "base": base}
    raise ValueError(f"{fname}: unsupported return type {r!r}")


# ---------------------------------------------------------------------------
# emit helpers
# ---------------------------------------------------------------------------

def sanitize(name: str, idx: int) -> str:
    if not name:
        name = f"arg{idx}"
    if name in MB_KEYWORDS:
        name += "_"
    return name


def split_params(fn):
    """[(mbname, cname, info)]"""
    out = []
    for i, (pname, ptype) in enumerate(fn["params"]):
        info = classify_param(ptype, fn["name"], i)
        mbn = sanitize(pname, i)
        info = dict(info)
        info["pname"] = pname or f"arg{i}"
        info["mbname"] = mbn
        out.append(info)
    return out


def gen_c_wrapper(fn):
    name = fn["name"]
    params = split_params(fn)
    ret = classify_return(name, fn["qual"])
    lines = []
    c_sig_params = []
    pre = []        # declarations before the call
    cleanup = []
    c_args = []
    ffi_params = []  # (mbtype, mbname, cparam_type)
    borrow = []

    for p in params:
        kind = p["kind"]
        pn = p["pname"]
        mbn = p["mbname"]
        cparam = p["cparam"]
        c_sig_params.append(f"{cparam} p_{pn}")
        ffi_params.append((p["mb"], mbn, cparam))
        if p["borrow"]:
            borrow.append(mbn)
        if kind == "string":
            pre.append(f"  char *c_{pn} = mb_str_dup(p_{pn});")
            cleanup.append(f"  free(c_{pn});")
            c_args.append(p["carg"].format(name=pn, p=f"p_{pn}"))
        elif kind == "str_array":
            # paired count is the last int parameter named n (or the next int param)
            cnt_names = [q["pname"] for q in params if q["kind"] == "int"]
            cnt = "n" if "n" in cnt_names else (cnt_names[-1] if cnt_names else "n")
            pre.append(f"  if (p_{cnt} < 0 || p_{cnt} > Moonbit_array_length(p_{pn})) return {zero_ret_c(ret)};")
            pre.append(f"  char **c_{pn} = mb_cstrs_dup(p_{pn}, p_{cnt});")
            pre.append(f"  if (!c_{pn}) return {zero_ret_c(ret)};")
            cleanup.append(f"  mb_cstrs_free(c_{pn}, p_{cnt});")
            c_args.append(p["carg"].format(name=pn, p=f"p_{pn}"))
        elif kind == "handle":
            pre.append(f"  {p['base']} *c_{pn} = mb_{p['mb'].lower()}_ptr(p_{pn});")
            pre.append(f"  if (!c_{pn}) return {zero_ret_c(ret)};")
            c_args.append(f"c_{pn}")
        elif kind == "struct":
            pre.append(f"  {p['base']} *c_{pn} = mb_{p['mb']}_ptr(p_{pn});")
            pre.append(f"  if (!c_{pn}) return {zero_ret_c(ret)};")
            c_args.append(f"c_{pn}")
        else:
            c_args.append(p["carg"].format(name=pn, p=f"p_{pn}"))

    call = f"{name}({', '.join(c_args)})"
    rkind = ret["kind"]

    body = []
    body.extend(pre)
    if rkind == "void":
        body.append(f"  {call};")
        body.extend(cleanup)
    elif rkind in ("int",):
        body.append(f"  int32_t mb_r = (int32_t){call};")
        body.extend(cleanup)
        body.append("  return mb_r;")
    elif rkind == "uint32int":
        body.append(f"  int32_t mb_r = (int32_t){call};")
        body.extend(cleanup)
        body.append("  return mb_r;")
    elif rkind == "float":
        body.append(f"  float mb_r = (float){call};")
        body.extend(cleanup)
        body.append("  return mb_r;")
    elif rkind == "double":
        body.append(f"  double mb_r = (double){call};")
        body.extend(cleanup)
        body.append("  return mb_r;")
    elif rkind == "uint64":
        body.append(f"  uint64_t mb_r = (uint64_t){call};")
        body.extend(cleanup)
        body.append("  return mb_r;")
    elif rkind == "enum":
        body.append(f"  int32_t mb_r = (int32_t){call};")
        body.extend(cleanup)
        body.append("  return mb_r;")
    elif rkind == "cstr":
        body.append(f"  const char *mb_r = {call};")
        body.extend(cleanup)
        body.append("  return (const void *)mb_r;")
    elif rkind == "raw":
        body.append(f"  uint64_t mb_r = (uint64_t)(uintptr_t){call};")
        body.extend(cleanup)
        body.append("  return mb_r;")
    elif rkind == "handle":
        owned = 1 if ret["owned"] else 0
        if owned and ret["mb"] == "Node":
            body.append(f"  void *mb_r = mbx_node_box_owned({call});")
        elif owned and ret["mb"] == "TreeItem":
            body.append(f"  void *mb_r = mbx_treeitem_box_owned({call});")
        else:
            body.append(f"  void *mb_r = mb_{ret['mb'].lower()}_box(({ret['base']} *)({call}), {owned});")
        body.extend(cleanup)
        body.append("  return mb_r;")
    elif rkind == "struct":
        sbase = ret["base"]
        smb = STRUCT_MB[sbase]
        body.append(f"  {sbase} mb_v = {call};")
        body.extend(cleanup)
        body.append(f"  return mb_{smb}_val(&mb_v);")
    else:
        raise ValueError(f"{name}: unhandled return kind {rkind}")

    cret = {
        "void": "void",
        "int": "int32_t",
        "uint32int": "int32_t",
        "float": "float",
        "double": "double",
        "uint64": "uint64_t",
        "enum": "int32_t",
        "cstr": "const void *",
        "raw": "uint64_t",
        "handle": "void *",
        "struct": "void *",
    }[rkind]

    lines.append(f"/* C: {c_decl(fn)} */")
    lines.append(f"MOONBIT_FFI_EXPORT {cret} mb_{name}({', '.join(c_sig_params) if c_sig_params else 'void'}) {{")
    lines.extend(body)
    lines.append("}")
    lines.append("")
    return "\n".join(lines), ffi_params, borrow, ret


def zero_ret_c(ret):
    k = ret["kind"]
    if k == "void":
        return ""
    if k in ("cstr",):
        return "NULL"
    if k in ("handle", "struct"):
        return "NULL"
    if k == "raw":
        return "0"
    return "0"


def c_decl(fn):
    ps = ", ".join(f"{t} {n}" for n, t in fn["params"]) or "void"
    r = fn["qual"].split("(")[0].strip()
    return f"{r} {fn['name']}({ps})"


def mb_type_for_ret(ret):
    k = ret["kind"]
    if k == "void":
        return "Unit"
    if k == "int":
        return "Int"
    if k == "uint32int":
        return "Int"
    if k == "float":
        return "Float"
    if k == "double":
        return "Double"
    if k == "uint64":
        return "UInt64"
    if k == "enum":
        return "Int"
    if k == "cstr":
        return "CStr"
    if k == "raw":
        return "UInt64"
    if k == "handle":
        return ret["mb"]
    if k == "struct":
        return STRUCT_MB[ret["base"]]
    raise ValueError(k)


# ---------------------------------------------------------------------------
# Docstring formatting (English prose, parameters, returns, ownership, examples)
# ---------------------------------------------------------------------------

DOC_WIDTH = 92


def _clean_prose(text: str) -> str:
    t = " ".join(str(text).split())
    return t.replace("///", "//")


def _cap1(text: str) -> str:
    t = _clean_prose(text)
    if t and t[0].islower() and t[0].isalpha():
        return t[0].upper() + t[1:]
    return t


def _ensure_period(text: str) -> str:
    t = _clean_prose(text)
    if t and t[-1] not in ".!?":
        return t + "."
    return t


_MD_MARKER_ONLY = re.compile(r"^(?:[-*+]|\d+[.)])$")


def _safe_wrap(lines: list[str]) -> list[str]:
    """Join wrapped lines that are a bare Markdown list marker (e.g. ``1.``).

    moondoc's Cmarkit parser crashes on an empty list item whose marker is the
    whole line, which otherwise happens when a numeric sentence tail such as
    ``returns 1.`` wraps onto its own doc-comment line.
    """
    out: list[str] = []
    for line in lines:
        body = line.strip()
        if body and _MD_MARKER_ONLY.fullmatch(body):
            if out:
                out[-1] = out[-1].rstrip() + " " + body
            else:
                out.append(line.replace(body, f"`{body}`"))
        else:
            out.append(line)
    return out


def _para(lines: list[str], text: str, prefix: str = "") -> None:
    t = _clean_prose(text)
    if not t:
        return
    wrapped = _safe_wrap(
        textwrap.wrap(
            prefix + t,
            width=DOC_WIDTH,
            break_long_words=False,
            break_on_hyphens=False,
        )
    )
    for w in wrapped:
        lines.append("/// " + w if w else "///")


def _bullet(lines: list[str], name: str, desc: str) -> None:
    wrapped = _safe_wrap(
        textwrap.wrap(
            _clean_prose(desc),
            width=DOC_WIDTH - 2,
            initial_indent=f"- `{name}`: ",
            subsequent_indent="  ",
            break_long_words=False,
            break_on_hyphens=False,
        )
    )
    for w in wrapped:
        lines.append("/// " + w)


def _gap(lines: list[str]) -> None:
    if lines and lines[-1] != "///":
        lines.append("///")


def build_doc_lines(
    desc_paras: list[str],
    bullets: list[tuple[str, str]] | None = None,
    return_paras: list[str] | None = None,
    note_paras: list[str] | None = None,
    c_ref: str | None = None,
    example: list[str] | None = None,
) -> list[str]:
    out: list[str] = []
    first = True
    for p in desc_paras:
        if not _clean_prose(p):
            continue
        if not first:
            _gap(out)
        _para(out, p)
        first = False
    if bullets:
        _gap(out)
        for pname, desc in bullets:
            _bullet(out, pname, desc)
    if return_paras:
        for r in return_paras:
            if _clean_prose(r):
                _gap(out)
                _para(out, r)
    if note_paras:
        for n in note_paras:
            if _clean_prose(n):
                _gap(out)
                _para(out, n)
    if c_ref:
        _gap(out)
        _para(out, f"C: `{c_ref}`")
    if example:
        _gap(out)
        out.append("/// Example:")
        out.append("/// ```mbt nocheck")
        for ln in example:
            clean = ln.rstrip()
            out.append("/// " + clean if clean else "///")
        out.append("/// ```")
    return out


def top_doc_lines(**kwargs) -> list[str]:
    return ["///|"] + build_doc_lines(**kwargs)


HANDLE_DESCRIPTIONS: dict[str, str] = {
    "Node": (
        "Opaque handle to a C `BKNode` retained-mode kit node (a widget or container such as a button, slider, "
        "row, frame or scroll view). Create an owned root or widget with `node_new(type_name)`; child/parent "
        "query handles are borrowed."
    ),
    "Context": (
        "Opaque handle to a C `BKContext` input, layout and rendering context bound to a root `Node` tree. "
        "Create with `context_new(root)`; `context_free` releases the context without freeing the root node tree, "
        "so free the context before freeing its root."
    ),
    "Window": (
        "Opaque handle to a C `BKWindow` native window. Native window creation depends on platform/window-system "
        "support; window callbacks and rendering lifecycle live in `BUI_kit.h` (see also the `Window` wrapper in `@kit`)."
    ),
    "Raster": (
        "Opaque handle to a C `BuiRaster` software image surface (pixel buffer used for kit rendering and direct "
        "2D drawing). Create an owned raster with `raster_create(w, h)` (width/height in pixels); release with `raster_free`."
    ),
    "TreeItem": (
        "Opaque handle to a C `BKTreeItem` row/item descriptor for tree and list-like views. Items created by "
        "`tree_item_new` are owned by the caller; items obtained from a tree are borrowed."
    ),
    "ImBuf": (
        "Opaque handle to a C `BKImBuf` decoded image buffer (pixels plus metadata such as dimensions and frame "
        "timing). Decoders and loaders return owned handles that must be released with `imbuf_free`."
    ),
    "AnimFrames": (
        "Opaque handle to a C `BKAnim` animated-image sequence (GIF and similar multi-frame formats). Open with "
        "`anim_open` (owned; release with `anim_free`) and advance frames with `anim_next`."
    ),
    "Motion": (
        "Opaque handle to a C `BKMotion` GSAP-style animation track. Motions from `tween`/`timeline` are owned "
        "tracks released with `motion_release` (or by the GC finalizer)."
    ),
    "Video": (
        "Opaque handle to a C `BKVideo` video/GIF/WebP player instance. Create an owned player with `video_new` "
        "and release it with `video_free` when finished."
    ),
    "Sound": (
        "Opaque handle to a C `BKSound` sound resource/playback handle. Create with `sound_new` and release an "
        "owned sound with `sound_free`."
    ),
    "Tray": (
        "Opaque handle to a C `BKTray` desktop system-tray icon item. Create with `tray_new` and release an owned "
        "tray handle with `tray_free`."
    ),
    "TextRun": (
        "Opaque handle box wrapping a C `BuiTextRun` shaped text run produced by the text layout/measurement API. "
        "This box has no C `*_free` function; it holds a borrowed or boxed text-run reference."
    ),
    "GpuSink": (
        "Opaque handle box wrapping a C `BuiGpuSink` GPU render sink. Custom sinks are created with `gpu_sink_new` "
        "and installed with `gpu_backend_sink_set`; lifetime/pruning rules are documented on `GpuSinkOps` and "
        "`gpu_backend_sink_set`."
    ),
}

HANDLE_FREE_NOTES: dict[str, str] = {
    "Node": (
        "Freeing an owned node also detaches it from its parent and frees C-owned children in C; borrowed boxes "
        "pointing to children destroyed this way are not nulled automatically and must not be used afterwards. "
        "Freeing a node attached as a context header (or containing an attached header in the freed subtree) safely "
        "detaches it from its context (`bk_forget` + `BK_context_set_header`) before `BK_node_free`, so the context "
        "never dereferences a freed header or clears its unrelated `root`. Explicit `node_free` also removes this "
        "package's MoonBit row-icon callback registry entries for nodes freed by that call; the GC finalizer performs "
        "the safe C header detach and node free but does not sweep MoonBit callback maps (use `tree_set_row_icon` with "
        "`None` or explicit `node_free` for deterministic callback registry cleanup)."
    ),
    "Context": (
        "Explicit `context_free` also removes this box's `host_registry` entry installed by `context_set_host` "
        "before releasing the C context; GC finalization on a leaked owned context frees the C context but does not "
        "sweep MoonBit callback maps."
    ),
    "Window": (
        "Explicit `window_free` also removes this box's `window_cb_registry` entry installed by `window_set_callbacks` "
        "before releasing the window; GC finalization on a leaked owned window does not sweep MoonBit callback maps."
    ),
    "TreeItem": (
        "Borrowed `TreeItem` boxes pointing to items destroyed by this free (directly or via last-hold release) are "
        "cleared so their getters and setters become safe no-ops returning zero/`None`; `tree_item_free` on a borrowed "
        "box itself is a no-op."
    ),
    "Video": (
        "Explicit `video_free` also removes the `video_set_listener` listener registry entry keyed by this box's C "
        "pointer before freeing the C player; GC finalization on a leaked owned video does not sweep MoonBit callback maps."
    ),
}


def handle_type_doc_lines(base: str, mbt: str, free_fn: str | None) -> list[str]:
    desc = HANDLE_DESCRIPTIONS.get(mbt, f"Opaque handle to a C `{base}` BUI object (`{mbt}`).")
    notes: list[str] = []
    if free_fn:
        fs = short_name(free_fn)
        notes.append(
            f"Ownership is per box: `is_owned()` returns `true` only while this box owns a live C object. "
            f"`{fs}` (and the GC finalizer) releases the C object only for owned boxes and marks the box empty; "
            f"on borrowed boxes `{fs}` is a no-op."
        )
        notes.append(
            f"After `{fs}` (or finalization), `is_owned()` is `false` and binding calls taking this handle return "
            f"their zero/`Unit`/`None` result without calling C. "
            + HANDLE_FREE_NOTES.get(mbt, "")
        )
    elif mbt == "GpuSink":
        notes.append(
            "Custom sink records are pruned by main-thread custom-sink entry points once marked dead; see "
            "`gpu_sink_collect` for explicit cleanup."
        )
    return top_doc_lines(
        desc_paras=[desc],
        note_paras=notes,
    )


def struct_type_doc_lines(cname: str, mbname: str, si: dict, skipped: list[tuple[str, str]]) -> list[str]:
    desc_raw = API_DOCS["structs"].get(cname)
    if isinstance(desc_raw, list):
        desc_paras = [str(x) for x in desc_raw]
    elif isinstance(desc_raw, str):
        desc_paras = [desc_raw]
    else:
        desc_paras = list(si.get("paras") or [])
    desc_paras.append(
        f"C value struct `{cname}` exposed as the GC-managed box `{mbname}`. Scalar and fixed-array fields are "
        f"read and written through `get_*`/`set_*` accessors; `new()` allocates a zero-initialized box whose "
        f"memory is reclaimed by the MoonBit GC (there is no manual `free` for these boxes)."
    )
    notes: list[str] = []
    if skipped:
        entries = ", ".join(f"`{n}` ({why})" for n, why in skipped)
        notes.append(f"C fields without generated `get_`/`set_` accessors: {entries}.")
        notes.append(
            f"Where fields are strings, callbacks or C pointers, use the dedicated `*Ops`/manual helpers or string "
            f"setters documented on `{mbname}` and related functions (see `{mbname}` methods in `pkg.generated.mbti`)."
        )
    return top_doc_lines(desc_paras=desc_paras, note_paras=notes)


def function_doc_lines(fn: dict) -> list[str]:
    name = fn["name"]
    params = split_params(fn)
    ret = classify_return(name, fn["qual"])
    info = HEADER_DOCS.function_info(name)
    extra = API_DOCS["functions"].get(name, {})

    header_paras = [p for p in (info.get("paras") or []) if p]
    inline_paras = [p for p in (info.get("inline") or []) if p]
    desc_paras: list[str] = []
    if header_paras:
        desc_paras.extend(header_paras)
        if inline_paras:
            inline_text = " ".join(inline_paras)
            if inline_text.lower() not in " ".join(header_paras).lower():
                desc_paras.append(inline_text)
    elif extra.get("summary"):
        desc_paras.append(str(extra["summary"]))
        if inline_paras:
            inline_text = " ".join(inline_paras)
            if inline_text.lower() not in str(extra["summary"]).lower():
                desc_paras.append(inline_text)
    elif inline_paras:
        desc_paras.extend(inline_paras)
    if not desc_paras:
        desc_paras = [f"BUI C API function `{name}`."]

    int_param_names = [p["mbname"] for p in params if p["kind"] == "int"]
    default_count = "n" if "n" in int_param_names else (int_param_names[-1] if int_param_names else None)

    bullets: list[tuple[str, str]] = []
    cur_params = extra.get("params") or {}
    for i, p in enumerate(params):
        pn = p["pname"]
        mbn = p["mbname"]
        cur = cur_params.get(pn) or cur_params.get(mbn)
        auto: str | None = None
        shape = (info.get("array_shapes") or {}).get(pn)
        ctype = fn["params"][i][1]
        if p["kind"] in ("farr_int", "farr_float", "farr_double", "farr_uint64"):
            if shape and "stride" in shape and default_count:
                s = shape["stride"]
                auto = (
                    f"`FixedArray` with {s} elements per item (at least `{s} * {default_count}` elements "
                    f"for `{default_count}` items)"
                )
            elif shape and "len" in shape:
                auto = f"`FixedArray` with at least {shape['len']} elements"
            elif not ctype.startswith("const "):
                auto = "output `FixedArray` that C writes into (pre-allocate enough elements for the result)"
        elif p["kind"] == "bytes_out":
            auto = "output `Bytes` buffer that C writes into (must be large enough for the expected result)"
        elif p["kind"] == "raw":
            auto = "raw C pointer address as `UInt64` (`0` for `NULL`)"
        text = str(cur).strip() if cur else auto
        if text:
            bullets.append((mbn, text))

    return_paras: list[str] = []
    if extra.get("returns"):
        return_paras.append(_ensure_period("Returns: " + str(extra["returns"]).rstrip(".")))
    rk = ret["kind"]
    if rk == "handle":
        mbt = ret["mb"]
        free_fn = HANDLE_BY_BASE[ret["base"]][2]
        fs = short_name(free_fn) if free_fn else None
        if ret["owned"] and fs:
            own = (
                f"Returns a new owned `{mbt}?` handle: `None` when C returns `NULL` (or when a required handle/struct "
                f"argument box is already freed), otherwise owned by the caller (`is_owned()` is `true`) — release "
                f"it with `{fs}` when done, or let the GC finalizer release it."
            )
        elif fs:
            own = (
                f"Returns a borrowed `{mbt}?` handle: `None` when C returns `NULL` (or when a required handle/struct "
                f"argument box is already freed). Its C object is owned by BUI (`is_owned()` is `false`), so `{fs}` "
                f"and the GC finalizer do not free it; keep its owner alive while using it."
            )
        else:
            own = (
                f"Returns a `{mbt}?` box around a borrowed C pointer: `None` when C returns `NULL` (or when a "
                f"required argument box is already freed). Do not free the underlying C object through this box."
            )
        return_paras.append(own)
    elif rk == "cstr":
        return_paras.append(
            "The NUL-terminated C string is copied into a new MoonBit `String` (so it stays valid after C reuses "
            "or frees its buffer); returns `None` when C returns `NULL`."
        )
    elif rk == "raw" and not extra.get("returns"):
        return_paras.append("Raw pointer address as `UInt64` (`0` when C returns `NULL`).")
    # keep return_paras empty for Unit returns without curated return text
    elif rk == "enum" and not extra.get("returns"):
        return_paras.append("Returned enum value represented as an `Int`.")

    notes = [str(n) for n in (extra.get("notes") or []) if n]
    return top_doc_lines(
        desc_paras=desc_paras,
        bullets=bullets,
        return_paras=return_paras,
        note_paras=notes,
        c_ref=c_decl(fn),
        example=extra.get("example"),
    )


def constant_doc_lines(name: str, val: int | None = None, sval: str | None = None) -> list[str]:
    ci = HEADER_DOCS.constant_info(name)
    cur = API_DOCS["constants"].get(name, {})
    own_paras = list(ci.get("paras") or [])
    group = cur.get("group") or ci.get("group")

    desc = ""
    if cur.get("desc"):
        desc = _ensure_period(str(cur["desc"]))
    elif own_paras:
        desc = _ensure_period(_cap1(own_paras[0]))
    elif group:
        desc = _ensure_period(str(group))

    desc_paras: list[str] = []
    if desc:
        desc_paras.append(desc)
    else:
        desc_paras.append(f"C constant `{name}`.")

    note_paras: list[str] = []
    if group:
        g_first = re.split(r"(?<=\.)\s+", str(group).strip(), maxsplit=1)[0]
        g_first = _ensure_period(g_first)
        if (
            len(g_first) >= 18
            and " " in g_first
            and g_first != desc
            and g_first[:35].lower() not in desc.lower()
        ):
            note_paras.append(f"Group: {g_first}")

    if sval is not None:
        esc_show = sval.replace("`", "'")
        note_paras.append(f"Value: `\"{esc_show}\"` (C macro constant `{name}`).")
    else:
        note_paras.append(f"Value: `{val}` (C constant `{name}`).")
    return top_doc_lines(desc_paras=desc_paras, note_paras=note_paras)


def gen_ffi_and_public(fn, precomputed=None):
    name = fn["name"]
    params = split_params(fn)
    ret = classify_return(name, fn["qual"])
    short = short_name(name)

    if precomputed is None:
        _cw, ffi_params, borrow, _r = gen_c_wrapper(fn)
    else:
        ffi_params, borrow = precomputed
    mb_ret = mb_type_for_ret(ret)
    plist = ", ".join(f"{mbn} : {mbt}" for mbt, mbn, _c in ffi_params)
    sig = f"({plist})"
    ret_suffix = f" -> {mb_ret}" if mb_ret != "Unit" else ""
    ffi = []
    ffi.append("///|")
    if borrow:
        ffi.append(f"#borrow({', '.join(borrow)})")
    ffi.append(f'extern "c" fn ffi_{name}{sig}{ret_suffix} = "mb_{name}"')
    ffi.append("")

    call_args = ", ".join(p["mbname"] for p in params)
    call = f"ffi_{name}({call_args})"

    pub_params = ", ".join(f"{p['mbname']} : {p['mb']}" for p in params)
    lines = function_doc_lines(fn)
    if ret["kind"] == "handle":
        mbt = ret["mb"]
        lines.append(f"pub fn {short}({pub_params}) -> {mbt}? {{")
        lines.append(f"  {mbt.lower()}_opt({call})")
        lines.append("}")
    elif ret["kind"] == "cstr":
        lines.append(f"pub fn {short}({pub_params}) -> String? {{")
        lines.append(f"  cstr_to_opt({call})")
        lines.append("}")
    elif ret["kind"] == "void":
        lines.append(f"pub fn {short}({pub_params}) -> Unit {{")
        lines.append(f"  {call}")
        lines.append("}")
    else:
        lines.append(f"pub fn {short}({pub_params}) -> {mb_ret} {{")
        lines.append(f"  {call}")
        lines.append("}")
    lines.append("")
    return "\n".join(ffi), "\n".join(lines)


# ---------------------------------------------------------------------------
# struct emission
# ---------------------------------------------------------------------------

C_MAGIC_BASE_STRUCT = 0x4D530000
C_MAGIC_BASE_HANDLE = 0x4D420000


def gen_handles():
    c = []
    mb = []
    c.append("/* ---- handle boxes (owned/borrowed) ---------------------------------- */")
    c.append("")
    c.append("typedef struct { MbBox box; uint32_t gen; } MbTextRunBox;")
    c.append("")
    for i, (base, mbt, free_fn) in enumerate(HANDLES):
        magic = C_MAGIC_BASE_HANDLE + i
        finalize = f"mb_{mbt.lower()}_finalize"
        c.append(f"#define MB_MAGIC_{mbt} 0x{magic:08X}u")
        if free_fn:
            c.append(f"static void {finalize}(void *self) {{")
            c.append(f"  MbBox *b = (MbBox *)self;")
            if mbt == "TreeItem":
                c.append(f"  mbx_treeitem_untrack_box(b);")
            c.append(f"  if (b && b->owned && b->ptr) {{")
            c.append(f"    {base} *p = ({base} *)b->ptr;")
            c.append(f"    b->ptr = NULL;")
            c.append(f"    b->owned = 0;")
            if mbt == "TreeItem":
                c.append(f"    mbx_treeitem_drop_box(p);")
            elif mbt == "Node":
                c.append(f"    mbx_node_free_raw(p);")
            else:
                c.append(f"    {free_fn}(p);")
            c.append(f"  }}")
            c.append(f"}}")
        elif mbt == "GpuSink":
            c.append("void mbx_custom_gpusink_mark_dead(BuiGpuSink *p);")
            c.append(f"static void {finalize}(void *self) {{")
            c.append(f"  MbBox *b = (MbBox *)self;")
            c.append(f"  if (b && b->owned && b->ptr) {{")
            c.append(f"    mbx_custom_gpusink_mark_dead((BuiGpuSink *)b->ptr);")
            c.append(f"    b->ptr = NULL;")
            c.append(f"    b->owned = 0;")
            c.append(f"  }}")
            c.append(f"}}")
        else:
            c.append(f"static void {finalize}(void *self) {{ (void)self; }}")
        if mbt == "TextRun":
            c.append(f"static void *mb_{mbt.lower()}_box({base} *p, int owned) {{")
            c.append(f"  if (!p) return NULL;")
            c.append(f"  uint32_t gen = (uint32_t)BUI_text_generation();")
            c.append(f"  MbTextRunBox *tb = (MbTextRunBox *)moonbit_make_external_object({finalize}, sizeof(MbTextRunBox));")
            c.append(f"  MbBox *b = &tb->box;")
            c.append(f"  b->magic = MB_MAGIC_{mbt};")
            c.append(f"  b->ptr = p;")
            c.append(f"  b->owned = owned;")
            c.append(f"  tb->gen = gen;")
            c.append(f"  return b;")
            c.append(f"}}")
        else:
            c.append(f"static void *mb_{mbt.lower()}_box({base} *p, int owned) {{")
            c.append(f"  if (!p) return NULL;")
            c.append(f"  MbBox *b = (MbBox *)moonbit_make_external_object({finalize}, sizeof(MbBox));")
            c.append(f"  b->magic = MB_MAGIC_{mbt};")
            c.append(f"  b->ptr = p;")
            c.append(f"  b->owned = owned;")
            if mbt == "TreeItem":
                c.append(f"  mbx_treeitem_track_box(b, p);")
            c.append(f"  return b;")
            c.append(f"}}")
        if mbt == "TextRun":
            c.append(f"static {base} *mb_{mbt.lower()}_ptr(void *h) {{")
            c.append(f"  MbBox *b = (MbBox *)h;")
            c.append(f"  if (!b || b->magic != MB_MAGIC_{mbt} || !b->ptr) return NULL;")
            c.append(f"  if (((MbTextRunBox *)b)->gen != (uint32_t)BUI_text_generation()) return NULL;")
            c.append(f"  return ({base} *)b->ptr;")
            c.append(f"}}")
        else:
            c.append(f"static {base} *mb_{mbt.lower()}_ptr(void *h) {{")
            c.append(f"  MbBox *b = (MbBox *)h;")
            c.append(f"  if (!b || b->magic != MB_MAGIC_{mbt}) return NULL;")
            c.append(f"  return ({base} *)b->ptr;")
            c.append(f"}}")
        c.append("")
        # MoonBit side: null check helper
        mb.append("///|")
        mb.append(f"#borrow(h)")
        mb.append(f'extern "c" fn ffi_{mbt.lower()}_is_null(h : {mbt}) -> Bool = "mb_handle_is_null"')
        mb.append("///|")
        mb.append(f"fn {mbt.lower()}_opt(h : {mbt}) -> {mbt}? {{")
        mb.append(f"  if ffi_{mbt.lower()}_is_null(h) {{ None }} else {{ Some(h) }}")
        mb.append("}")
        mb.append("///|")
        mb.append(f"#borrow(h)")
        mb.append(f'extern "c" fn ffi_{mbt.lower()}_id(h : {mbt}) -> UInt64 = "mb_handle_id"')
        mb.append("///|")
        mb.append(f"fn {mbt.lower()}_handle_id(h : {mbt}) -> UInt64 {{")
        mb.append(f"  ffi_{mbt.lower()}_id(h)")
        mb.append("}")
        mb.append("///|")
        mb.append(f"#borrow(h)")
        mb.append(f'extern "c" fn ffi_{mbt.lower()}_owned(h : {mbt}) -> Bool = "mb_handle_owned"')
        if free_fn:
            own_desc = (
                f"Returns `true` while this `{mbt}` box owns a live C object (released by `{short_name(free_fn)}` "
                "or the GC finalizer). Borrowed boxes and already-freed boxes return `false`."
            )
        else:
            own_desc = (
                f"Returns `true` while this `{mbt}` box is marked as owning its resource. "
                "Borrowed and already-released boxes return `false`."
            )
        mb.extend(top_doc_lines(desc_paras=[own_desc]))
        mb.append(f"pub fn {mbt}::is_owned(self : {mbt}) -> Bool {{")
        mb.append(f"  ffi_{mbt.lower()}_owned(self)")
        mb.append("}")
        mb.append("")
    return "\n".join(c) + "\n", "\n".join(mb) + "\n"


def skipped_fields_for(cname: str) -> list[tuple[str, str]]:
    fields = STRUCT_FIELDS[cname]
    seen = {f["name"] for f in fields}
    out: list[tuple[str, str]] = []
    labels = {
        "string": "C string pointer",
        "pointer": "raw pointer",
        "char": "C char",
        "struct array": "struct array",
        "declarator": "complex declarator",
    }
    for f in fields:
        if f["kind"] != "skip":
            continue
        why = f.get("why", "")
        if why.startswith("array len"):
            label = "non-constant array length"
        elif why.startswith("type "):
            label = f"unsupported field type `{why[5:]}`"
        else:
            label = labels.get(why, why or "unsupported declarator")
        out.append((f["name"], label))
    for raw in STRUCTS_RAW[cname]:
        if "(*" in raw.replace(" ", ""):
            for m in re.finditer(r"\(\s*\*\s*([A-Za-z_]\w*)\s*\)", raw):
                nm = m.group(1)
                if nm not in seen and all(n != nm for n, _ in out):
                    out.append((nm, "callback function pointer"))
    return out


def _ctype_note(f: dict) -> list[str]:
    ctype = f.get("ctype")
    if ctype and ctype not in ("int", "float", "double"):
        return [f"C field type: `{ctype}`."]
    return []


TRACKED_CSTR_SLOTS = {
    "A11yNode": 3,
    "A11yRequest": 1,
    "Stagger": 2,
    "WidgetDraw": 2,
    "ImeEvent": 2,
}


def gen_structs():
    c = []
    mb = []
    c.append("/* ---- struct boxes (value structs, GC managed) ----------------------- */")
    c.append("")
    for i, (cname, mbname) in enumerate(STRUCT_MB.items()):
        magic = C_MAGIC_BASE_STRUCT + i
        k = TRACKED_CSTR_SLOTS.get(mbname)
        c.append(f"#define MB_MAGIC_{mbname} 0x{magic:08X}u")
        if k:
            c.append(f"typedef struct {{ uint32_t magic; {cname} v; char *owned[{k}]; }} Mb{mbname};")
            c.append(
                f"static void mb_{mbname}_strbox_finalize(void *self) {{ "
                f"Mb{mbname} *b = (Mb{mbname} *)self; if (b) mbx_free_owned_cstrs(b->owned, {k}); }}"
            )
            fin = f"mb_{mbname}_strbox_finalize"
        else:
            c.append(f"typedef struct {{ uint32_t magic; {cname} v; }} Mb{mbname};")
            fin = "mb_noop_finalize"
        c.append(f"static void *mb_{mbname}_val(const {cname} *src) {{")
        c.append(f"  Mb{mbname} *b = (Mb{mbname} *)moonbit_make_external_object({fin}, sizeof(Mb{mbname}));")
        c.append(f"  b->magic = MB_MAGIC_{mbname};")
        c.append(f"  b->v = *src;")
        if k:
            c.append(f"  memset(b->owned, 0, sizeof(b->owned));")
        c.append(f"  return b;")
        c.append(f"}}")
        c.append(f"static {cname} *mb_{mbname}_ptr(void *h) {{")
        c.append(f"  Mb{mbname} *b = (Mb{mbname} *)h;")
        c.append(f"  return (b && b->magic == MB_MAGIC_{mbname}) ? &b->v : NULL;")
        c.append(f"}}")
        c.append(f"MOONBIT_FFI_EXPORT void *mb_{mbname}_new(void) {{")
        c.append(f"  Mb{mbname} *b = (Mb{mbname} *)moonbit_make_external_object({fin}, sizeof(Mb{mbname}));")
        c.append(f"  b->magic = MB_MAGIC_{mbname};")
        c.append(f"  memset(&b->v, 0, sizeof(b->v));")
        if k:
            c.append(f"  memset(b->owned, 0, sizeof(b->owned));")
        c.append(f"  return b;")
        c.append(f"}}")
        c.append("")
        si = HEADER_DOCS.struct_info(cname, [f["name"] for f in STRUCT_FIELDS[cname]])
        mb.extend(struct_type_doc_lines(cname, mbname, si, skipped_fields_for(cname)))
        mb.append(f"#external")
        mb.append(f"pub type {mbname}")
        mb.append("")
        mb.append("///|")
        mb.append(f'extern "c" fn ffi_{mbname}_new() -> {mbname} = "mb_{mbname}_new"')
        mb.append("")
        new_desc = [
            f"Allocates a zero-initialized `{mbname}` box wrapping C `{cname}`.",
            "The box memory is managed and freed by the MoonBit GC (no manual free function). "
            "Scalar and array fields start at `0` and nested struct fields are zeroed structs; "
            "string, pointer and callback fields start `NULL`.",
        ]
        if cname == "BKInertia":
            new_desc.append(
                "Physics note: all-zero inertia fields are finite so C keeps them (zero bounds and tiny time "
                "constant). Prefer `inertia_default(velocity)` and then adjust fields."
            )
        elif cname == "BKMotionVars":
            new_desc.append(
                "Defaults note: zero-init leaves `duration`/`ease`/`overwrite` at 0. Prefer "
                "`motion_vars_default()` and then adjust fields (or pass default vars to tween/timeline APIs)."
            )
        mb.extend(top_doc_lines(desc_paras=new_desc))
        mb.append(f"pub fn {mbname}::new() -> {mbname} {{")
        mb.append(f"  ffi_{mbname}_new()")
        mb.append(f"}}")
        mb.append("")

        for f in STRUCT_FIELDS[cname]:
            if f["kind"] == "skip":
                continue
            fn = f["name"]
            kind = f["kind"]
            mbt = f["mb"]
            fdoc = [x for x in (si.get("fields", {}).get(fn) or []) if x]
            if fdoc and re.fullmatch(r"-?\d+(?:\.\d+)?", fdoc[0].strip()):
                fnote = f"Default value: `{fdoc[0].strip()}`."
            else:
                fnote = _ensure_period(_cap1(fdoc[0])) if fdoc else None
            if kind in ("int", "uint64", "float", "double"):
                c.append(f"MOONBIT_FFI_EXPORT {c_ret_of(kind)} mb_{mbname}_get_{fn}(void *h) {{")
                c.append(f"  {cname} *p = mb_{mbname}_ptr(h);")
                c.append(f"  return p ? ({c_ret_of(kind)})p->{fn} : {c_zero_of(kind)};")
                c.append(f"}}")
                c.append(f"MOONBIT_FFI_EXPORT void mb_{mbname}_set_{fn}(void *h, {c_param_of(kind)} v) {{")
                c.append(f"  {cname} *p = mb_{mbname}_ptr(h);")
                c.append(f"  if (p) p->{fn} = ({c_field_of(kind)})v;")
                c.append(f"}}")
                mb.append("///|")
                mb.append(f'#borrow(self)')
                mb.append(f'extern "c" fn ffi_{mbname}_get_{fn}(self : {mbname}) -> {mbt} = "mb_{mbname}_get_{fn}"')
                mb.append("///|")
                mb.append(f'#borrow(self)')
                mb.append(f'extern "c" fn ffi_{mbname}_set_{fn}(self : {mbname}, v : {mbt}) -> Unit = "mb_{mbname}_set_{fn}"')
                scalar_notes = ([fnote] if fnote else []) + _ctype_note(f)
                mb.extend(top_doc_lines(desc_paras=[f"Returns the value of field `{fn}` of `{cname}`."], note_paras=scalar_notes))
                mb.append(f"pub fn {mbname}::get_{fn}(self : {mbname}) -> {mbt} {{")
                mb.append(f"  ffi_{mbname}_get_{fn}(self)")
                mb.append("}")
                mb.append("///|")
                mb.extend(top_doc_lines(desc_paras=[f"Sets field `{fn}` of `{cname}` to `v`."], note_paras=scalar_notes))
                mb.append(f"pub fn {mbname}::set_{fn}(self : {mbname}, v : {mbt}) -> Unit {{")
                mb.append(f"  ffi_{mbname}_set_{fn}(self, v)")
                mb.append("}")
                mb.append("")
            elif kind == "array":
                n = f["len"]
                c.append(f"MOONBIT_FFI_EXPORT {c_ret_of(kind, mbt)} mb_{mbname}_get_{fn}(void *h, int32_t i) {{")
                c.append(f"  {cname} *p = mb_{mbname}_ptr(h);")
                c.append(f"  if (!p || i < 0 || i >= {n}) return {c_zero_of_mb(mbt)};")
                c.append(f"  return ({c_ret_of(kind, mbt)})p->{fn}[i];")
                c.append(f"}}")
                c.append(f"MOONBIT_FFI_EXPORT void mb_{mbname}_set_{fn}(void *h, int32_t i, {c_param_of_mb(mbt)} v) {{")
                c.append(f"  {cname} *p = mb_{mbname}_ptr(h);")
                c.append(f"  if (p && i >= 0 && i < {n}) p->{fn}[i] = ({c_field_of_mb(mbt)})v;")
                c.append(f"}}")
                mb.append("///|")
                mb.append(f'#borrow(self)')
                mb.append(f'extern "c" fn ffi_{mbname}_get_{fn}(self : {mbname}, i : Int) -> {mbt} = "mb_{mbname}_get_{fn}"')
                mb.append("///|")
                mb.append(f'#borrow(self)')
                mb.append(f'extern "c" fn ffi_{mbname}_set_{fn}(self : {mbname}, i : Int, v : {mbt}) -> Unit = "mb_{mbname}_set_{fn}"')
                arr_notes = ([fnote] if fnote else []) + _ctype_note(f)
                mb.extend(
                    top_doc_lines(
                        desc_paras=[f"Reads element `i` of array field `{fn}` (length {n}) of `{cname}`; out-of-range `i` returns zero."],
                        note_paras=arr_notes,
                    )
                )
                mb.append(f"pub fn {mbname}::get_{fn}(self : {mbname}, i : Int) -> {mbt} {{")
                mb.append(f"  ffi_{mbname}_get_{fn}(self, i)")
                mb.append("}")
                mb.append("///|")
                mb.extend(
                    top_doc_lines(
                        desc_paras=[f"Sets element `i` of array field `{fn}` (length {n}) of `{cname}`; out-of-range `i` is ignored."],
                        note_paras=arr_notes,
                    )
                )
                mb.append(f"pub fn {mbname}::set_{fn}(self : {mbname}, i : Int, v : {mbt}) -> Unit {{")
                mb.append(f"  ffi_{mbname}_set_{fn}(self, i, v)")
                mb.append("}")
                mb.append("")
            elif kind == "nested":
                sub_c = f["ctype"]
                sub_mb = f["mb"]
                c.append(f"MOONBIT_FFI_EXPORT void *mb_{mbname}_get_{fn}(void *h) {{")
                c.append(f"  {cname} *p = mb_{mbname}_ptr(h);")
                c.append(f"  if (!p) return NULL;")
                c.append(f"  return mb_{sub_mb}_val(&p->{fn});")
                c.append(f"}}")
                c.append(f"MOONBIT_FFI_EXPORT void mb_{mbname}_set_{fn}(void *h, void *sub) {{")
                c.append(f"  {cname} *p = mb_{mbname}_ptr(h);")
                c.append(f"  {sub_c} *s = mb_{sub_mb}_ptr(sub);")
                c.append(f"  if (p && s) p->{fn} = *s;")
                c.append(f"}}")
                mb.append("///|")
                mb.append(f'#borrow(self)')
                mb.append(f'extern "c" fn ffi_{mbname}_get_{fn}(self : {mbname}) -> {sub_mb} = "mb_{mbname}_get_{fn}"')
                mb.append("///|")
                mb.append(f'#borrow(self, sub)')
                mb.append(f'extern "c" fn ffi_{mbname}_set_{fn}(self : {mbname}, sub : {sub_mb}) -> Unit = "mb_{mbname}_set_{fn}"')
                mb.extend(
                    top_doc_lines(
                        desc_paras=[
                            f"Returns a copy of nested struct field `{fn}` of `{cname}` (C field `{sub_c}`) in a new `{sub_mb}` box.",
                            f"The returned box is a value copy: editing its fields does not change the parent struct until written back with `set_{fn}`.",
                        ],
                        note_paras=([fnote] if fnote else []),
                    )
                )
                mb.append(f"pub fn {mbname}::get_{fn}(self : {mbname}) -> {sub_mb} {{")
                mb.append(f"  ffi_{mbname}_get_{fn}(self)")
                mb.append("}")
                mb.append("///|")
                mb.extend(
                    top_doc_lines(
                        desc_paras=[
                            f"Copies `v` into nested struct field `{fn}` of `{cname}`.",
                            "Copies by value: later changes to `v` do not change the parent struct.",
                        ],
                        note_paras=([fnote] if fnote else []),
                    )
                )
                mb.append(f"pub fn {mbname}::set_{fn}(self : {mbname}, v : {sub_mb}) -> Unit {{")
                mb.append(f"  ffi_{mbname}_set_{fn}(self, v)")
                mb.append("}")
                mb.append("")
        c.append("")
    return "\n".join(c) + "\n", "\n".join(mb) + "\n"


def c_ret_of(kind, mb=None):
    if mb is not None:
        return {"Int": "int32_t", "Float": "float", "Double": "double", "UInt64": "uint64_t"}[mb]
    return {"int": "int32_t", "uint64": "uint64_t", "float": "float", "double": "double"}[kind]


def c_param_of(kind):
    return {"int": "int32_t", "uint64": "uint64_t", "float": "float", "double": "double"}[kind]


def c_field_of(kind):
    return {"int": "int", "uint64": "uint64_t", "float": "float", "double": "double"}[kind]


def c_zero_of(kind):
    return {"int": "0", "uint64": "0", "float": "0.0f", "double": "0.0"}[kind]


def c_param_of_mb(mb):
    return {"Int": "int32_t", "Float": "float", "Double": "double", "UInt64": "uint64_t"}[mb]


def c_field_of_mb(mb):
    return {"Int": "int", "Float": "float", "Double": "double", "UInt64": "uint64_t"}[mb]


def c_zero_of_mb(mb):
    return {"Int": "0", "Float": "0.0f", "Double": "0.0", "UInt64": "0"}[mb]


# ---------------------------------------------------------------------------
# main
# ---------------------------------------------------------------------------

def main():
    ap = argparse.ArgumentParser()
    g = ap.add_mutually_exclusive_group()
    g.add_argument("--check", action="store_true", help="verify generated files without writing")
    g.add_argument("--write", action="store_true", help="write generated files (default)")
    args = ap.parse_args()
    check_only = args.check
    auto_funcs = []
    manual_funcs = []
    for fn in API:
        if fn["name"] in FREE_FUNC_TO_HANDLE:
            continue  # custom wrapper emitted below
        if fn["name"] in MANUAL_FUNCS:
            manual_funcs.append(fn)
            continue
        auto_funcs.append(fn)

    # sanity: every auto function type must classify and have real summary prose
    errors = []
    for fn in auto_funcs:
        try:
            split_params(fn)
            classify_return(fn["name"], fn["qual"])
        except Exception as ex:
            errors.append(str(ex))
            continue
        hinfo = HEADER_DOCS.function_info(fn["name"])
        if not hinfo["paras"] and not hinfo["inline"] and not API_DOCS["functions"].get(fn["name"], {}).get("summary"):
            errors.append(f"missing doc summary for {fn['name']} (add an entry to scripts/api_docs.json)")
    if errors:
        print("unsupported types in auto functions:", file=sys.stderr)
        for e in errors:
            print("  ", e, file=sys.stderr)
        return 1

    c_handles, mb_handle_helpers = gen_handles()
    c_structs, mb_structs = gen_structs()

    c_funcs = []
    ffi_parts = []
    pub_parts = []
    seen_short = {}
    for fn in auto_funcs:
        cw, ffi_params, borrow, ret = gen_c_wrapper(fn)
        c_funcs.append(cw)
        ffi, pub = gen_ffi_and_public(fn, (ffi_params, borrow))
        ffi_parts.append(ffi)
        pub_parts.append(pub)
        short = short_name(fn["name"])
        if short in seen_short:
            errors.append(f"duplicate short name {short}")
        seen_short[short] = fn["name"]

    # free functions: custom wrappers that respect owned/borrowed boxes
    free_wrappers = []
    for free_fn, (base, mbt, _f) in FREE_FUNC_TO_HANDLE.items():
        if mbt == "TreeItem":
            drop = "mbx_treeitem_untrack_box(b);\n    mbx_treeitem_drop_box(p);"
        elif mbt == "Node":
            drop = "mbx_node_free_raw(p);"
        else:
            drop = f"{free_fn}(p);"
        free_wrappers.append(
            f"""MOONBIT_FFI_EXPORT void mb_{free_fn}(void *h) {{
  MbBox *b = (MbBox *)h;
  if (b && b->magic == MB_MAGIC_{mbt} && b->owned && b->ptr) {{
    {base} *p = ({base} *)b->ptr;
    b->ptr = NULL;
    b->owned = 0;
    {drop}
  }}
}}""")

    c_out = []
    c_out.append("/* Machine generated by scripts/gen_bindings.py -- do not edit by hand. */")
    c_out.append(c_handles)
    c_out.append(c_structs)
    c_out.append("/* ---- free functions (owned boxes release, borrowed boxes are no-ops) - */")
    c_out.append("")
    c_out.extend(free_wrappers)
    c_out.append("")
    c_out.append("/* ---- 1:1 wrappers --------------------------------------------------- */")
    c_out.append("")
    c_out.extend(c_funcs)

    handle_types = []
    for base, mbt, free_fn in HANDLES:
        handle_types.extend(handle_type_doc_lines(base, mbt, free_fn))
        handle_types.append("#external")
        handle_types.append(f"pub type {mbt}")
        handle_types.append("")
    ffi_out = (
        "// Machine generated by scripts/gen_bindings.py -- do not edit by hand.\n\n"
        + "\n".join(handle_types)
        + "\n"
        + "\n".join(ffi_parts)
    )
    pub_out = (
        "// Machine generated by scripts/gen_bindings.py -- do not edit by hand.\n\n"
        + mb_handle_helpers
        + "\n"
        + "\n".join(pub_parts)
    )
    # free function public bindings (MoonBit)
    for free_fn, (base, mbt, _f) in FREE_FUNC_TO_HANDLE.items():
        short = short_name(free_fn)
        ffi_out += (
            "///|\n"
            "#borrow(node)\n"
            f'extern "c" fn ffi_{free_fn}(node : {mbt}) -> Unit = "mb_{free_fn}"\n\n'
        )
        free_desc = (
            f"Releases an owned `{mbt}` handle via `{free_fn}` and clears this box (`is_owned()` becomes `false`). "
            "Borrowed boxes and already-released boxes are untouched (no-op; never double-frees)."
        )
        free_notes = [HANDLE_FREE_NOTES.get(mbt, "")] if HANDLE_FREE_NOTES.get(mbt) else []
        free_notes.append(f"A GC finalizer also releases boxes that still own their C object. C: `{free_fn}`")
        pre_free_hooks = {
            "BK_node_free": "node_forget_callback_maps_before_free(node)",
            "BK_video_free": "video_forget_listener_before_free(node)",
            "BK_window_free": "window_forget_callbacks(node)",
            "BK_context_free": "context_forget_host(node)",
        }
        hook = pre_free_hooks.get(free_fn)
        pre_line = f"{hook}\n  " if hook else ""
        pub_out += (
            "\n".join(top_doc_lines(desc_paras=[free_desc], note_paras=free_notes)) + "\n"
            f"pub fn {short}(node : {mbt}) -> Unit {{\n"
            f"  {pre_line}ffi_{free_fn}(node)\n"
            "}\n\n"
        )

    consts = []
    consts.append("// Machine generated by scripts/gen_bindings.py -- do not edit by hand.")
    consts.append("")
    for name, val in CONSTANTS:
        consts.extend(constant_doc_lines(name, val=val))
        if -2147483648 <= val <= 2147483647:
            consts.append(f"pub const {name} : Int = {val}")
        else:
            consts.append(f"pub const {name} : Int64 = {val}L")
    for name, sval in STRING_CONSTANTS:
        esc = sval.replace("\\", "\\\\").replace('"', '\\"')
        consts.extend(constant_doc_lines(name, sval=sval))
        consts.append(f'pub const {name} : String = "{esc}"')
    consts_out = "\n".join(consts) + "\n"

    if errors:
        for e in errors:
            print("error:", e, file=sys.stderr)
        return 1

    files = {
        "wrapper_gen.c": "\n".join(c_out),
        "ffi_gen.mbt": ffi_out,
        "bindings_gen.mbt": pub_out,
        "structs_gen.mbt": mb_structs,
        "constants_gen.mbt": consts_out,
    }
    for name, content in files.items():
        path = os.path.join(SRC, name)
        if check_only:
            old = open(path, encoding="utf-8").read() if os.path.isfile(path) else None
            if old != content:
                print(f"out of date: {name}", file=sys.stderr)
                return 1
        else:
            with open(path, "w", encoding="utf-8", newline="\n") as f:
                f.write(content)
    print(f"auto functions: {len(auto_funcs)}, manual: {len(manual_funcs)}, constants: {len(CONSTANTS)} (+{len(STRING_CONSTANTS)} string), structs: {len(STRUCT_MB)}")
    if not check_only:
        # touch wrapper.c so moon recompiles the stub that includes wrapper_gen.c
        os.utime(os.path.join(SRC, "wrapper.c"), None)
        print("wrote src/{wrapper_gen.c,ffi_gen.mbt,bindings_gen.mbt,structs_gen.mbt,constants_gen.mbt}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
