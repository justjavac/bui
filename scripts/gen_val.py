#!/usr/bin/env python3
"""Generate rabbita/src/val_gen.mbt: memoized Val::map2..map9 / view2..view9."""

import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "rabbita", "src", "val_gen.mbt")
NAMES = "ABCDEFGHIJ"


def gen_map(n: int) -> str:
    ins = list(NAMES[:n])
    out = NAMES[n]
    args = [f"self{i} : Val[{t}]" for i, t in enumerate(ins)]
    if n == 2:
        args = [f"self : Val[{ins[0]}]", f"other : Val[{ins[1]}]"]
    cons = ", ".join(f"{t} : Eq" for t in ins) + f", {out}"
    names = [f"v{i}" for i in range(n)]
    tuple_t = ", ".join(ins)
    fn_t = "(" + ", ".join(ins) + f") -> {out}"
    argn = [f"self{i}" for i in range(n)] if n > 2 else ["self", "other"]
    lines = []
    joined = ", ".join(args)
    lines.append(f"/// Combines {n} reactive `Val` cells into one memoized `Val[{out}]` using `f`.")
    lines.append("///")
    lines.append(
        "/// `Val` is pull-based: nothing runs until `.evaluate()` is called. On each `evaluate()`, this cell"
    )
    lines.append(
        f"/// evaluates its {n} input cells and compares each value with the previous evaluation (`Eq`, via `==`)."
    )
    lines.append(
        "/// `f` runs (and its result is cached) only on the first evaluation or when at least one input changed;"
    )
    lines.append("/// otherwise the cached result is returned without calling `f` again.")
    lines.append("///")
    for i, t in enumerate(ins):
        lines.append(f"/// - `{argn[i]}`: Input `Val[{t}]` cell (`Eq` compared on each `evaluate()`).")
    lines.append(f"/// - `f`: Pure combining function mapping the {n} current input values to `{out}`.")
    if n == 2:
        lines.extend([
            "///",
            "/// Example:",
            "/// ```mbt nocheck",
            "/// let a = Val::constant(3)",
            "/// let b = Val::constant(4)",
            "/// let sum = a.map2(b, fn(x, y) { x + y })",
            "/// ignore(sum.evaluate()) // 7; calling evaluate() again does not re-run f",
            "/// ```",
        ])
    lines.append(f"pub fn[{cons}] Val::map{n}({joined}, f : {fn_t}) -> Val[{out}] {{")
    # argument names
    argn = [f"self{i}" for i in range(n)] if n > 2 else ["self", "other"]
    for i, t in enumerate(ins):
        lines.append(f"  let c{i} : Ref[{t}?] = Ref(None)")
    lines.append(f"  let co : Ref[{out}?] = Ref(None)")
    lines.append("  val_new(fn() {")
    for i in range(n):
        lines.append(f"    let v{i} = {argn[i]}.evaluate()")
    pat = "(" + ", ".join(f"Some(p{i})" for i in range(n)) + ", Some(po))"
    cond = " && ".join(f"p{i} == v{i}" for i in range(n))
    lets = " ".join(f"c{i}.val = Some(v{i});" for i in range(n))
    call = f"f({', '.join(names)})"
    lines.append(f"    match ({', '.join(f'c{i}.val' for i in range(n))}, co.val) {{")
    lines.append(f"      {pat} => if {cond} {{ po }} else {{ let r = {call}; {lets} co.val = Some(r); r }}")
    lines.append(f"      _ => {{ let r = {call}; {lets} co.val = Some(r); r }}")
    lines.append("    }")
    lines.append("  })")
    lines.append("}")
    lines.append("")
    return "\n".join(lines)


def gen_view(n: int) -> str:
    ins = list(NAMES[:n])
    cons = ", ".join(f"{t} : Eq" for t in ins)
    if n == 1:
        doc = (
            "/// Maps a reactive `Val[A]` into a view `Val[@html.Html]` using `f` (equivalent to `self.map(f)`).\n"
            "///\n"
            "/// Memoized and pull-based: `f` runs on `evaluate()` only when the input value changes (`Eq`).\n"
            "/// Keep `f` pure and deterministic so repeated or headless renders stay stable.\n"
            "///\n"
            "/// Example:\n"
            "/// ```mbt nocheck\n"
            "/// let count = Val::constant(2)\n"
            "/// let label = count.view(fn(n) { @html.span(n.to_string()) })\n"
            "/// ignore(label.evaluate())\n"
            "/// ```\n"
        )
        sig = f"{doc}pub fn[{cons}] Val::view(self : Val[{ins[0]}], f : ({ins[0]}) -> @html.Html) -> Val[@html.Html] {{"
        call = "self.map(f)"
        return sig + "\n  " + call + "\n}\n"
    if n == 2:
        args = f"self : Val[{ins[0]}], other : Val[{ins[1]}]"
        arg_names = ["self", "other"]
    else:
        args = ", ".join(f"self{i} : Val[{t}]" for i, t in enumerate(ins))
        arg_names = [f"self{i}" for i in range(n)]
    fn_t = "(" + ", ".join(ins) + ") -> @html.Html"
    if n == 2:
        call = "self.map2(other, f)"
    else:
        rest = ", ".join(f"self{i}" for i in range(1, n))
        call = f"self0.map{n}({rest}, f)"
    doc_lines = [
        f"/// Maps {n} reactive `Val` inputs through `f` into a memoized `Val[@html.Html]` view (`Val::map{n}`).",
        "///",
        "/// On `evaluate()`, `f` runs only when at least one evaluated input changed (`Eq` comparison);",
        "/// otherwise the cached `Html` tree is reused.",
        "///",
    ]
    for i, t in enumerate(ins):
        doc_lines.append(f"/// - `{arg_names[i]}`: Input `Val[{t}]` cell.")
    doc_lines.append(f"/// - `f`: Pure function building the `@html.Html` view from the {n} current values.")
    if n == 2:
        doc_lines.extend([
            "///",
            "/// Example:",
            "/// ```mbt nocheck",
            "/// let a = Val::constant(1)",
            "/// let b = Val::constant(2)",
            "/// let view = a.view2(b, fn(x, y) { @html.span((x + y).to_string()) })",
            "/// ignore(view.evaluate())",
            "/// ```",
        ])
    doc = "\n".join(doc_lines)
    return (
        f"{doc}\n"
        f"pub fn[{cons}] Val::view{n}({args}, f : {fn_t}) -> Val[@html.Html] {{\n"
        f"  {call}\n"
        "}\n"
    )


def generate() -> str:
    parts = [
        "// Generated by scripts/gen_val.py -- do not edit by hand.",
        "",
    ]
    parts.append(gen_view(1))
    for n in range(2, 10):
        parts.append(gen_map(n))
        parts.append(gen_view(n))
    return "\n".join(parts)


def main() -> int:
    import argparse

    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true", help="verify val_gen.mbt is up to date without writing")
    args = ap.parse_args()
    expected = generate()
    if args.check:
        cur = open(OUT, encoding="utf-8").read() if os.path.isfile(OUT) else ""
        if cur != expected:
            print("val_gen.mbt is out of date; run python -B scripts/gen_val.py")
            return 1
        print("gen_val: OK (val_gen.mbt in sync)")
        return 0
    open(OUT, "w", encoding="utf-8", newline="\n").write(expected)
    print(f"wrote {OUT}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
