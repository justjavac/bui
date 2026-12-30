#!/usr/bin/env python3
"""Verify public API doc comments across library packages in src/.

Checks AGENTS.md §3 rules:
  * library packages (moon.pkg without pkgtype(kind: "executable")) only
  * every top-level pub fn/struct/enum/trait/type/const/let/suberror/using/extern has
    an attached English `///` doc block directly above (attributes in between allowed,
    no blank line), with non-empty prose (not only a `C: ...` signature line)
  * non-`priv` fields of public structs, enum variants and public trait methods have docs
  * doc blocks have balanced code fences and no Chinese characters

Usage: python -B scripts/check_pub_docs.py [--json]
"""

from __future__ import annotations

import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC_DIRS = [
    os.path.join(ROOT, "src"),
    os.path.join(ROOT, "rabbita", "src"),
    os.path.join(ROOT, "dev", "src"),
]

PUB_RE = re.compile(
    r"^pub(?:\((?:all|open)\))?\s+(?:async\s+)?(?:fn|struct|enum|trait|type|const|let|suberror|using|extern)\b"
)
FIELD_RE = re.compile(r"^(?:(?:priv|mut)\s+)*[A-Za-z_][A-Za-z0-9_]*\s*:")
TRAIT_FN_RE = re.compile(r"^(?:fn\s+)?[a-z_][A-Za-z0-9_]*\s*\(")
CJK_RE = re.compile(r"[\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff]")


def mask_code(src: str) -> str:
    """Blank out comments and string/char literal contents, keeping indices and newlines."""
    out: list[str] = []
    i = 0
    n = len(src)
    mode = "code"
    while i < n:
        ch = src[i]
        nxt = src[i + 1] if i + 1 < n else ""
        if mode == "code":
            if ch == "/" and nxt == "/":
                out.append("  ")
                i += 2
                mode = "line_comment"
                continue
            if ch == "/" and nxt == "*":
                out.append("  ")
                i += 2
                mode = "block_comment"
                continue
            if ch == '"':
                # Detect triple-quoted string
                if src[i : i + 3] == '"""':
                    out.append("   ")
                    i += 3
                    mode = "triple_string"
                    continue
                out.append(" ")
                i += 1
                mode = "string"
                continue
            if ch == "'" and nxt and (nxt != "\\" or i + 2 < n):
                # Char literal `'x'` or `'\n'`
                if nxt == "\\" and i + 2 < n and src[i + 2 : i + 3] != "x":
                    end = src.find("'", i + 3, min(n, i + 6))
                else:
                    end = i + 2 if src[i + 2 : i + 3] == "'" else -1
                if end > i and src[end] == "'":
                    for _ in range(end - i + 1):
                        out.append(" ")
                    i = end + 1
                    continue
            out.append(ch)
            i += 1
        elif mode == "line_comment":
            if ch == "\n":
                out.append("\n")
                mode = "code"
            else:
                out.append(" ")
            i += 1
        elif mode == "block_comment":
            if ch == "*" and nxt == "/":
                out.append("  ")
                i += 2
                mode = "code"
            else:
                out.append("\n" if ch == "\n" else " ")
                i += 1
        elif mode == "string":
            if ch == "\\" and i + 1 < n:
                out.append(" ")
                out.append("\n" if src[i + 1] == "\n" else " ")
                i += 2
            elif ch == '"':
                out.append(" ")
                i += 1
                mode = "code"
            else:
                out.append("\n" if ch == "\n" else " ")
                i += 1
        elif mode == "triple_string":
            if src[i : i + 3] == '"""':
                out.append("   ")
                i += 3
                mode = "code"
            else:
                out.append("\n" if ch == "\n" else " ")
                i += 1
    return "".join(out)


def line_depths(code_lines: list[str]) -> tuple[list[int], list[int]]:
    """Brace and paren depth at the START of each line (outside comments/strings)."""
    brace: list[int] = []
    paren: list[int] = []
    b = 0
    p = 0
    for ln in code_lines:
        brace.append(b)
        paren.append(p)
        for ch in ln:
            if ch == "{":
                b += 1
            elif ch == "}":
                b = max(0, b - 1)
            elif ch == "(":
                p += 1
            elif ch == ")":
                p = max(0, p - 1)
    return brace, paren


def doc_above(raw_lines: list[str], idx: int) -> list[str] | None:
    """Attached `///` lines directly above `idx` (allowing `#` attributes in between, no blanks)."""
    j = idx - 1
    while j >= 0:
        s = raw_lines[j].strip()
        if s.startswith("#") and not s.startswith("///"):
            j -= 1
            continue
        break
    if j < 0:
        return None
    t = raw_lines[j].strip()
    if not (t.startswith("///") and t != "///|"):
        return None
    docs: list[str] = []
    while j >= 0:
        t = raw_lines[j].strip()
        if t.startswith("///") and t != "///|":
            docs.append(t[3:].strip())
            j -= 1
        else:
            break
    docs.reverse()
    return docs


def prose_text(doc: list[str]) -> str:
    parts: list[str] = []
    in_code = False
    for ln in doc:
        t = ln.strip()
        if t.startswith("```"):
            in_code = not in_code
            continue
        if in_code:
            continue
        if t.startswith("C: `") or t.startswith("C macro "):
            continue
        if t in ("Example:", "# Example", "## Example", "Examples:"):
            continue
        parts.append(t)
    return " ".join(parts).strip()


def doc_quality_issues(doc: list[str]) -> list[str]:
    probs: list[str] = []
    text = "\n".join(doc)
    if CJK_RE.search(text):
        probs.append("Chinese characters in English doc comment")
    fences = sum(1 for ln in doc if ln.strip().startswith("```"))
    if fences % 2 != 0:
        probs.append("unbalanced code fences in doc comment")
    return probs


def find_library_packages() -> list[str]:
    pkgs: list[str] = []
    for src_dir in SRC_DIRS:
        for dp, _dn, files in os.walk(src_dir):
            if "moon.pkg" not in files:
                continue
            with open(os.path.join(dp, "moon.pkg"), encoding="utf-8") as f:
                mbt_pkg = f.read()
            if re.search(r'pkgtype\(\s*kind\s*:\s*"executable"\s*\)', mbt_pkg):
                continue
            rel = os.path.relpath(dp, ROOT).replace("\\", "/")
            pkgs.append(rel)
    return sorted(pkgs)


def check_file(pkg: str, path: str, stats: dict) -> list[str]:
    issues: list[str] = []
    with open(path, encoding="utf-8") as f:
        raw = f.read()
    masked = mask_code(raw)
    raw_lines = raw.split("\n")
    code_lines = masked.split("\n")
    brace, paren = line_depths(code_lines)
    n = len(raw_lines)
    rel = os.path.relpath(path, ROOT).replace("\\", "/")

    # Scan all doc blocks for format quality (also inside fields/variants)
    i = 0
    while i < n:
        s = raw_lines[i].strip()
        if s.startswith("///") and s != "///|":
            start = i + 1
            docs: list[str] = []
            while i < n:
                t = raw_lines[i].strip()
                if t.startswith("///") and t != "///|":
                    docs.append(t[3:].strip())
                    i += 1
                else:
                    break
            for q in doc_quality_issues(docs):
                issues.append(f"{rel}:{start}: {q}")
            stats["examples_nocheck"] += sum(1 for d in docs if d.strip().startswith("```mbt nocheck"))
            stats["examples_check"] += sum(1 for d in docs if d.strip().startswith("```mbt check"))
        else:
            i += 1

    for i in range(n):
        cl = code_lines[i]
        if PUB_RE.match(cl):
            stats["pub_decls"] += 1
            doc = doc_above(raw_lines, i)
            line1 = i + 1
            if doc is None:
                issues.append(f"{rel}:{line1}: public declaration missing attached `///` doc: {raw_lines[i].strip()[:100]}")
                continue
            for q in doc_quality_issues(doc):
                issues.append(f"{rel}:{line1}: {q}")
            pt = prose_text(doc)
            if not pt:
                issues.append(f"{rel}:{line1}: public doc has no descriptive prose (only C reference or example)")

            is_struct = bool(re.match(r"^pub(?:\((?:all|open)\))?\s+struct\b", cl))
            is_enum = bool(re.match(r"^pub(?:\((?:all|open)\))?\s+enum\b", cl))
            is_trait = bool(re.match(r"^pub(?:\((?:all|open)\))?\s+trait\b", cl))
            if not (is_struct or is_enum or is_trait):
                continue
            b = i
            while b < n and "{" not in code_lines[b] and b - i < 40:
                b += 1
            if b >= n or "{" not in code_lines[b]:
                continue
            base_b = brace[b]
            if "}" in code_lines[b][code_lines[b].find("{") :]:
                # Single-line body: fine when empty (e.g. `pub struct Fx {}`), otherwise fields cannot carry docs
                ob_pos = code_lines[b].find("{")
                cb_pos = code_lines[b].find("}", ob_pos)
                inner_code = code_lines[b][ob_pos + 1 : cb_pos].strip()
                if inner_code:
                    issues.append(f"{rel}:{b + 1}: single-line public struct/enum/trait body with members prevents per-item `///` docs — format multi-line")
                continue
            m = b + 1
            while m < n:
                if brace[m] <= base_b:
                    break
                if brace[m] == base_b + 1 and paren[m] == 0:
                    cmt = code_lines[m].strip()
                    if not cmt:
                        m += 1
                        continue
                    if is_struct:
                        if FIELD_RE.match(cmt) and not cmt.startswith("priv "):
                            stats["fields"] += 1
                            fdoc = doc_above(raw_lines, m)
                            if fdoc is None:
                                issues.append(f"{rel}:{m + 1}: public field missing `///` doc: {cmt[:90]}")
                            elif not prose_text(fdoc):
                                issues.append(f"{rel}:{m + 1}: public field doc has no prose")
                    elif is_enum:
                        if cmt[0].isupper() and cmt[0].isalpha():
                            stats["variants"] += 1
                            vdoc = doc_above(raw_lines, m)
                            if vdoc is None:
                                issues.append(f"{rel}:{m + 1}: enum variant missing `///` doc: {cmt[:90]}")
                    elif is_trait:
                        if TRAIT_FN_RE.match(cmt) and not cmt.startswith("where "):
                            stats["trait_methods"] += 1
                            tdoc = doc_above(raw_lines, m)
                            if tdoc is None:
                                issues.append(f"{rel}:{m + 1}: trait method missing `///` doc: {cmt[:90]}")
                m += 1
    stats["files"] += 1
    return issues


def main() -> int:
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    sys.stderr.reconfigure(encoding="utf-8", errors="replace")
    pkgs = find_library_packages()
    stats = {
        "files": 0,
        "pub_decls": 0,
        "fields": 0,
        "variants": 0,
        "trait_methods": 0,
        "examples_nocheck": 0,
        "examples_check": 0,
    }
    all_issues: list[str] = []
    per_pkg: dict[str, dict[str, int]] = {}
    for pkg in pkgs:
        before = {k: v for k, v in stats.items()}
        d = os.path.join(ROOT, pkg)
        for fn in sorted(os.listdir(d)):
            if not fn.endswith(".mbt") or fn.endswith("_test.mbt") or fn.endswith("_wbtest.mbt"):
                continue
            all_issues.extend(check_file(pkg, os.path.join(d, fn), stats))
        per_pkg[pkg] = {k: stats[k] - before[k] for k in ("files", "pub_decls", "examples_nocheck")}

    if "--json" in sys.argv:
        print(json.dumps({"ok": not all_issues, "stats": stats, "per_pkg": per_pkg, "issues": all_issues}, indent=2, ensure_ascii=True))
    else:
        for iss in all_issues:
            print(iss)
        print(
            f"check_pub_docs: {len(pkgs)} library packages, {stats['files']} files, "
            f"{stats['pub_decls']} top-level pub decls, {stats['fields']} public fields, "
            f"{stats['variants']} enum variants, {stats['trait_methods']} trait methods; "
            f"mbt nocheck blocks in docs: {stats['examples_nocheck']} (mbt check: {stats['examples_check']})"
        )
        print(f"check_pub_docs: {'OK' if not all_issues else f'FAILED ({len(all_issues)} issues)'}")
    return 1 if all_issues else 0


if __name__ == "__main__":
    sys.exit(main())
