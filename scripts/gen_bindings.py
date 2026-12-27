#!/usr/bin/env python3
"""Generate the 1:1 @bui bindings for the BUI C API.

Inputs (checked in):
  scripts/api_spec.json     function declarations extracted from the 4 public headers plus GPU_backend_sink.h
  scripts/structs_spec.json struct field lists extracted from the same headers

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
    doc = f"/// C: `{c_decl(fn)}`"
    lines = ["///|", doc]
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
    for i, (base, mbt, free_fn) in enumerate(HANDLES):
        magic = C_MAGIC_BASE_HANDLE + i
        finalize = f"mb_{mbt.lower()}_finalize"
        c.append(f"#define MB_MAGIC_{mbt} 0x{magic:08X}u")
        if free_fn:
            c.append(f"static void {finalize}(void *self) {{")
            c.append(f"  MbBox *b = (MbBox *)self;")
            c.append(f"  if (b && b->owned && b->ptr) {{")
            c.append(f"    {base} *p = ({base} *)b->ptr;")
            c.append(f"    b->ptr = NULL;")
            c.append(f"    b->owned = 0;")
            if mbt == "TreeItem":
                c.append(f"    mbx_treeitem_drop_box(p);")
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
        c.append(f"static void *mb_{mbt.lower()}_box({base} *p, int owned) {{")
        c.append(f"  if (!p) return NULL;")
        c.append(f"  MbBox *b = (MbBox *)moonbit_make_external_object({finalize}, sizeof(MbBox));")
        c.append(f"  b->magic = MB_MAGIC_{mbt};")
        c.append(f"  b->ptr = p;")
        c.append(f"  b->owned = owned;")
        c.append(f"  return b;")
        c.append(f"}}")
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
        mb.append("///|")
        mb.append(f"/// `true` while this handle owns its C object (its free function will release it).")
        mb.append(f"pub fn {mbt}::is_owned(self : {mbt}) -> Bool {{")
        mb.append(f"  ffi_{mbt.lower()}_owned(self)")
        mb.append("}")
        mb.append("")
    return "\n".join(c) + "\n", "\n".join(mb) + "\n"


def gen_structs():
    c = []
    mb = []
    c.append("/* ---- struct boxes (value structs, GC managed) ----------------------- */")
    c.append("")
    for i, (cname, mbname) in enumerate(STRUCT_MB.items()):
        magic = C_MAGIC_BASE_STRUCT + i
        c.append(f"#define MB_MAGIC_{mbname} 0x{magic:08X}u")
        c.append(f"typedef struct {{ uint32_t magic; {cname} v; }} Mb{mbname};")
        c.append(f"static void *mb_{mbname}_val(const {cname} *src) {{")
        c.append(f"  Mb{mbname} *b = (Mb{mbname} *)moonbit_make_external_object(mb_noop_finalize, sizeof(Mb{mbname}));")
        c.append(f"  b->magic = MB_MAGIC_{mbname};")
        c.append(f"  b->v = *src;")
        c.append(f"  return b;")
        c.append(f"}}")
        c.append(f"static {cname} *mb_{mbname}_ptr(void *h) {{")
        c.append(f"  Mb{mbname} *b = (Mb{mbname} *)h;")
        c.append(f"  return (b && b->magic == MB_MAGIC_{mbname}) ? &b->v : NULL;")
        c.append(f"}}")
        c.append(f"MOONBIT_FFI_EXPORT void *mb_{mbname}_new(void) {{")
        c.append(f"  Mb{mbname} *b = (Mb{mbname} *)moonbit_make_external_object(mb_noop_finalize, sizeof(Mb{mbname}));")
        c.append(f"  b->magic = MB_MAGIC_{mbname};")
        c.append(f"  memset(&b->v, 0, sizeof(b->v));")
        c.append(f"  return b;")
        c.append(f"}}")
        c.append("")
        mb.append("///|")
        mb.append(f"/// Opaque boxed value struct wrapping the C `{cname}` struct.")
        mb.append(f"#external")
        mb.append(f"pub type {mbname}")
        mb.append("")
        mb.append("///|")
        mb.append(f'extern "c" fn ffi_{mbname}_new() -> {mbname} = "mb_{mbname}_new"')
        mb.append("")
        mb.append("///|")
        mb.append(f"/// Allocates a zero-initialised `{cname}` handle.")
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
                mb.append("///|")
                mb.append(f"/// Returns the value of field `{fn}` of `{cname}`.")
                mb.append(f"pub fn {mbname}::get_{fn}(self : {mbname}) -> {mbt} {{")
                mb.append(f"  ffi_{mbname}_get_{fn}(self)")
                mb.append("}")
                mb.append("///|")
                mb.append(f"/// Sets field `{fn}` of `{cname}` to `v`.")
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
                mb.append("///|")
                mb.append(f"/// Reads element `i` of array field `{fn}` (length {n}) of `{cname}`; out-of-range `i` returns zero.")
                mb.append(f"pub fn {mbname}::get_{fn}(self : {mbname}, i : Int) -> {mbt} {{")
                mb.append(f"  ffi_{mbname}_get_{fn}(self, i)")
                mb.append("}")
                mb.append("///|")
                mb.append(f"/// Sets element `i` of array field `{fn}` (length {n}) of `{cname}`; out-of-range `i` is ignored.")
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
                mb.append("///|")
                mb.append(f"/// Returns a copy of nested struct field `{fn}` of `{cname}`.")
                mb.append(f"pub fn {mbname}::get_{fn}(self : {mbname}) -> {sub_mb} {{")
                mb.append(f"  ffi_{mbname}_get_{fn}(self)")
                mb.append("}")
                mb.append("///|")
                mb.append(f"/// Copies `sub` into nested struct field `{fn}` of `{cname}`.")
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

    # sanity: every auto function type must classify
    errors = []
    for fn in auto_funcs:
        try:
            split_params(fn)
            classify_return(fn["name"], fn["qual"])
        except Exception as ex:
            errors.append(str(ex))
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
        drop = "mbx_treeitem_drop_box(p);" if mbt == "TreeItem" else f"{free_fn}(p);"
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
    for base, mbt, _free in HANDLES:
        handle_types.append("///|")
        handle_types.append(f"/// Opaque handle to a C `{base}` BUI object (`{mbt}`).")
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
        pub_out += (
            "///|\n"
            f"/// Frees an owned `{mbt}` handle. A borrowed handle is left untouched.\n"
            f"pub fn {short}(node : {mbt}) -> Unit {{\n"
            f"  ffi_{free_fn}(node)\n"
            "}\n\n"
        )

    consts = []
    consts.append("// Machine generated by scripts/gen_bindings.py -- do not edit by hand.")
    consts.append("")
    for name, val in CONSTANTS:
        consts.append("///|")
        consts.append(f"/// C macro constant `{name}` (numeric value `{val}`).")
        if -2147483648 <= val <= 2147483647:
            consts.append(f"pub const {name} : Int = {val}")
        else:
            consts.append(f"pub const {name} : Int64 = {val}L")
    for name, sval in STRING_CONSTANTS:
        esc = sval.replace("\\", "\\\\").replace('"', '\\"')
        consts.append("///|")
        consts.append(f"/// C macro string constant `{name}` (`{sval}`).")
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
