#!/usr/bin/env python3
"""Extract doc comments and array declarators from upstream C headers.

Used by gen_bindings.py so generated docstrings carry upstream semantics rather
than bare C signatures. Pure stdlib; never modifies anything under third_party.
"""

from __future__ import annotations

import os
import re

BANNER_DASH = re.compile(r"^[-=*_\s]+$")


def mask_comments(raw: str) -> str:
    """Replace every comment character with a space (preserving newlines/indices)."""

    def repl(m: re.Match[str]) -> str:
        return re.sub(r"[^\n]", " ", m.group(0))

    return re.sub(r"/\*.*?\*/|//[^\n]*", repl, raw, flags=re.S)


def clean_comment(raw: str) -> list[str]:
    """Turn a C block/line comment into clean non-empty paragraphs."""
    text = raw.strip()
    if text.startswith("/*"):
        text = text[2:]
    if text.endswith("*/"):
        text = text[:-2]
    if text.startswith("//"):
        text = text[2:]
    lines: list[str] = []
    for ln in text.split("\n"):
        s = ln.strip()
        if s.startswith("*") and not s.startswith("*/"):
            s = s[1:].lstrip()
        s = s.rstrip()
        # Drop decorative banner rules and Doxygen group markers.
        if BANNER_DASH.match(s):
            continue
        if s in ("\\}", "\\{", "}", "{") or s.startswith("\\addtogroup") or s.startswith("\\defgroup") or s.startswith("\\ingroup"):
            continue
        if s.startswith("\\brief "):
            s = s[len("\\brief ") :]
        lines.append(s)

    paras: list[str] = []
    cur: list[str] = []
    for s in lines:
        # Remove trailing rule runs like `-- context ------------`
        cleaned = re.sub(r"\s*-{3,}\s*$", "", s)
        cleaned = re.sub(r"^-{3,}\s*", "", cleaned).strip()
        if not cleaned:
            if cur:
                paras.append(" ".join(cur))
                cur = []
            continue
        cur.append(cleaned)
    if cur:
        paras.append(" ".join(cur))
    return [p for p in paras if re.search(r"[A-Za-z0-9]", p)]


def strip_banner_text(paras: list[str]) -> list[str]:
    out = []
    for p in paras:
        t = p.strip()
        if re.fullmatch(r"[-\s]*[A-Za-z0-9 /&_]+?[-\s]*", t) and "---" in p:
            t = t.strip(" -").strip()
        if t:
            out.append(t)
    return out


def find_prev_comment(masked: str, raw: str, pos: int, max_gap: int = 200) -> list[str] | None:
    """Comment immediately preceding code at `pos` with only short type/keyword tokens between."""
    c_end = raw.rfind("*/", 0, pos)
    if c_end >= 0:
        c_open = raw.rfind("/*", 0, c_end)
        c_line_start = raw.rfind("\n", 0, c_open) + 1 if c_open >= 0 else 0
        on_own_line = c_open >= 0 and raw[c_line_start:c_open].strip() == ""
        gap = masked[c_end + 2 : pos]
        if (
            on_own_line
            and ";" not in gap
            and "{" not in gap
            and "}" not in gap
            and "#" not in gap
            and ")" not in gap
            and "=" not in gap
            and len(gap) <= max_gap
        ):
            paras = clean_comment(raw[c_open : c_end + 2])
            if paras:
                return paras
    # Line comments immediately above (e.g. `// doc\nint foo(...)`)
    line_start = masked.rfind("\n", 0, pos) + 1
    prefix = masked[line_start:pos]
    if ";" in prefix or "{" in prefix or "}" in prefix or "#" in prefix:
        return None
    probe = line_start - 1
    comment_lines: list[str] = []
    while probe > 0:
        prev_start = raw.rfind("\n", 0, probe) + 1
        line_raw = raw[prev_start:probe]
        ls = line_raw.strip()
        comment_col = raw.find("//", prev_start, probe)
        in_block = raw.rfind("/*", 0, prev_start) > raw.rfind("*/", 0, prev_start)
        if ls.startswith("//") and not in_block and comment_col >= prev_start:
            comment_lines.insert(0, ls)
            probe = prev_start - 1
            continue
        break
    if comment_lines:
        return clean_comment("\n".join(comment_lines))
    return None


def trailing_comment_on_line(raw: str, after_pos: int) -> list[str] | None:
    line_end = raw.find("\n", after_pos)
    if line_end < 0:
        line_end = len(raw)
    tail = raw[after_pos:line_end].strip()
    if tail.startswith("/*") or tail.startswith("//"):
        paras = clean_comment(tail)
        return paras or None
    return None


def match_bracket(s: str, open_idx: int, opener: str = "(", closer: str = ")") -> int:
    depth = 0
    i = open_idx
    while i < len(s):
        ch = s[i]
        if ch == opener:
            depth += 1
        elif ch == closer:
            depth -= 1
            if depth == 0:
                return i
        i += 1
    return -1


def split_top_level(s: str, sep: str = ",") -> list[str]:
    parts: list[str] = []
    depth_p = depth_b = 0
    start = 0
    for i, ch in enumerate(s):
        if ch == "(":
            depth_p += 1
        elif ch == ")":
            depth_p = max(0, depth_p - 1)
        elif ch == "[":
            depth_b += 1
        elif ch == "]":
            depth_b = max(0, depth_b - 1)
        elif ch == sep and depth_p == 0 and depth_b == 0:
            parts.append(s[start:i])
            start = i + 1
    parts.append(s[start:])
    return parts


class HeaderDocs:
    def __init__(self, root: str, headers: list[str]):
        self.root = root
        chunks_raw: list[str] = []
        chunks_masked: list[str] = []
        for rel in headers:
            raw = open(os.path.join(root, rel), encoding="utf-8").read()
            spliced = re.sub(r"\\\r?\n", " ", raw)
            chunks_raw.append("\n\n" + spliced)
            chunks_masked.append("\n\n" + mask_comments(spliced))
        self.raw = "".join(chunks_raw)
        self.masked = "".join(chunks_masked)
        self._func_cache: dict[str, dict] = {}
        self._struct_cache: dict[str, dict] = {}
        self._const_map: dict[str, dict] | None = None

    def function_info(self, name: str) -> dict:
        if name in self._func_cache:
            return self._func_cache[name]
        info: dict = {"paras": None, "inline": None, "array_shapes": {}, "raw_decl": ""}
        needle = re.compile(r"\b" + re.escape(name) + r"\s*\(")
        for m in needle.finditer(self.masked):
            paren_pos = m.end() - 1
            close_paren = match_bracket(self.masked, paren_pos)
            if close_paren < 0:
                continue
            semi = self.masked.find(";", close_paren)
            brace = self.masked.find("{", close_paren)
            if semi < 0 or (brace >= 0 and brace < semi):
                continue
            if semi - close_paren > 600:
                continue
            decl_start = m.start()
            # Include return type tokens between comment and function name
            paras = find_prev_comment(self.masked, self.raw, m.start(), max_gap=160)
            raw_decl = self.raw[m.start() : semi + 1]
            params_text = self.raw[paren_pos + 1 : close_paren]
            shapes: dict[str, dict[str, int]] = {}
            for part in split_top_level(params_text):
                part_s = " ".join(part.split())
                pm = re.search(r"\(\s*\*\s*([A-Za-z_]\w*)\s*\)\s*\[\s*(\d+)\s*\]", part_s)
                if pm:
                    shapes[pm.group(1)] = {"stride": int(pm.group(2))}
                    continue
                nm = re.search(r"([A-Za-z_]\w*)\s*\[\s*(\d+)\s*\]\s*$", part_s)
                if nm:
                    shapes[nm.group(1)] = {"len": int(nm.group(2))}
            inline = trailing_comment_on_line(self.raw, semi + 1)
            info = {
                "paras": paras,
                "inline": inline,
                "array_shapes": shapes,
                "raw_decl": raw_decl,
            }
            break
        self._func_cache[name] = info
        return info

    def struct_info(self, cname: str, field_names: list[str]) -> dict:
        if cname in self._struct_cache:
            return self._struct_cache[cname]
        pat = re.compile(r"\}\s*" + re.escape(cname) + r"\s*;")
        res: dict = {"paras": None, "fields": {}}
        for m in pat.finditer(self.masked):
            close_b = m.start()
            # walk backwards to matching `{`
            depth = 0
            open_b = -1
            i = close_b
            while i >= 0:
                if self.masked[i] == "}":
                    depth += 1
                elif self.masked[i] == "{":
                    depth -= 1
                    if depth == 0:
                        open_b = i
                        break
                i -= 1
            if open_b < 0:
                continue
            # Find start of `typedef struct ...` or `struct ...` before open_b
            prefix_region = self.masked[max(0, open_b - 300) : open_b]
            tds = list(re.finditer(r"\b(typedef\s+)?struct\b", prefix_region))
            if not tds:
                continue
            struct_kw_pos = max(0, open_b - 300) + tds[-1].start()
            paras = find_prev_comment(self.masked, self.raw, struct_kw_pos, max_gap=120)
            inline_after = trailing_comment_on_line(self.raw, m.end())
            if not paras:
                paras = inline_after
            fields: dict[str, list[str]] = {}
            body_masked = self.masked[open_b + 1 : close_b]
            body_raw = self.raw[open_b + 1 : close_b]
            # Split on top-level `;`
            start = 0
            depth_p = 0
            chunks = []
            for idx, ch in enumerate(body_masked):
                if ch == "(":
                    depth_p += 1
                elif ch == ")":
                    depth_p = max(0, depth_p - 1)
                elif ch == ";" and depth_p == 0:
                    chunks.append((start, idx))
                    start = idx + 1
            for s, e in chunks:
                chunk_masked = body_masked[s:e]
                chunk_raw = body_raw[s:e]
                if not chunk_masked.strip():
                    continue
                # Names declared in this chunk
                names: list[str] = []
                for ptr_m in re.finditer(r"\(\s*\*\s*([A-Za-z_]\w*)\s*\)", chunk_masked):
                    names.append(ptr_m.group(1))
                if not names:
                    for part in split_top_level(chunk_masked):
                        nm = re.search(r"([A-Za-z_]\w*)\s*(?:\[[^\]]*\])*\s*$", part.strip())
                        if nm and nm.group(1) not in (
                            "int", "float", "double", "char", "void", "unsigned", "const", "long", "short"
                        ):
                            names.append(nm.group(1))
                # Leading comment before first code char of this chunk
                lead = None
                first_code_rel = len(chunk_masked) - len(chunk_masked.lstrip())
                first_code = s + first_code_rel
                abs_first = open_b + 1 + first_code
                # Check raw text between chunk start (after last comment/;) and first code token
                raw_between_start = body_raw[s:first_code_rel]
                cm = re.search(r"/\*.*?\*/|//[^\n]*", raw_between_start, re.S)
                if cm and not chunk_masked[:first_code_rel].strip():
                    # Only attach leading comment if it is not separated from field by another comment/decl
                    # and there is no `*/` closing before `/*` mismatch — simple clean_comment on last block
                    last_open = raw_between_start.rfind("/*")
                    last_close = raw_between_start.rfind("*/")
                    if last_open >= 0 and last_open < last_close:
                        lead = clean_comment(raw_between_start[last_open : last_close + 2])
                    else:
                        last_line = raw_between_start[raw_between_start.rfind("\n") + 1 :].strip()
                        if last_line.startswith("//"):
                            lead = clean_comment(last_line)
                # Trailing comment right after `;`
                trail = trailing_comment_on_line(self.raw, open_b + 1 + e + 1)
                doc = lead or trail
                if not doc and cm and lead is None and first_code_rel > 0:
                    pass
                if doc:
                    for nm in names:
                        fields[nm] = doc
            # Merge field names filter (also keep extra found fields for skipped listing)
            res = {"paras": paras, "fields": fields}
            break
        self._struct_cache[cname] = res
        return res

    def _build_const_map(self) -> dict[str, dict]:
        cmap: dict[str, dict] = {}
        # Enums
        enum_re = re.compile(r"\benum\b")
        for m in enum_re.finditer(self.masked):
            pos = m.end()
            # Must reach `{` before `;`
            b_open = self.masked.find("{", pos, pos + 120)
            if b_open < 0:
                continue
            semi_between = self.masked.find(";", pos, b_open)
            if semi_between >= 0:
                continue
            b_close = match_bracket(self.masked, b_open, "{", "}")
            if b_close < 0:
                continue
            group_paras = find_prev_comment(self.masked, self.raw, m.start(), max_gap=120)
            group_text = " ".join(group_paras) if group_paras else None
            if group_text:
                gt = group_text.strip()
                gn = re.match(r"^\\name\s+(.+)$", gt)
                if gn:
                    group_text = gn.group(1).rstrip("\\{").strip()
                elif gt.startswith("\\"):
                    group_text = None
                else:
                    group_text = gt.lstrip("-").strip()
                    if len(group_text) < 8:
                        group_text = None
            body_raw = self.raw[b_open + 1 : b_close]
            body_masked = self.masked[b_open + 1 : b_close]
            # Split items on top-level commas, tracking absolute offsets
            parts: list[tuple[int, int]] = []
            start = 0
            depth = 0
            for i, ch in enumerate(body_masked):
                if ch == "(":
                    depth += 1
                elif ch == ")":
                    depth = max(0, depth - 1)
                elif ch == "," and depth == 0:
                    parts.append((start, i))
                    start = i + 1
            parts.append((start, len(body_masked)))
            for (s, e), next_idx in zip(parts, [p[0] for p in parts[1:]] + [len(body_masked)]):
                chunk_masked = body_masked[s:e]
                chunk_raw = body_raw[s:e]
                nm_m = re.search(r"([A-Za-z_]\w*)", chunk_masked)
                if not nm_m:
                    continue
                name = nm_m.group(1)
                # Leading comment in raw chunk before name
                abs_chunk_start = b_open + 1 + s
                abs_name_pos = abs_chunk_start + nm_m.start(1)
                # Inline comment between name/value and comma, or after comma on same line
                comments: list[str] = []
                # Find comments in chunk_raw that appear AFTER any '=' or after name
                for cm in re.finditer(r"/\*.*?\*/|//[^\n]*", chunk_raw, re.S):
                    comments.append(cm.group(0))
                # Also after comma on same line (only when this item really ends at a comma)
                comma_abs = b_open + 1 + e
                if e < len(body_masked) and body_masked[e] == ",":
                    trail = trailing_comment_on_line(self.raw, comma_abs + 1)
                else:
                    trail = None
                doc_paras: list[str] = []
                if comments:
                    # Prefer last comment if leading is general? Combine unique
                    seen: set[str] = set()
                    for c in comments:
                        for p in clean_comment(c):
                            if p not in seen:
                                seen.add(p)
                                doc_paras.append(p)
                if trail:
                    for p in trail:
                        if p not in doc_paras:
                            doc_paras.append(p)
                if name not in cmap:
                    cmap[name] = {"paras": doc_paras or None, "group": group_text}
        # #defines
        for m in re.finditer(r"^[ \t]*#[ \t]*define[ \t]+([A-Za-z_]\w*)[ \t]+([^\n]*)", self.raw, re.M):
            name = m.group(1)
            val_part = m.group(2)
            paras: list[str] = []
            cm = re.search(r"/\*.*?\*/|//.*$", val_part)
            if cm:
                paras = clean_comment(cm.group(0))
            if not paras:
                prev_end = m.start()
                prev_start = self.raw.rfind("\n", 0, max(0, prev_end - 1)) + 1
                prev_line = self.raw[prev_start:prev_end].strip()
                if prev_line.startswith("/*") and prev_line.endswith("*/"):
                    paras = clean_comment(prev_line)
            if name not in cmap or not cmap[name].get("paras"):
                cmap[name] = {
                    "paras": paras or (cmap.get(name, {}).get("paras")),
                    "group": cmap.get(name, {}).get("group"),
                }
        return cmap

    def constant_info(self, name: str) -> dict:
        if self._const_map is None:
            self._const_map = self._build_const_map()
        return self._const_map.get(name, {"paras": None, "group": None})
