#!/usr/bin/env python3
"""Generate src/ui/html/elements_gen.mbt from the rabbita 0.18.0 html mbti.

The 117 element constructors (minus `style_tag`, which we do not provide) keep
rabbita's names, positional children and named attribute parameters, but:
  * `style? : Array[String]` becomes `style? : @style.Style`;
  * every other optional parameter is forwarded to our `Attrs` (so `href`,
    `disabled`, `placeholder`, ... remain available to the runtime);
  * event parameters store typed handlers in `Attrs`.

Usage:
  python scripts/gen_html.py            # rewrite src/ui/html/elements_gen.mbt
  python scripts/gen_html.py --check    # fail if the file is out of date
"""

from __future__ import annotations

import argparse
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SPEC = os.path.join(ROOT, "scripts", "rabbita_html.mbti")
OUT = os.path.join(ROOT, "src", "ui", "html", "elements_gen.mbt")
ATTRS_OUT = os.path.join(ROOT, "src", "ui", "html", "attrs_gen.mbt")

SKIP = {"fragment", "text", "memo", "memo_by", "node", "style_tag"}

# parameters forwarded through dedicated Attrs fields
SPECIAL_OPTIONAL = {"style", "id", "class", "title", "hidden", "attrs"}

EVENT_HOOKS = {
    "@cmd.Cmd": ("on_cmd", "cmd"),
    "@cmd.Emit[@common.Mouse]": ("on_mouse", "mouse"),
    "@cmd.Emit[@common.Keyboard]": ("on_key", "key"),
    "@cmd.Emit[@common.Scroll]": ("on_scroll_emit", "scroll"),
    "@cmd.Emit[String]": ("on_text", "text"),
    "@cmd.Emit[Bool]": ("on_bool", "bool"),
    "@cmd.Emit[Double]": ("on_double", "double"),
}

ELEM_RE = re.compile(r"^pub fn(\[[^\]]+\])? ([A-Za-z_][A-Za-z0-9_]*)\((.*)\) -> Html$")


def map_type(t: str) -> str:
    t = t.strip()
    if t == "Array[String]":
        return "@style.Style"
    return t


def attr_name(param: str, typ: str) -> str:
    if param == "input_type":
        return "type"
    return param[:-1] if param.endswith("_") else param


def parse_params(body: str) -> list[dict]:
    """Split a parameter list on top-level commas."""
    parts: list[str] = []
    depth = 0
    cur = ""
    for ch in body:
        if ch in "[<(":
            depth += 1
        elif ch in "]>":
            depth -= 1
        if ch == "," and depth == 0:
            parts.append(cur.strip())
            cur = ""
        else:
            cur += ch
    if cur.strip():
        parts.append(cur.strip())
    out = []
    for p in parts:
        if "? : " in p:
            name, typ = p.split("? : ", 1)
            out.append({"kind": "optional", "name": name.strip(), "type": typ.strip()})
        elif "~ : " in p:
            name, typ = p.split("~ : ", 1)
            out.append({"kind": "labeled", "name": name.strip(), "type": typ.strip()})
        else:
            typ = p.strip()
            name = ""
            if typ == "C":
                name = "child"
            elif typ == "Array[Html]":
                name = "children"
            elif typ == "String":
                name = "text_value"
            elif typ == "Attrs":
                name = "attrs_value"
            out.append({"kind": "positional", "name": name, "type": typ})
    return out


def gen_function(fn_name: str, generic: str | None, params: list[dict]) -> str:
    sig_params = []
    child = None
    for p in params:
        if p["kind"] == "positional":
            if p["type"] == "C":
                child = p
                sig_params.append(f"{p['name']} : C")
            else:
                child = p
                sig_params.append(f"{p['name']} : {map_type(p['type'])}")
        elif p["kind"] == "optional":
            sig_params.append(f"{p['name']}? : {map_type(p['type'])}")
        else:
            sig_params.append(f"{p['name']}~ : {map_type(p['type'])}")

    head = "pub fn[C : IsChildren] " if generic else "pub fn "
    tag = fn_name.rstrip("_")
    doc = [f"/// Creates a `<{tag}>` HTML element as an `@html.Html` node."]
    pos_names = [p["name"] for p in params if p["kind"] == "positional"]
    if pos_names:
        if "text_value" in pos_names:
            doc.append("/// `text_value` is the text content of the element.")
        elif "children" in pos_names:
            doc.append("/// `children` is the array of child elements.")
        else:
            doc.append(f"/// `{pos_names[0]}` accepts child content convertible via `IsChildren`.")
    doc.append("/// Optional `style` takes a typed `@style.Style`; other named parameters are forwarded")
    doc.append("/// to `Attrs` as HTML attributes or typed event handlers.")
    lines = doc + [f"{head}{fn_name}("]
    for i, sp in enumerate(sig_params):
        comma = "," if i + 1 < len(sig_params) else ""
        lines.append(f"  {sp}{comma}")
    lines.append(") -> Html {")
    lines.append("  let mut a = Attrs::build()")

    for p in params:
        if p["kind"] == "positional":
            continue
        if p["kind"] == "optional":
            name = p["name"]
            typ = p["type"]
            if name in SPECIAL_OPTIONAL:
                if name == "style":
                    lines.append(
                        f"  match {name} {{ Some(v) => a = a.with_style(v); None => () }}"
                    )
                elif name == "id":
                    lines.append(
                        f"  match {name} {{ Some(v) => a = a.with_id(v); None => () }}"
                    )
                elif name == "class":
                    lines.append(
                        f"  match {name} {{ Some(v) => a = a.with_class(v); None => () }}"
                    )
                elif name == "title":
                    lines.append(
                        f"  match {name} {{ Some(v) => a = a.with_title(v); None => () }}"
                    )
                elif name == "hidden":
                    lines.append(
                        f"  match {name} {{ Some(v) => a = a.with_hidden(v); None => () }}"
                    )
                elif name == "attrs":
                    lines.append(
                        f"  match {name} {{ Some(v) => a = a.merge(v); None => () }}"
                    )
            elif name.startswith("on_"):
                hook = EVENT_HOOKS.get(typ)
                event = name[3:]
                if hook is not None:
                    method = "on_cmd" if hook[0] == "on_cmd" else hook[0]
                    if method == "on_cmd":
                        lines.append(
                            f'  match {name} {{ Some(v) => a = a.on_cmd("{event}", v); None => () }}'
                        )
                    else:
                        lines.append(
                            f'  match {name} {{ Some(v) => a = a.{method}("{event}", v); None => () }}'
                        )
                # unknown event payloads are accepted but not wired
            elif typ in ("String", "Bool", "Int32", "InputType", "Target", "Scope", "Double"):
                key = attr_name(name, typ)
                if typ == "String":
                    lines.append(
                        f'  match {name} {{ Some(v) => a = a.set_str("{key}", v); None => () }}'
                    )
                elif typ == "Bool":
                    lines.append(
                        f'  match {name} {{ Some(v) => a = a.set_bool("{key}", v); None => () }}'
                    )
                elif typ == "Int32":
                    lines.append(
                        f'  match {name} {{ Some(v) => a = a.set_int("{key}", v); None => () }}'
                    )
                elif typ == "Double":
                    lines.append(
                        f'  match {name} {{ Some(v) => a = a.set_str("{key}", v.to_string()); None => () }}'
                    )
                else:
                    lines.append(
                        f'  match {name} {{ Some(v) => a = a.set_str("{key}", v.to_attr()); None => () }}'
                    )
            else:
                # unknown types are ignored in the body
                pass
        elif p["kind"] == "labeled":
            name = p["name"]
            typ = p["type"]
            key = attr_name(name, typ)
            if typ == "String":
                lines.append(f'  a = a.set_str("{key}", {name})')
            elif typ == "Bool":
                lines.append(f'  a = a.set_bool("{key}", {name})')
            elif typ == "Int32":
                lines.append(f'  a = a.set_int("{key}", {name})')
            else:
                lines.append(f'  a = a.set_str("{key}", {name}.to_string())')

    if child is None:
        lines.append("  element(\"" + fn_name.rstrip("_") + "\", a, [])")
    elif child["type"] == "C":
        lines.append(f"  element(\"{fn_name.rstrip('_')}\", a, {child['name']}.to_children())")
    elif child["type"] == "Array[Html]":
        lines.append(f"  element(\"{fn_name.rstrip('_')}\", a, {child['name']})")
    else:
        lines.append(f"  element(\"{fn_name.rstrip('_')}\", a, [])")
    lines.append("}")
    lines.append("")
    return "\n".join(lines)



# ---- Attrs method generation -------------------------------------------------

ATTR_RE = re.compile(r"^pub fn Attrs::([A-Za-z0-9_]+)\((.*)\) -> Self$")

# methods with hand-written semantics in html.mbt (fields / raw CSS / multi-arg)
ATTRS_MANUAL = {
    "build",
    "class",
    "id",
    "title",
    "hidden",
    "inner_html",
    "style",
    "style_attr",
    "attribute",
    "data_set",
    "value_prop",
    "value_int",
    "scope",
    "target",
}


def attr_key(method: str) -> str:
    """Map an Attrs method name to its HTML attribute name."""
    name = method[:-1] if method.endswith("_") else method
    return name.replace("_", "-")


def gen_attr_method(method: str, params: list[str]) -> str | None:
    # params excludes the leading `Self`
    if method in ATTRS_MANUAL:
        return None
    if len(params) == 0:
        if method == "copy":
            return (
                "/// Returns a copy of this `Attrs` with independent value and handler maps.\n"
                "pub fn Attrs::copy(self : Attrs) -> Attrs {\n"
                "  { ..self, values: self.values.copy(), handlers: self.handlers.copy() }\n"
                "}"
            )
        return None
    typ = params[0]
    if typ.startswith("("):
        event = method[3:] if method.startswith("on_") else method
        if event == "dbclick":
            event = "dblclick"
        return (
            f"/// Registers a command-returning handler for the `{event}` event on this `Attrs`.\n"
            f"pub fn Attrs::{method}(self : Attrs, handler : (EventData) -> @cmd.Cmd) -> Attrs {{\n"
            f'  self.add_handler("{event}", handler)\n'
            "}"
        )
    if typ == "String":
        key = attr_key(method)
        return (
            f"/// Sets the `{key}` HTML attribute (string value) on this `Attrs`.\n"
            f"pub fn Attrs::{method}(self : Attrs, value : String) -> Attrs {{\n"
            f'  self.set_str("{key}", value)\n'
            "}"
        )
    if typ == "Bool":
        key = attr_key(method)
        return (
            f"/// Sets the `{key}` HTML attribute (boolean value) on this `Attrs`.\n"
            f"pub fn Attrs::{method}(self : Attrs, value : Bool) -> Attrs {{\n"
            f'  self.set_bool("{key}", value)\n'
            "}"
        )
    if typ == "Int32":
        key = attr_key(method)
        return (
            f"/// Sets the `{key}` HTML attribute (integer value) on this `Attrs`.\n"
            f"pub fn Attrs::{method}(self : Attrs, value : Int32) -> Attrs {{\n"
            f'  self.set_int("{key}", value)\n'
            "}"
        )
    return None


def gen_attrs(text: str) -> tuple[str, int, int]:
    funcs: list[str] = []
    total = 0
    for line in text.splitlines():
        m = ATTR_RE.match(line.strip())
        if not m:
            continue
        total += 1
        method, body = m.group(1), m.group(2)
        parts: list[str] = []
        depth = 0
        cur = ""
        for ch in body:
            if ch in "([":
                depth += 1
            elif ch in ")]":
                depth -= 1
            if ch == "," and depth == 0:
                parts.append(cur.strip())
                cur = ""
            else:
                cur += ch
        if cur.strip():
            parts.append(cur.strip())
        params = [p for p in parts[1:]]
        code = gen_attr_method(method, params)
        if code is not None:
            funcs.append(code)
    out = (
        "// Generated by scripts/gen_html.py from scripts/rabbita_html.mbti\n"
        "// (rabbita 0.18.0 Attrs methods). Do not edit by hand.\n\n"
        + "\n\n".join(funcs)
        + "\n"
    )
    return out, total, len(funcs)


def generate() -> tuple[str, str, int, int, int]:
    """Returns (elements_src, attrs_src, n_elements, attr_total, attr_gen)."""
    text = open(SPEC, encoding="utf-8").read()
    funcs = []
    for line in text.splitlines():
        m = ELEM_RE.match(line.strip())
        if not m:
            continue
        generic, name, body = m.group(1), m.group(2), m.group(3)
        if name in SKIP:
            continue
        params = parse_params(body)
        funcs.append(gen_function(name, generic, params))

    out = (
        "// Generated by scripts/gen_html.py from scripts/rabbita_html.mbti\n"
        "// (rabbita 0.18.0 html element constructors). Do not edit by hand.\n\n"
        + "\n".join(funcs)
    )
    attrs_out, attr_total, attr_gen = gen_attrs(text)
    return out, attrs_out, len(funcs), attr_total, attr_gen


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    args = ap.parse_args()

    out, attrs_out, n_elem, attr_total, attr_gen = generate()
    if args.check:
        for path, expected in ((OUT, out), (ATTRS_OUT, attrs_out)):
            cur = open(path, encoding="utf-8").read() if os.path.isfile(path) else ""
            if cur != expected:
                print(f"{os.path.basename(path)} is out of date; run python scripts/gen_html.py")
                return 1
        print(
            f"gen_html: OK ({n_elem} constructors, {attr_gen}/{attr_total} Attrs methods in sync)"
        )
        return 0
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    open(OUT, "w", encoding="utf-8", newline="\n").write(out)
    open(ATTRS_OUT, "w", encoding="utf-8", newline="\n").write(attrs_out)
    print(f"wrote {OUT} ({n_elem} constructors)")
    print(f"wrote {ATTRS_OUT} ({attr_gen}/{attr_total} Attrs methods)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
