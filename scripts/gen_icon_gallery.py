#!/usr/bin/env python3
"""Generate docs/icons-gallery.html from the pinned Blender SVG icon table.

The table has a numeric `kind` (tint / color class), not semantic categories,
so the gallery groups icons by that `kind` and sorts alphabetically within each
group. Each preview is an isolated data: URI image, avoiding duplicate SVG ids
when hundreds of SVGs are inlined in one page.
"""

from __future__ import annotations

import ast
import base64
import html
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "third_party", "bui", "kit", "intern", "kit_icons_svg.c")
OUT = os.path.join(ROOT, "docs", "icons-gallery.html")

_STR = r'"(?:[^"\\]|\\.)*"'
_ENTRY = re.compile(
    r"\{\s*(" + _STR + r")\s*,\s*(-?\d+)\s*,\s*((?:" + _STR + r"\s*)+)\s*\}",
    re.DOTALL,
)
_STR_TOKEN = re.compile(_STR, re.DOTALL)

# Labels mirror the kind comment in kit_icons_svg.h.
KINDS = [
    (-1, "Colored", "Own SVG colors (DEF_ICON_COLOR)"),
    (0, "Mono", "Text color"),
    (1, "Scene", "Theme scene color"),
    (2, "Collection", "Theme collection color"),
    (3, "Object", "Theme object color"),
    (4, "Object Data", "Theme object-data color"),
    (5, "Modifier", "Theme modifier color"),
    (6, "Shading", "Theme shading color"),
    (7, "Folder", "Theme folder color"),
    (8, "Fund", "Theme fund color"),
]


def decode_c_string(literal: str) -> str:
    try:
        value = ast.literal_eval(literal)
    except SyntaxError as exc:
        raise SystemExit(f"cannot decode C string {literal[:60]!r}: {exc}")
    if not isinstance(value, str):
        raise SystemExit("decoded C string is not text")
    return value


def parse_icons() -> list[tuple[str, int, str]]:
    src = open(SRC, encoding="utf-8").read()
    body = src[src.index("bk_svg_icons[]") :] if "bk_svg_icons[]" in src else src
    icons: list[tuple[str, int, str]] = []
    for m in _ENTRY.finditer(body):
        name = decode_c_string(m.group(1))
        kind = int(m.group(2))
        svg = "".join(decode_c_string(tok) for tok in _STR_TOKEN.findall(m.group(3)))
        if "<svg" not in svg[:300]:
            raise SystemExit(f"{name}: SVG payload does not contain an <svg> root")
        icons.append((name, kind, svg))
    if len(icons) != 781:
        raise SystemExit(f"expected 781 icons, parsed {len(icons)} from {SRC}")
    return icons


def build_html(icons: list[tuple[str, int, str]]) -> str:
    kind_labels = {k: label for k, label, _ in KINDS}
    by_kind: dict[int, list[tuple[str, int, str]]] = {k: [] for k, _, _ in KINDS}
    for name, kind, svg in icons:
        by_kind.setdefault(kind, []).append((name, kind, svg))
    for items in by_kind.values():
        items.sort(key=lambda item: item[0])

    kind_counts = {k: len(by_kind[k]) for k in by_kind}
    total = sum(kind_counts.values())

    filter_buttons = [
        f'<button class="filter active" type="button" data-kind="all" '
        f'aria-pressed="true">All <span>{total}</span></button>'
    ]
    for kind, label, _ in KINDS:
        count = kind_counts.get(kind, 0)
        if count == 0:
            continue
        filter_buttons.append(
            f'<button class="filter" type="button" data-kind="{kind}" '
            f'aria-pressed="false">{html.escape(label)} <span>{count}</span></button>'
        )

    sections: list[str] = []
    cards: list[str] = []
    for kind, label, description in KINDS:
        items = by_kind.get(kind, [])
        if not items:
            continue
        cards_html: list[str] = []
        for name, _, svg in items:
            b64 = base64.b64encode(svg.encode("utf-8")).decode("ascii")
            safe_name = html.escape(name, quote=True)
            cards_html.append(
                f'<button class="card" type="button" data-name="{safe_name}" '
                f'data-kind="{kind}" title="Click to copy {safe_name}">'
                f'<span class="preview"><img loading="lazy" width="40" height="40" '
                f'src="data:image/svg+xml;base64,{b64}" alt="{safe_name}"></span>'
                f'<span class="name">{safe_name}</span></button>'
            )
        cards.extend(cards_html)
        sections.append(
            f'<section class="group" data-kind="{kind}" '
            f'data-label="{html.escape(label, quote=True)}">'
            f'<div class="group-head"><h2>{html.escape(label)}</h2>'
            f'<span class="group-count">{len(items)} icons</span>'
            f'<span class="group-desc">{html.escape(description)}</span></div>'
            f'<div class="grid">{"".join(cards_html)}</div></section>'
        )

    return f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>BUI Blender SVG icons — {total} built-in icons</title>
<style>
:root {{ color-scheme: dark; --bg: #171717; --panel: #202020; --card: #242424; --line: #343434; --text: #f0f0f0; --muted: #a0a0a0; --accent: #6ea8fe; }}
* {{ box-sizing: border-box; }}
body {{ margin: 0; background: var(--bg); color: var(--text); font: 14px/1.45 ui-sans-serif, system-ui, -apple-system, "Segoe UI", sans-serif; }}
a {{ color: var(--accent); }}
.hero {{ max-width: 1400px; margin: 0 auto; padding: 34px 24px 20px; display: flex; gap: 24px; align-items: flex-end; justify-content: space-between; flex-wrap: wrap; }}
.eyebrow {{ margin: 0 0 8px; color: var(--accent); font: 600 11px/1.2 ui-monospace, SFMono-Regular, Consolas, monospace; letter-spacing: .12em; text-transform: uppercase; }}
h1 {{ margin: 0 0 10px; font-size: clamp(26px, 4vw, 42px); letter-spacing: -.02em; }}
.lede {{ margin: 0; max-width: 760px; color: var(--muted); }}
.stats {{ display: flex; gap: 12px; flex-wrap: wrap; }}
.stat {{ background: var(--panel); border: 1px solid var(--line); border-radius: 10px; padding: 10px 14px; min-width: 92px; }}
.stat b {{ display: block; font-size: 20px; }} .stat span {{ color: var(--muted); font-size: 12px; }}
.toolbar {{ position: sticky; top: 0; z-index: 5; background: rgba(23,23,23,.94); backdrop-filter: blur(8px); border-top: 1px solid var(--line); border-bottom: 1px solid var(--line); }}
.toolbar-inner {{ max-width: 1400px; margin: 0 auto; padding: 12px 24px; display: flex; gap: 12px; align-items: center; flex-wrap: wrap; }}
#search {{ flex: 1 1 240px; max-width: 420px; background: var(--panel); color: var(--text); border: 1px solid var(--line); border-radius: 8px; padding: 9px 12px; font: inherit; outline: none; }}
#search:focus {{ border-color: var(--accent); box-shadow: 0 0 0 2px rgba(110,168,254,.22); }}
.filters {{ display: flex; gap: 6px; flex-wrap: wrap; }}
.filter {{ background: transparent; color: var(--muted); border: 1px solid var(--line); border-radius: 999px; padding: 6px 10px; font: inherit; font-size: 12px; cursor: pointer; }}
.filter span {{ opacity: .65; font-variant-numeric: tabular-nums; }}
.filter:hover {{ color: var(--text); border-color: #555; }}
.filter.active {{ background: #2b3a55; border-color: var(--accent); color: #fff; }}
#visible-count {{ margin-left: auto; color: var(--muted); font-size: 12px; white-space: nowrap; }}
main {{ max-width: 1400px; margin: 0 auto; padding: 20px 24px 60px; }}
.group {{ margin: 0 0 30px; }}
.group[hidden] {{ display: none; }}
.group-head {{ display: flex; align-items: baseline; gap: 10px; flex-wrap: wrap; margin: 0 0 12px; }}
.group-head h2 {{ margin: 0; font-size: 18px; }}
.group-count {{ color: var(--muted); font-size: 12px; }}
.group-desc {{ color: #777; font-size: 12px; }}
.grid {{ display: grid; grid-template-columns: repeat(auto-fill, minmax(116px, 1fr)); gap: 8px; }}
.card {{ display: flex; flex-direction: column; align-items: center; gap: 8px; width: 100%; min-width: 0; padding: 14px 8px 10px; background: var(--card); border: 1px solid transparent; border-radius: 10px; color: var(--text); font: inherit; cursor: pointer; }}
.card:hover, .card:focus-visible {{ background: #2b2b2b; border-color: #555; outline: none; }}
.card[hidden] {{ display: none; }}
.preview {{ display: grid; place-items: center; width: 44px; height: 44px; }}
.preview img {{ display: block; width: 40px; height: 40px; object-fit: contain; }}
.name {{ width: 100%; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; text-align: center; font: 11px/1.2 ui-monospace, SFMono-Regular, Consolas, monospace; color: #d8d8d8; }}
#toast {{ position: fixed; left: 50%; bottom: 24px; transform: translate(-50%, 16px); background: #2f3b4d; border: 1px solid #536b8f; color: #fff; padding: 8px 14px; border-radius: 8px; opacity: 0; pointer-events: none; transition: .15s ease; font-size: 13px; box-shadow: 0 8px 24px rgba(0,0,0,.35); }}
#toast.show {{ opacity: 1; transform: translate(-50%, 0); }}
.empty {{ color: var(--muted); padding: 40px 0; text-align: center; display: none; }}
footer {{ max-width: 1400px; margin: 0 auto; padding: 0 24px 40px; color: #777; font-size: 12px; }}
@media (max-width: 640px) {{ .hero {{ padding: 24px 16px 16px; }} .toolbar-inner, main, footer {{ padding-left: 16px; padding-right: 16px; }} #visible-count {{ margin-left: 0; width: 100%; }} }}
</style>
</head>
<body>
<header class="hero">
  <div>
    <p class="eyebrow">justjavac/bui · icons_blender</p>
    <h1>Blender SVG icons</h1>
    <p class="lede">All {total} built-in SVG icons from BUI's pinned Blender icon table
    (<code>third_party/bui/kit/intern/kit_icons_svg.c</code>). The source has no semantic
    category field, so icons are grouped by their tint <code>kind</code> and sorted
    alphabetically. Click an icon to copy its name.</p>
  </div>
  <div class="stats">
    <div class="stat"><b>{total}</b><span>icons</span></div>
    <div class="stat"><b>{len([k for k in kind_counts if kind_counts[k]])}</b><span>tint kinds</span></div>
    <div class="stat"><b>{sum(len(svg) for _, _, svg in icons):,}</b><span>SVG chars</span></div>
  </div>
</header>
<div class="toolbar">
  <div class="toolbar-inner">
    <input id="search" type="search" placeholder="Search {total} icons by name…" autocomplete="off" aria-label="Search icons by name">
    <div class="filters" id="filters" role="group" aria-label="Filter by tint kind">
      {"".join(filter_buttons)}
    </div>
    <span id="visible-count" aria-live="polite"></span>
  </div>
</div>
<main id="main">
  {"".join(sections)}
  <p class="empty" id="empty">No icons match this filter.</p>
</main>
<footer>
  Source: Blender's <code>icons_svg</code> via upstream BUI (GPL-2.0-or-later).
  Available in MoonBit through <code>justjavac/bui/icons_blender</code>
  (<code>count()</code>, <code>name(i)</code>, <code>svg(i)</code>, <code>find(name)</code>,
  <code>install()</code>).
</footer>
<div id="toast" role="status"></div>
<script>
(() => {{
  const cards = [...document.querySelectorAll('.card')];
  const sections = [...document.querySelectorAll('.group')];
  const search = document.getElementById('search');
  const filters = [...document.querySelectorAll('.filter')];
  const visibleCount = document.getElementById('visible-count');
  const empty = document.getElementById('empty');
  const toast = document.getElementById('toast');
  let activeKind = 'all';
  let toastTimer = 0;

  function apply() {{
    const q = search.value.trim().toLowerCase();
    const visibleByGroup = new Map();
    let totalVisible = 0;
    for (const card of cards) {{
      const kind = card.dataset.kind;
      const kindOk = activeKind === 'all' || kind === activeKind;
      const nameOk = !q || card.dataset.name.toLowerCase().includes(q);
      const show = kindOk && nameOk;
      card.hidden = !show;
      if (show) {{
        totalVisible++;
        visibleByGroup.set(kind, (visibleByGroup.get(kind) || 0) + 1);
      }}
    }}
    for (const section of sections) {{
      const shown = visibleByGroup.get(section.dataset.kind) || 0;
      section.hidden = shown === 0;
      const count = section.querySelector('.group-count');
      const base = section.querySelector('.grid').children.length;
      count.textContent = shown === base ? `${{base}} icons` : `${{shown}} / ${{base}} icons`;
    }}
    visibleCount.textContent = totalVisible === cards.length
      ? `Showing all ${{cards.length}} icons`
      : `Showing ${{totalVisible}} of ${{cards.length}} icons`;
    empty.style.display = totalVisible === 0 ? 'block' : 'none';
  }}

  function showToast(text) {{
    toast.textContent = text;
    toast.classList.add('show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => toast.classList.remove('show'), 1400);
  }}

  async function copyText(text) {{
    try {{
      if (navigator.clipboard && window.isSecureContext) {{
        await navigator.clipboard.writeText(text);
        return true;
      }}
    }} catch (_) {{}}
    const ta = document.createElement('textarea');
    ta.value = text;
    ta.style.position = 'fixed';
    ta.style.opacity = '0';
    document.body.appendChild(ta);
    ta.select();
    let ok = false;
    try {{ ok = document.execCommand('copy'); }} catch (_) {{}}
    ta.remove();
    return ok;
  }}

  search.addEventListener('input', apply);
  for (const btn of filters) {{
    btn.addEventListener('click', () => {{
      activeKind = btn.dataset.kind;
      for (const b of filters) {{
        const on = b === btn;
        b.classList.toggle('active', on);
        b.setAttribute('aria-pressed', String(on));
      }}
      apply();
    }});
  }}
  for (const card of cards) {{
    card.addEventListener('click', async () => {{
      const name = card.dataset.name;
      const ok = await copyText(name);
      showToast(ok ? `Copied ${{name}}` : `${{name}} (copy unavailable)`);
    }});
  }}
  apply();
}})();
</script>
</body>
</html>
"""


def main() -> int:
    icons = parse_icons()
    page = build_html(icons)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(page)
    print(f"wrote {OUT}: {len(icons)} icons, {len(page):,} bytes")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())