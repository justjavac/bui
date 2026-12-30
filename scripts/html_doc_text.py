#!/usr/bin/env python3
"""Curated English doc text and doc-block builders for scripts/gen_html.py.

Only docstrings are affected; element/Attrs code emission lives in gen_html.py.
"""

from __future__ import annotations

import textwrap

WIDTH = 94

# Descriptions keyed by tag name (`fn_name.rstrip("_")`).
TAG_DESCRIPTIONS: dict[str, str] = {
    "a": "Anchor / hyperlink element (`<a>`) with a required `href` URL.",
    "abbr": "Abbreviation or acronym element (`<abbr>`), typically paired with a `title` expansion.",
    "address": "Contact or address information block (`<address>`).",
    "area": "Image-map hotspot area element (`<area>`), void (takes no children).",
    "article": "Self-contained article or composition section (`<article>`).",
    "aside": "Tangential sidebar or complementary content (`<aside>`).",
    "audio": "Sound/media playback container (`<audio>`).",
    "b": "Bold or keyword-styled text span (`<b>`) without implying extra importance.",
    "base": "Base URL document metadata element (`<base>`), void.",
    "bdi": "Bidirectional isolation inline text (`<bdi>`).",
    "bdo": "Bidirectional text direction override (`<bdo>`).",
    "blockquote": "Extended quotation block (`<blockquote>`).",
    "body": "Document body container (`<body>`); in `@ui` typically used as the root container node.",
    "br": "Line break element (`<br>`), void (takes no children).",
    "button": "Push button element (`<button>`), activated with `on_click`.",
    "canvas": "Canvas element (`<canvas>`) for custom drawing and pointer callbacks.",
    "caption": "Table caption (`<caption>`).",
    "cite": "Title of a cited creative work (`<cite>`).",
    "code": "Inline computer code fragment (`<code>`).",
    "col": "Table column descriptor (`<col>`), void.",
    "colgroup": "Table column group container (`<colgroup>`).",
    "data": "Machine-readable value association (`<data>` with `value`).",
    "datalist": "Predefined option suggestions container (`<datalist>`).",
    "dd": "Description details term value in a description list (`<dd>`).",
    "del": "Deleted/rendered-as-removed text (`<del>`).",
    "details": "Disclosure widget with expandable details (`<details>`), paired with `<summary>`.",
    "dfn": "Defining instance of a term (`<dfn>`).",
    "dialog": "Dialog box element (`<dialog>`).",
    "div": "Generic block/flow container (`<div>`), the standard layout wrapper in `@ui`.",
    "dl": "Description list container (`<dl>`) of `<dt>`/`<dd>` children.",
    "dt": "Description term name (`<dt>`).",
    "em": "Stressed emphasis inline text (`<em>`).",
    "embed": "External embedded content element (`<embed>`), void.",
    "fencedframe": "Fenced frame isolation element (`<fencedframe>`).",
    "fieldset": "Form control group container (`<fieldset>`).",
    "figcaption": "Caption or legend for a `<figure>` (`<figcaption>`).",
    "figure": "Self-contained figure with optional caption (`<figure>`).",
    "footer": "Section or page footer container (`<footer>`).",
    "form": "Interactive form container (`<form>`).",
    "geolocation": "Geolocation permission/data element (`<geolocation>`).",
    "h1": "Level-1 heading (`<h1>`).",
    "h2": "Level-2 heading (`<h2>`).",
    "h3": "Level-3 heading (`<h3>`).",
    "h4": "Level-4 heading (`<h4>`).",
    "h5": "Level-5 heading (`<h5>`).",
    "h6": "Level-6 heading (`<h6>`).",
    "head": "Document head metadata container (`<head>`).",
    "header": "Introductory content or heading group container (`<header>`).",
    "hgroup": "Heading and subheading group (`<hgroup>`).",
    "hr": "Thematic horizontal break / separator (`<hr>`), void.",
    "html": "Root document element (`<html>`) accepting an `Array[Html]` of children.",
    "i": "Idiomatic or alternate-voice text (`<i>`).",
    "iframe": "Inline nested browsing frame element (`<iframe>`).",
    "img": "Image element (`<img>`), void (takes no children).",
    "input": "Form input control (`<input>`), void; behavior depends on `input_type` / `type`.",
    "ins": "Inserted/added text (`<ins>`).",
    "kbd": "User keyboard/input key text (`<kbd>`).",
    "label": "Caption/label for a form control (`<label>`), linked by `for_` (rendered as `for`).",
    "legend": "Caption for a `<fieldset>` (`<legend>`).",
    "li": "List item (`<li>`) inside `<ul>`, `<ol>` or `<menu>`.",
    "link": "External resource link metadata (`<link>`), void.",
    "main": "Main unique content container (`<main>`).",
    "map": "Image map container (`<map>`) holding `<area>` elements.",
    "mark": "Highlighted/relevance-marked text (`<mark>`).",
    "math": "MathML math expression container (`<math>`).",
    "menu": "Menu/list of commands or items (`<menu>`).",
    "meta": "Document metadata (`<meta>`), void.",
    "meter": "Scalar measurement gauge within a known range (`<meter>`).",
    "nav": "Navigation links section (`<nav>`).",
    "noscript": "Fallback content container (`<noscript>`).",
    "object": "External object/resource container (`<object>`).",
    "ol": "Ordered list container (`<ol>`).",
    "optgroup": "Group label container for `<option>` items (`<optgroup>`).",
    "option": "Selectable choice item (`<option>`) inside `<select>`/`<datalist>`/`<optgroup>`.",
    "output": "Calculation or action result container (`<output>`).",
    "p": "Paragraph block (`<p>`).",
    "picture": "Responsive image container (`<picture>`) wrapping `<source>` and `<img>`.",
    "pre": "Preformatted text block (`<pre>`).",
    "progress": "Task progress indicator (`<progress>`).",
    "q": "Inline short quotation (`<q>`).",
    "rp": "Parenthesis fallback for ruby annotations (`<rp>`).",
    "rt": "Ruby annotation text (`<rt>`).",
    "ruby": "Ruby annotation container (`<ruby>`).",
    "s": "No-longer-accurate/struck-through text (`<s>`).",
    "samp": "Sample computer program output text (`<samp>`).",
    "script": "Script resource container (`<script>`).",
    "search": "Search or filtering controls container (`<search>`).",
    "section": "Generic thematic section (`<section>`).",
    "select": "Dropdown option selector (`<select>`), backed by a native select island in `@ui`.",
    "selectedcontent": "Selected option content mirror (`<selectedcontent>`).",
    "slot": "Web component slot placeholder (`<slot>`).",
    "small": "Side-comment/small print text (`<small>`).",
    "source": "Media or picture source descriptor (`<source>`), void.",
    "span": "Generic inline container (`<span>`).",
    "strong": "Strong importance inline text (`<strong>`).",
    "sub": "Subscript text (`<sub>`).",
    "summary": "Summary/disclosure toggle label for a `<details>` (`<summary>`).",
    "sup": "Superscript text (`<sup>`).",
    "svg": "Scalable Vector Graphics container (`<svg>`).",
    "table": "Tabular data container (`<table>`).",
    "tbody": "Table body row group (`<tbody>`).",
    "td": "Table data cell (`<td>`).",
    "template": "Inert template content container (`<template>`).",
    "textarea": "Multi-line plain-text input (`<textarea>`), backed by a native textarea island in `@ui`.",
    "tfoot": "Table footer row group (`<tfoot>`).",
    "th": "Table header cell (`<th>`).",
    "thead": "Table header row group (`<thead>`).",
    "time": "Date/time representation (`<time>` with optional machine-readable `datetime`).",
    "title": "Document/element title metadata (`<title>`).",
    "tr": "Table row (`<tr>`).",
    "track": "Timed media text track (`<track>`), void.",
    "u": "Unarticulated non-textual annotation underline (`<u>`).",
    "ul": "Unordered list container (`<ul>`).",
    "var": "Variable symbol text (`<var>`).",
    "video": "Video playback container (`<video>`).",
    "wbr": "Line-breaking opportunity hint (`<wbr>`), void.",
}

ELEMENT_NOTES: dict[str, str] = {
    "input": (
        "Native runtime behavior: in `@ui`, `<input>` is backed by a native input island when `type` "
        "is a text-like type (the default/fallback `IText` case), `search`, `number`, `password`, `checkbox`, "
        "`radio` or `range`. For `type` in `hidden`, `button`, `submit`, `reset`, `image`, `date`, `time`, "
        "`month`, `week`, `datetime-local`, `color` and `file`, no native input island is created and the node "
        "behaves as a plain element box. Single-line text-like inputs commit `change` on Enter and blur, so bind "
        "either `on_change` or a `keydown` Return handler (not both for the same submit action)."
    ),
    "textarea": (
        "Native runtime behavior: backed by a native multi-line input island in `@ui`. Initial text is `value` "
        "when given, otherwise the trimmed descendant text content (or the previous island snapshot's text); "
        "programmatic `value` changes are synced without re-emitting `change` for identical text. `on_input` "
        "receives `TextData` live text on typing; `change` fires on blur/Enter commit when the text changed."
    ),
    "select": (
        "Native runtime behavior: backed by a native select/dropdown island in `@ui`. Options are read from "
        "descendant `<option>` elements: the label is the `label` attribute when non-empty, else the trimmed "
        "descendant text; the option value is `value` when set, else the label. `on_change` / `on_input` receive "
        "`TextData` carrying the selected option's value string."
    ),
    "option": (
        "In `@ui`, `<option>` under `<select>` supplies a dropdown entry: `label` when non-empty is the display "
        "label, otherwise its child text; `value` is the value emitted on selection (falling back to the label)."
    ),
    "button": (
        "In `@ui`, `<button>` is laid out and painted by the normal `@ui` element tree (it is not a native input "
        "island). Attach activation with `on_click` (`Cmd`); `disabled=true` sets the `disabled` attribute which "
        "suppresses click activation."
    ),
    "form": (
        "In `@ui`, `<form>` is a regular container node; native `@ui` does not automatically dispatch a `submit` "
        "DOM event on Enter. For text inputs, native Enter/blur commits `change` (`TextData`) — bind form "
        "submission via input `on_change` or `keydown` Return (do not bind both for the same action), or call "
        "your submit logic from a button `on_click` command."
    ),
    "dialog": (
        "In `@ui`, `<dialog>` is laid out and painted as a regular container node (there is no automatic browser "
        "modal/top-layer behavior). `open` is stored as a boolean string attribute. `on_cancel` listens for "
        "`\"cancel\"` and `on_close` listens for `\"close\"` via `on_text` (only calls its `Emit` when dispatched "
        "with `TextData`); native `@ui` event dispatch does not emit these names automatically."
    ),
    "a": (
        "In `@ui`, `<a>` is a normal element node in the view tree: `href` is stored as an attribute and `on_click` "
        "can be attached via `attrs` if you want click handling (no built-in browser navigation occurs). `href` "
        "is a required labeled parameter — pass `href=\"...\"`."
    ),
    "canvas": (
        "`<canvas>` is an element node with tag `\"canvas\"` in `@ui`; size its box with typed `style` (e.g. "
        "`@style.Style::new().width(...).height(...)`), since this constructor has no `width`/`height` parameters. "
        "For custom canvas painting see `@ui.canvas(...)` and `@ext.Canvas` in the framework packages."
    ),
    "img": (
        "`<img>` is a void element (no `child` parameter). `src`, `alt`, `width`/`height` (`Int32`, pixels) and "
        "`style` size the element box in `@ui`."
    ),
}

# Curated value/unit hints by HTML key for common attributes (keyed by exact HTML attribute key).
ATTR_HINTS: dict[str, str] = {
    "abbr": "Abbreviation text describing a table header cell.",
    "accept": "Comma-separated file type filter for file inputs (e.g. `\"image/*,.pdf\"`).",
    "accept-charset": "Character encodings for form submission.",
    "accesskey": "Keyboard access-key shortcut hint.",
    "action": "Form action target URL.",
    "align": "Alignment hint string (`left`, `center`, `right`).",
    "allow": "Permissions policy string for embedded content.",
    "alpha": "Color/input alpha value text.",
    "alt": "Alternative text describing an image or non-text resource.",
    "anchor": "Anchor positioning reference.",
    "as": "Resource fetch destination hint (e.g. `\"image\"`, `\"script\"`, `\"style\"`).",
    "async": "Whether script loading/execution is asynchronous (stored as `\"true\"`/`\"false\"`).",
    "autocapitalize": "Capitalization behavior hint (`off`, `none`, `on`, `sentences`, `words`, `characters`).",
    "autocomplete": "Autofill/autocomplete token string (`on`, `off`, `name`, `email`, `username`, etc.).",
    "autocorrect": "Spellcheck auto-correction hint.",
    "autofocus": "Marks element to receive autofocus (stored as `\"true\"`/`\"false\"`).",
    "autoplay": "Marks media for automatic playback (stored as `\"true\"`/`\"false\"`).",
    "background": "Background image URL attribute.",
    "bgcolor": "Legacy background color attribute.",
    "border": "Legacy border width hint.",
    "capture": "Media capture hint (`user`, `environment`).",
    "charset": "Character encoding name (e.g. `\"utf-8\"`).",
    "checked": "Checked state of checkbox/radio inputs (stored as `\"true\"`/`\"false\"` in `Attrs.values`).",
    "cite": "URL referencing the source of a quote, deletion or insertion.",
    "closedby": "Dialog close-trigger hint.",
    "color": "Color value string.",
    "colorspace": "Color space name for color/canvas resources.",
    "cols": "Column count for `<textarea>` (in characters).",
    "colspan": "Number of table columns a cell spans.",
    "content": "Metadata content value paired with `name` or `http-equiv`.",
    "contenteditable": "Editable hint (`true`, `false`, `plaintext-only`).",
    "controls": "Marks media for playback controls (stored as `\"true\"`/`\"false\"`).",
    "coords": "Image-map hotspot coordinates string.",
    "crossorigin": "CORS setting (`anonymous` or `use-credentials`).",
    "csp": "Content Security Policy string for embedded content.",
    "data": "Machine-readable value or object resource URL.",
    "datetime": "Machine-readable date/time string.",
    "decoding": "Image decode hint (`sync`, `async`, `auto`).",
    "default": "Marks a default track (stored as `\"true\"`/`\"false\"`).",
    "defer": "Marks script to defer execution until document parsed (stored as `\"true\"`/`\"false\"`).",
    "dir": "Text direction (`ltr`, `rtl`, `auto`).",
    "dirname": "Direction-aware form field name suffix.",
    "disabled": "Disables interaction (`@ui` treats `disabled` as active for `\"true\"` or `\"disabled\"` values).",
    "download": "Suggested download filename (or download hint when set).",
    "draggable": "Drag-and-drop eligibility hint (`true`, `false`, `auto`).",
    "elementtiming": "Performance element-timing annotation name.",
    "enctype": "Form encoding type (e.g. `\"multipart/form-data\"`).",
    "enterkeyhint": "Virtual keyboard Enter key label hint (`enter`, `done`, `go`, `next`, `search`, `send`).",
    "exportparts": "Shadow DOM part export mapping string.",
    "fetchpriority": "Resource fetch priority hint (`high`, `low`, `auto`).",
    "for": "Target control `id` for a `<label>` or form-associated element.",
    "form": "Associated form `id` for a control outside `<form>`.",
    "formaction": "Override form action URL for a submit control.",
    "formenctype": "Override form encoding for a submit control.",
    "formmethod": "Override form method for a submit control.",
    "formnovalidate": "Bypasses form validation on submit (stored as `\"true\"`/`\"false\"`).",
    "formtarget": "Override form target browsing context.",
    "headers": "Space-separated `id` list of associated table header cells.",
    "height": "Pixel height (in pixels).",
    "high": "High threshold value for `<meter>` (integer attribute here).",
    "href": "Hyperlink destination URL.",
    "hreflang": "Language tag of the linked resource (e.g. `\"en\"`, `\"zh-CN\"`).",
    "http-equiv": "HTTP header name for `<meta>` equivalence.",
    "inert": "Marks subtree as inert/non-interactive (stored as `\"true\"`/`\"false\"`).",
    "inputmode": "Virtual keyboard layout hint (`text`, `numeric`, `decimal`, `tel`, `email`, `url`, `search`).",
    "integrity": "Subresource integrity hash string.",
    "is": "Customized built-in element tag name.",
    "ismap": "Server-side image map flag (stored as `\"true\"`/`\"false\"`).",
    "itemid": "Microdata item identifier.",
    "itemprop": "Microdata property name.",
    "itemref": "Space-separated microdata item id references.",
    "itemscope": "Microdata item scope flag (stored as `\"true\"`/`\"false\"`).",
    "itemtype": "Microdata item type URL.",
    "kind": "Track kind (`subtitles`, `captions`, `descriptions`, `chapters`, `metadata`).",
    "label": "Human-readable label string for options/optgroups/tracks or option buttons.",
    "lang": "BCP 47 language tag (e.g. `\"en-US\"`, `\"zh-CN\"`).",
    "language": "Legacy script language name.",
    "list": "Element `id` of a `<datalist>` of suggestions.",
    "loading": "Loading strategy (`lazy` or `eager`).",
    "loop": "Whether media loops playback (stored as `\"true\"`/`\"false\"`).",
    "low": "Low threshold value for `<meter>` (integer attribute here).",
    "max": "Maximum numeric value or upper bound.",
    "maxlength": "Maximum character count for text input (characters).",
    "media": "Media query string for resources or links.",
    "method": "Form HTTP method (`get` or `post`).",
    "min": "Minimum numeric value.",
    "minlength": "Minimum character count for text input (characters).",
    "multiple": "Allows selecting/entering multiple values (stored as `\"true\"`/`\"false\"`).",
    "muted": "Mutes audio by default (stored as `\"true\"`/`\"false\"`).",
    "name": "Form field name (used as key in submissions and to group radio buttons).",
    "nonce": "Cryptographic nonce for script/style resource loading.",
    "novalidate": "Disables form constraint validation (stored as `\"true\"`/`\"false\"`).",
    "open": "Open state flag for `<details>`/`<dialog>` (stored as `\"true\"`/`\"false\"`).",
    "optimum": "Optimal value for `<meter>` (integer attribute here).",
    "part": "Space-separated shadow part names.",
    "pattern": "Regular expression constraint string for input values.",
    "ping": "Space-separated URLs to ping on link activation.",
    "placeholder": "Hint text shown when an input/textarea value is empty.",
    "playsinline": "Allows inline (non-fullscreen) video playback (stored as `\"true\"`/`\"false\"`).",
    "popover": "Popover behavior hint (`auto`, `manual`, `hint`).",
    "poster": "Poster frame image URL shown before video playback.",
    "preload": "Media preload hint (`none`, `metadata`, `auto`).",
    "readonly": "Read-only flag on input-like elements (stored as `\"true\"`/`\"false\"`; native island reads `\"readonly\"` or `\"read_only\"`).",
    "referrerpolicy": "Referrer policy for requests (`no-referrer`, `origin`, `strict-origin-when-cross-origin`, etc.).",
    "rel": "Space-separated link relationship tokens (`stylesheet`, `noopener`, etc.).",
    "required": "Marks a field required (stored as `\"true\"`/`\"false\"`).",
    "reversed": "Reverses numbering of an ordered list (stored as `\"true\"`/`\"false\"`).",
    "role": "ARIA role string (e.g. `\"button\"`, `\"dialog\"`, `\"tab\"`, `\"alert\"`).",
    "rows": "Visible row count for `<textarea>` (lines).",
    "rowspan": "Number of table rows a cell spans.",
    "sandbox": "Iframe sandbox restriction tokens.",
    "selected": "Selected state of an `<option>` (stored as `\"true\"`/`\"false\"`).",
    "shape": "Image map shape (`rect`, `circle`, `poly`, `default`).",
    "size": "Input visible width / list box size (integer).",
    "sizes": "Image/source size hints string (e.g. `\"100vw\"` or `\"(min-width: 600px) 50vw, 100vw\"`).",
    "slot": "Slot name assigning content into a `<slot>`.",
    "span": "Number of table columns a `<col>`/`<colgroup>` spans.",
    "spellcheck": "Spellcheck hint (`true` or `false` text).",
    "src": "Resource URL (`src` attribute).",
    "srcdoc": "Inline HTML document string for an iframe.",
    "srclang": "Language of a text track.",
    "srcset": "Responsive image candidate URLs and descriptors.",
    "start": "Starting ordinal number for `<ol>` (or start value).",
    "step": "Numeric step granularity.",
    "summary": "Table summary text.",
    "tabindex": "Focus/navigation order integer (`-1` makes the element programmatically focusable but out of Tab order).",
    "target": "Target browsing context name (`_self`, `_blank`, `_parent`, `_top`, or frame/window name).",
    "translate": "Translation hint (`yes` or `no`).",
    "type": "Input/element type string (e.g. `\"button\"`, `\"text\"`, `\"checkbox\"` on `input`/`button`).",
    "usemap": "Image map reference (`#mapname`).",
    "value": "Value string associated with the element (input value, option value, param value, etc.).",
    "width": "Pixel width (in pixels).",
    "wrap": "Textarea wrapping hint (`soft`, `hard`, `off`).",
}

ARIA_DESCRIPTIONS: dict[str, str] = {
    "aria-activedescendant": "Element `id` of the currently active descendant option/item for composite widgets.",
    "aria-atomic": "Whether assistive tech should present the entire live region on change (`true`/`false`).",
    "aria-autocomplete": "Autocomplete behavior exposed to assistive tech (`none`, `inline`, `list`, `both`).",
    "aria-braillelabel": "Braille-specific accessible label string.",
    "aria-brailleroledescription": "Braille-specific role description string.",
    "aria-busy": "Whether the element is being updated (`true`/`false`) so assistive tech can defer announcements.",
    "aria-checked": "Tri-state checked state for accessibility (`true`, `false`, `mixed`).",
    "aria-colcount": "Total column count of a table/grid for accessibility (`-1` when unknown).",
    "aria-colindex": "1-based column index of a cell for accessibility.",
    "aria-colindextext": "Human-readable column index text alternative.",
    "aria-colspan": "Number of columns spanned by the cell for accessibility.",
    "aria-controls": "Space-separated `id`s of elements controlled by this element.",
    "aria-current": "Current item indicator within a set (`page`, `step`, `location`, `date`, `time`, `true`, `false`).",
    "aria-describedby": "Space-separated `id`s of elements providing descriptive text.",
    "aria-description": "Inline accessible description string.",
    "aria-details": "`id` of an element with additional details for this object.",
    "aria-disabled": "Marks the element disabled for assistive tech (`true`/`false`); `@ui` also reads `aria-disabled` for disabled state.",
    "aria-dropeffect": "Legacy drop effect hint (`copy`, `move`, `link`, `execute`, `popup`, `none`).",
    "aria-errormessage": "`id` of element(s) describing an error state.",
    "aria-expanded": "Whether the controlled group is expanded (`true`/`false`).",
    "aria-flowto": "Space-separated `id`s defining alternative reading order.",
    "aria-grabbed": "Legacy drag-and-drop grabbed state (`true`/`false`/`undefined`).",
    "aria-haspopup": "Type of popup this element opens (`false`, `true`, `menu`, `listbox`, `tree`, `grid`, `dialog`).",
    "aria-hidden": "Hides element from assistive technology (`true`/`false`).",
    "aria-invalid": "Error state of the value (`false`, `true`, `grammar`, `spelling`).",
    "aria-keyshortcuts": "Keyboard shortcut string(s) announced to assistive tech.",
    "aria-label": "Accessible name string; `@ui` reads `aria-label` for labels/accessibility naming.",
    "aria-labelledby": "Space-separated `id`s of elements labelling this element (higher priority than `aria-label` in ARIA).",
    "aria-level": "Hierarchical level integer of headings/treeitems.",
    "aria-live": "Live region politeness (`off`, `polite`, `assertive`).",
    "aria-modal": "Whether a dialog is modal (`true`/`false`).",
    "aria-multiline": "Whether an input supports multiple lines (`true`/`false`).",
    "aria-multiselectable": "Whether a listbox/grid allows multiple selection (`true`/`false`).",
    "aria-orientation": "Orientation of widget (`horizontal` or `vertical`).",
    "aria-owns": "Space-separated `id`s of elements treated as owned children in accessibility tree.",
    "aria-placeholder": "Accessible placeholder hint when no value is present.",
    "aria-posinset": "1-based position of item within its current set.",
    "aria-pressed": "Toggle button pressed state (`true`, `false`, `mixed`).",
    "aria-readonly": "Whether the element value is read-only for assistive tech (`true`/`false`).",
    "aria-relevant": "Which changes inside a live region are announced (`additions`, `removals`, `text`, `all`).",
    "aria-required": "Whether a value is required before submission (`true`/`false`).",
    "aria-roledescription": "Human-readable localized role description string.",
    "aria-rowcount": "Total row count of a table/grid for accessibility (`-1` when unknown).",
    "aria-rowindex": "1-based row index of a row/cell for accessibility.",
    "aria-rowindextext": "Human-readable row index text alternative.",
    "aria-rowspan": "Number of rows spanned by the cell for accessibility.",
    "aria-selected": "Whether an option/tab/gridcell is currently selected (`true`/`false`).",
    "aria-setsize": "Total number of items in the current set (`-1` when unknown).",
    "aria-sort": "Sort direction of a column header (`ascending`, `descending`, `none`, `other`).",
    "aria-valuemax": "Maximum numeric value of a range widget for accessibility.",
    "aria-valuemin": "Minimum numeric value of a range widget for accessibility.",
    "aria-valuenow": "Current numeric value of a range widget for accessibility.",
    "aria-valuetext": "Human-readable text alternative for a range value.",
}

EVENT_PAYLOAD_NOTES: dict[str, str] = {
    "click": "Pointer click paths dispatch `MouseData` in `@ui`, though manual `Attrs::dispatch` can pass any `EventData`.",
    "contextmenu": "Dispatched with `MouseData` by `Session::context_menu` / context-menu paths.",
    "mousedown": "Dispatched with `MouseData` by `@ui` pointer press paths.",
    "mouseup": "Dispatched with `MouseData` by `@ui` pointer release paths.",
    "mousemove": "Dispatched with `MouseData` by `@ui` hover paths.",
    "pointerdown": "Dispatched with `MouseData` by `@ui` pointer press paths.",
    "pointerup": "Dispatched with `MouseData` by `@ui` pointer release paths.",
    "pointermove": "Dispatched with `MouseData` by `@ui` pointer movement paths.",
    "keydown": "Dispatched with `KeyData(k)` (`@common.Keyboard`) on key press (`Session::key` delivers this channel too — do not also bind the same hotkey in `@sub.on_key_down`).",
    "keyup": "Dispatched with `KeyData(k)` (`@common.Keyboard`) on key release.",
    "input": "Native input islands dispatch `TextData(text)` while typing/moving/selecting (checkbox/radio pass `\"true\"`/`\"false\"`).",
    "change": "Native input islands dispatch `TextData` with the committed value (Enter/blur commit on text fields; checkbox/radio pass `\"true\"`/`\"false\"`; select passes option value string).",
    "scroll": "Dispatched with `ScrollData(s)` from scroll handling.",
    "wheel": "Dispatched with `ScrollData(s)` from wheel handling.",
    "focus": "Dispatched to the target node only (non-bubbling) with `NoData` by `@ui` focus-boundary tracking.",
    "blur": "Dispatched to the target node only (non-bubbling) with `NoData` by `@ui` focus-boundary tracking.",
    "mouseenter": "Dispatched on hover-path entry with `NoData` by `@ui` mouse move handling.",
    "mouseleave": "Dispatched on hover-path exit with `NoData` by `@ui` mouse move handling.",
    "magnify": "Dispatched with `DoubleData(amount)` by `Session::magnify` (note this helper registers under its event key).",
}

# Browser-style events that native @ui runtime does not emit automatically.
NON_NATIVE_AUTO_EVENTS = {
    "beforeinput",
    "compositionend",
    "compositionstart",
    "compositionupdate",
    "copy",
    "cut",
    "paste",
    "dblclick",
    "dragend",
    "dragenter",
    "dragleave",
    "dragover",
    "dragstart",
    "drop",
    "mouseover",
    "mouseout",
    "pointercancel",
    "reset",
}


def _wrap_para(out: list[str], text: str) -> None:
    t = " ".join(text.split())
    if not t:
        return
    for ln in textwrap.wrap(t, width=WIDTH, break_long_words=False, break_on_hyphens=False):
        out.append("/// " + ln if ln else "///")


def _gap(out: list[str]) -> None:
    if out and out[-1] != "///":
        out.append("///")


def _wrap_bullet(out: list[str], pname: str, desc: str) -> None:
    wrapped = textwrap.wrap(
        " ".join(desc.split()),
        width=WIDTH - 2,
        initial_indent=f"- `{pname}`: ",
        subsequent_indent="  ",
        break_long_words=False,
        break_on_hyphens=False,
    )
    for w in wrapped:
        out.append("/// " + w)


def _add_example(out: list[str], example: list[str], label: str = "Example:") -> None:
    _gap(out)
    out.append(f"/// {label}")
    out.append("/// ```mbt nocheck")
    for ln in example:
        s = ln.rstrip()
        out.append("/// " + s if s else "///")
    out.append("/// ```")


def _param_bullet_text(
    p: dict,
    tag: str,
    attr_name_fn,
    event_hooks: dict,
) -> str | None:
    kind = p["kind"]
    name = p["name"]
    typ = p["type"]
    if kind == "positional":
        if typ == "C":
            return (
                "Child content (`IsChildren`): pass a `String` (becomes a text node), a single `Html`, "
                "or `Array[Html]`; converted via `child.to_children()`."
            )
        if typ == "Array[Html]":
            return "Array of child `Html` nodes placed inside the element."
        if typ == "String":
            return "Text content string of the element."
        return f"Positional parameter of type `{typ}`."

    req = "Required labeled parameter (`~`, pass `name=value` at the call site)." if kind == "labeled" else ""

    if name == "style":
        return (
            "Optional typed `@style.Style` (not a raw CSS string); merged via `with_style` into the `style` "
            "field read by `@ui` layout and paint."
        )
    if name == "id":
        return "Optional `id` attribute string (overridden by `attrs.id` when `attrs` sets one)."
    if name == "class":
        return "Optional space-separated CSS classes, appended via `with_class` to classes on `attrs`."
    if name == "title":
        return "Optional `title` tooltip attribute."
    if name == "hidden":
        return "Optional visibility flag: `true` marks the element hidden (`with_hidden` ORs, so it never clears an existing hidden flag)."
    if name == "attrs":
        return (
            "Optional extra `Attrs` merged via `merge` after the common parameters (styles merge, classes "
            "concatenate, `attrs.id`/`title` win when set, `values`/`handlers` concatenate — note `values` "
            "duplicates read last via `get` and serialize once with that last value in `render_to_string`)."
        )
    if name == "escape":
        return (
            "Forwarded as boolean string attribute `\"escape\"` (`\"true\"`/`\"false\"`); `@ui` renders text "
            "children as native text runs rather than parsing HTML markup."
        )
    if name.startswith("on_") and typ in event_hooks:
        ev = name[3:]
        if typ == "@cmd.Cmd":
            hint = f"Optional `@cmd.Cmd` run when `{ev}` fires (ignores event payload). Pass a command such as `emit(...)` from `view` or `@cmd.none`."
        elif typ == "@cmd.Emit[@common.Mouse]":
            hint = f"Optional `@cmd.Emit[@common.Mouse]` emitter run with the `Mouse` payload on `{ev}` (`MouseData`; returns `@cmd.none` for other payloads)."
        elif typ == "@cmd.Emit[@common.Keyboard]":
            hint = f"Optional `@cmd.Emit[@common.Keyboard]` emitter run with the `Keyboard` payload on `{ev}` (`KeyData`; returns `@cmd.none` for other payloads)."
        elif typ == "@cmd.Emit[@common.Scroll]":
            hint = f"Optional `@cmd.Emit[@common.Scroll]` emitter run with the `Scroll` payload on `{ev}` (`ScrollData`; returns `@cmd.none` for other payloads)."
        elif typ == "@cmd.Emit[String]":
            if name == "on_input":
                hint = f"Optional `@cmd.Emit[String]` emitter run with the `TextData` string on `{ev}` (live typing / range input text; checkbox/radio `\"true\"`/`\"false\"`)."
            elif name == "on_change":
                hint = (
                    f"Optional `@cmd.Emit[String]` emitter run with `TextData` text on `{ev}` (committed/selected value text; "
                    "checkbox/radio pass `\"true\"`/`\"false\"`, select passes option value string)."
                )
            elif name == "on_close":
                hint = (
                    "Optional `@cmd.Emit[String]` registered on `\"close\"` via `on_text` (only calls the emitter when "
                    "dispatched with `TextData`; native `@ui` dispatch does not emit `\"close\"` automatically)."
                )
            else:
                hint = f"Optional `@cmd.Emit[String]` emitter run with the `TextData` payload on `{ev}` (`@cmd.none` for other payload variants)."
        else:
            hint = f"Optional typed event handler for `{ev}`."
        return (req + " " + hint).strip()

    key = attr_name_fn(name, typ)
    base_hint = ATTR_HINTS.get(key)
    if typ in ("Target", "Scope", "InputType"):
        if typ == "InputType":
            base_hint = (
                "Input `type` via `InputType` enum (`.to_attr()`): controls native input island kind "
                "(`Text`/`Search`/`Number`/`Password`/`Checkbox`/`Radio`/`Range` map to native islands; several "
                "picker/button types have no native input island)."
            )
        elif typ == "Target":
            base_hint = "Target browsing context via `Target` (`.to_attr()` gives `\"_self\"` for `Self` or `\"_blank\"` for `Blank`)."
        elif typ == "Scope":
            base_hint = "Header scope via `Scope` (`.to_attr()` gives `\"row\"`, `\"col\"`, `\"rowgroup\"` or `\"colgroup\"`)."

    if base_hint is None:
        if typ == "Bool":
            base_hint = f"Boolean value stored in `{key}` as string `\"true\"`/`\"false\"` via `set_bool`."
        elif typ == "Int32":
            base_hint = f"Integer `{key}` attribute stored as decimal text via `set_int`."
        elif typ == "String":
            base_hint = f"String value for the `{key}` attribute via `set_str`."
        else:
            base_hint = f"Value forwarded for `{key}` of type `{typ}`."

    if typ == "Bool" and base_hint and "stored" not in base_hint.lower():
        base_hint = base_hint.rstrip(".") + f" (stored in `{key}` as `\"true\"`/`\"false\"`)."
    if typ == "Bool" and key == "read_only":
        base_hint = (
            "Read-only input flag (key is `\"read_only\"` here, which the native input island checks along with `\"readonly\"`); "
            "stored as `\"true\"`/`\"false\"`."
        )
    if typ == "String" and key == "auto_complete":
        base_hint = (
            "Stored as attribute key `\"auto_complete\"` (note underscore); the native input island does not read "
            "autocomplete hints — use `Attrs::autocomplete(...)` (`\"autocomplete\"` key) or read back via `Attrs::get`."
        )
    if typ == "Int32":
        base_hint = base_hint.rstrip(".") + f" (integer stored as decimal text in `{key}`"
        if tag in ("input", "progress", "meter") and key in ("value", "min", "max", "step"):
            base_hint += "; typed `Int32`, pass integer literals"
        base_hint += ")."

    return (req + " " + base_hint).strip()


# Self-contained examples that run inside package `justjavac/bui-rabbita/html`
# (wrapped by the doc-check harness in `fn ... -> Unit { ... }`).
ELEMENT_EXAMPLES: dict[str, list[str]] = {
    "a": [
        'let link = a(href="https://example.com/release.zip", target=Target::Blank, download="bui.zip", "Download")',
        "ignore(link)",
    ],
    "button": [
        'let primary = button(on_click=@cmd.none, "Save")',
        'let disabled_btn = button(disabled=true, "Saving...")',
        "ignore(primary)",
        "ignore(disabled_btn)",
    ],
    "input": [
        'let emit_text = @cmd.Emit(fn(s : String) -> @cmd.Cmd { @cmd.none })',
        'let field = input(input_type=InputType::Text, placeholder="Email", value="", on_input=emit_text, on_change=emit_text)',
        "ignore(field)",
        'let cb = input(input_type=InputType::Checkbox, checked=true, on_change=emit_text)',
        "ignore(cb)",
    ],
    "div": [
        "let card = div(",
        "  style=@style.Style::new().flex_col().padding_all(12.0),",
        '  id="card",',
        '  class="panel elevated",',
        "  on_click=@cmd.none,",
        '  [span("Title"), span("Body")],',
        ")",
        "ignore(card)",
    ],
    "span": [
        'let badge = span(style=@style.Style::new().padding_all(4.0), "Beta")',
        "ignore(badge)",
    ],
    "p": [
        'let para = p("Build and test completed without errors.")',
        "ignore(para)",
    ],
    "label": [
        'let lab = label(for_="email-input", "Email address")',
        "ignore(lab)",
    ],
    "img": [
        'let icon = img(src="icons/logo.png", alt="BUI logo", width=64, height=64)',
        "ignore(icon)",
    ],
    "form": [
        'let emit_q = @cmd.Emit(fn(s : String) -> @cmd.Cmd { @cmd.none })',
        'let f = form(action="/search", method_="get", on_submit=@cmd.none, [',
        '  input(name="q", value="bui", on_change=emit_q),',
        '  button(type_="submit", "Search"),',
        "])",
        "ignore(f)",
    ],
    "select": [
        'let emit_sel = @cmd.Emit(fn(s : String) -> @cmd.Cmd { @cmd.none })',
        'let sel = select(on_change=emit_sel, [',
        '  option(value="fast", selected=true, "Fast"),',
        '  option(value="safe", "Safe"),',
        "])",
        "ignore(sel)",
    ],
    "option": [
        'let opt = option(value="png", label="PNG image", selected=true, "PNG")',
        "ignore(opt)",
    ],
    "textarea": [
        'let emit_ta = @cmd.Emit(fn(s : String) -> @cmd.Cmd { @cmd.none })',
        'let ta = textarea(name="notes", rows=4, placeholder="Notes...", on_input=emit_ta, "Initial note")',
        "ignore(ta)",
    ],
    "ul": [
        'let list = ul([li("First"), li("Second"), li(value=5, "Fifth")])',
        "ignore(list)",
    ],
    "li": [
        'let item = li(on_click=@cmd.none, "Item 1")',
        "ignore(item)",
    ],
    "h1": [
        'let title = h1("Settings")',
        "ignore(title)",
    ],
    "canvas": [
        "let c = canvas(style=@style.Style::new().width(320.0).height(200.0), \"Canvas fallback\")",
        "ignore(c)",
    ],
    "table": [
        'let t = table([tr([th(scope=Scope::Col, "Name"), th(scope=Scope::Col, "Size")]), tr([td("a.txt"), td("1 KB")])])',
        "ignore(t)",
    ],
    "tr": [
        'let row = tr([td(colspan=2, "Merged"), td("x")])',
        "ignore(row)",
    ],
    "td": [
        'let cell = td(colspan=2, "Spanning two columns")',
        "ignore(cell)",
    ],
    "th": [
        'let head_cell = th(scope=Scope::Col, "Metric")',
        "ignore(head_cell)",
    ],
    "progress": [
        'let pr = progress(value=40, max=100, "40%")',
        "ignore(pr)",
    ],
    "meter": [
        'let m = meter(value=7, min=0, max=10, low=3, high=8, optimum=9, "7")',
        "ignore(m)",
    ],
    "details": [
        'let det = details(open=true, [summary("Advanced"), div("Hidden settings")])',
        "ignore(det)",
    ],
    "summary": [
        'let sum = summary("Advanced options")',
        "ignore(sum)",
    ],
    "dialog": [
        'let dlg = dialog(open=false, [p("Confirm action?")])',
        "ignore(dlg)",
    ],
    "video": [
        'let v = video(src="intro.mp4", controls=true, loop_=false, "Your device does not support video")',
        "ignore(v)",
    ],
    "audio": [
        'let au = audio(src="beep.ogg", controls=true, muted=false, "Audio playback not supported")',
        "ignore(au)",
    ],
    "html": [
        'let doc = html([div("Content")])',
        "ignore(doc)",
    ],
}


def element_doc_lines(
    tag: str,
    fn_name: str,
    params: list[dict],
    event_hooks: dict,
    attr_name_fn,
) -> list[str]:
    out: list[str] = []
    desc = TAG_DESCRIPTIONS.get(tag, f"HTML `<{tag}>` element.")
    _wrap_para(out, f"{desc} Returns an `@html.Html` element node (tag `\"{tag}\"`).")
    if tag == "html":
        _gap(out)
        _wrap_para(
            out,
            "`html` takes positional `children : Array[Html]` (no `C : IsChildren` conversion needed) and produces `<html>` with tag `\"html\"`.",
        )
    _gap(out)
    for p in params:
        t = _param_bullet_text(p, tag, attr_name_fn, event_hooks)
        if t:
            _wrap_bullet(out, p["name"], t)
    notes: list[str] = []
    if tag in ELEMENT_NOTES:
        notes.append(ELEMENT_NOTES[tag])
    for n in notes:
        _gap(out)
        _wrap_para(out, n)
    ex = ELEMENT_EXAMPLES.get(tag)
    if ex:
        _add_example(out, ex)
    return out


ATTR_METHOD_EXAMPLES: dict[str, list[str]] = {
    "placeholder": [
        'let a = Attrs::build().placeholder("Search downloads...")',
        'ignore(a.get("placeholder"))',
    ],
    "disabled": [
        "let a = Attrs::build().disabled(true)",
        "ignore(a.get(\"disabled\")) // Some(\"true\")",
    ],
    "checked": [
        "let a = Attrs::build().checked(false)",
        'ignore(a.get("checked")) // Some("false")',
    ],
    "type_": [
        'let a = Attrs::build().type_("button")',
        'ignore(a.get("type"))',
    ],
    "tabindex": [
        "let a = Attrs::build().tabindex(-1)",
        "ignore(a)",
    ],
    "rel": [
        'let a = Attrs::build().rel("noopener noreferrer")',
        "ignore(a)",
    ],
    "href": [
        'let a = Attrs::build().href("https://mooncakes.io/packages/justjavac/bui")',
        "ignore(a)",
    ],
    "role": [
        'let a = Attrs::build().role("dialog").aria_label("Confirm download")',
        "ignore(a)",
    ],
    "aria_label": [
        'let a = Attrs::build().aria_label("Close dialog")',
        'ignore(a.get("aria-label"))',
    ],
    "aria_disabled": [
        'let a = Attrs::build().aria_disabled("true")',
        "ignore(a)",
    ],
    "value": [
        'let a = Attrs::build().value("https://example.com/a.zip")',
        'ignore(a.get("value"))',
    ],
    "on_click": [
        "let a = Attrs::build().on_click(fn(d : EventData) -> @cmd.Cmd {",
        "  match d {",
        "    MouseData(_) => @cmd.none",
        "    _ => @cmd.none",
        "  }",
        "})",
        'ignore(a.dispatch("click", NoData))',
    ],
    "on_input": [
        "let a = Attrs::build().on_input(fn(d : EventData) -> @cmd.Cmd {",
        "  match d {",
        "    TextData(s) => { ignore(s); @cmd.none }",
        "    _ => @cmd.none",
        "  }",
        "})",
        'ignore(a.dispatch("input", TextData("hi")))',
    ],
    "on_keydown": [
        "let a = Attrs::build().on_keydown(fn(d : EventData) -> @cmd.Cmd {",
        "  match d {",
        "    KeyData(_) => @cmd.none",
        "    _ => @cmd.none",
        "  }",
        "})",
        "ignore(a)",
    ],
    "on_scroll": [
        "let a = Attrs::build().on_scroll(fn(d : EventData) -> @cmd.Cmd {",
        "  match d {",
        "    ScrollData(_) => @cmd.none",
        "    _ => @cmd.none",
        "  }",
        "})",
        "ignore(a)",
    ],
    "copy": [
        'let base = Attrs::build().id("base-id")',
        'let copied = base.copy().title("Child")',
        'ignore(copied.get("id"))',
    ],
}


def attr_method_doc_lines(method: str, params: list[str], attr_key_fn, attrs_manual: set) -> list[str] | None:
    # Mirrors gen_html.py's gating: None means generator emits no method for this entry.
    if method in attrs_manual:
        return None
    out: list[str] = []
    if len(params) == 0:
        if method == "copy":
            _wrap_para(
                out,
                "Returns a copy of this `Attrs` with independent `values` and `handlers` arrays (style/option values are shared immutably; handler closures themselves are not cloned).",
            )
            ex = ATTR_METHOD_EXAMPLES.get("copy")
            if ex:
                _add_example(out, ex)
            return out
        return None
    typ = params[0]
    if typ.startswith("("):
        event = method[3:] if method.startswith("on_") else method
        if event == "dbclick":
            event = "dblclick"
        _wrap_para(
            out,
            f'Registers a `(EventData) -> @cmd.Cmd` handler for `"{event}"` events on this `Attrs` (appends via `add_handler` and returns a new `Attrs`).',
        )
        _gap(out)
        _wrap_bullet(
            out,
            "handler",
            "Called by `Attrs::dispatch` or `@ui` event bubbling with the `EventData` payload. Its return `@cmd.Cmd` is collected and executed by the `@ui` runtime during event dispatch.",
        )
        _gap(out)
        notes: list[str] = []
        notes.append(
            "Handlers with the same event name accumulate in registration order — chaining another `on_*` adds a handler rather than replacing previous ones. Use `Attrs::get`/`has_handler` and `Attrs::dispatch` to inspect or invoke handlers manually (`Attrs::dispatch` returns the array of produced `Cmd`s without running them)."
        )
        if method == "on_dbclick":
            notes.insert(0, f"`on_dbclick` is an alias registered under `\"{event}\"`, identical to `on_dblclick` (calling both registers two handlers).")
        if event in EVENT_PAYLOAD_NOTES:
            notes.append(EVENT_PAYLOAD_NOTES[event])
        elif event in NON_NATIVE_AUTO_EVENTS:
            notes.append(
                f"Native `@ui` runtime does not automatically dispatch `\"{event}\"`; this handler runs when `\"{event}\"` is passed to `Attrs::dispatch` (which collects the returned `Cmd` into its result array)."
            )
        else:
            notes.append(
                "Match `EventData` variants defensively (include a `_` fallback): payload types depend on how the event is dispatched (`MouseData`, `KeyData`, `TextData`, `ScrollData`, `NoData`, etc.)."
            )
        if event in ("focus", "blur"):
            notes.append("Note: `focus` and `blur` do not bubble — they are dispatched to the target node only.")
        for n in notes:
            _gap(out)
            _wrap_para(out, n)
        ex = ATTR_METHOD_EXAMPLES.get(method)
        if ex:
            _add_example(out, ex)
        return out
    if typ not in ("String", "Bool", "Int32"):
        return None
    key = attr_key_fn(method)
    hint = ARIA_DESCRIPTIONS.get(key) or ATTR_HINTS.get(key)
    if typ == "String":
        storage = f"Stored as string attribute `{key}` via `set_str` (replaces matching key entries in place, or appends if absent)."
        first = f"Sets the `{key}` attribute on this `Attrs` and returns the updated copy."
        if hint:
            _wrap_para(out, f"{hint} {storage}")
        else:
            _wrap_para(out, first + " " + storage)
    elif typ == "Bool":
        storage = f"Stored via `set_bool` as string `\"true\"`/`\"false\"` in attribute `{key}`."
        if hint:
            _wrap_para(out, f"{hint} {storage}")
        else:
            _wrap_para(out, f"Sets `{key}` to `\"true\"` or `\"false\"` on this `Attrs`. {storage}")
    else:
        storage = f"Stored via `set_int` as decimal text in attribute `{key}`."
        if hint:
            _wrap_para(out, f"{hint} {storage}")
        else:
            _wrap_para(out, f"Sets integer attribute `{key}` on this `Attrs`. {storage}")
    _gap(out)
    _wrap_bullet(out, "value", f"New `{typ}` value for `{key}`.")
    _gap(out)
    _wrap_para(
        out,
        "Returns a new `Attrs` (does not mutate `self`); chain methods to compose several attributes. `get(key)` returns the last matching `values` entry if you inspect them.",
    )
    ex = ATTR_METHOD_EXAMPLES.get(method)
    if ex:
        _add_example(out, ex)
    return out
