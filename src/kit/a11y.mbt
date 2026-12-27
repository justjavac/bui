// Accessibility (C: BK_a11y_supported/wanted/set_subtree/tree/action,
// BKA11yNode, BKA11yRequest, BK_ROLE_*, BK_A11Y_* flags and actions).

///|
/// Returns `true` when the kit was compiled with the `a11y` feature enabled
/// (AccessKit / platform screen-reader bridge built in).
///
/// When `false` (built without `a11y`), the API entry points still link and run
/// as harmless no-ops, but `a11y_wanted` always returns `false`,
/// `a11y_set_subtree` and `a11y_action` always return `false`, and `a11y_tree`
/// returns `Some(([], 0UL))` (an empty node array and focus id `0`). Gate host
/// accessibility work on `a11y_supported()` (and `a11y_wanted(node)`) if you
/// want to skip maintaining subtrees in non-a11y builds.
///
/// C: `int BK_a11y_supported(void)`
pub fn a11y_supported() -> Bool {
  @bui.a11y_supported() != 0
}

///|
/// Returns `true` while a screen reader (or another accessibility client, or a
/// prior `a11y_tree` call — see below) is reading the context `node` belongs to;
/// `false` for a null/detached node with no context, or when `a11y_supported()`
/// is `false`.
///
/// The kit builds no accessibility tree and emits no accessibility work until
/// the context is first read, so hosts with self-drawn content should only keep
/// subtrees up to date while `a11y_wanted(node)` is `true` to avoid per-frame
/// overhead when no assistive client is present. When reading starts (the
/// native bridge attaches, or the first `a11y_tree` call sets the context's
/// read flag), the context's root node receives `EventKind::A11yTree`
/// (`BK_EV_A11Y_TREE`) so the host can call `a11y_set_subtree` for its subtrees.
/// Always `false` when built without the `a11y` feature.
///
/// C: `int BK_a11y_wanted(const BKNode * node)`
pub fn a11y_wanted(node : Node) -> Bool {
  @bui.a11y_wanted(node.inner) != 0
}

///|
/// One entry of a host-supplied accessibility subtree (wrapping C `BKA11yNode`),
/// passed to `a11y_set_subtree` and also returned in the flat array from
/// `a11y_tree`. Build with `A11yNode::new` plus the `with_*` copy builders
/// (each returns a new `A11yNode`, leaving `self` unchanged).
///
/// Key rules for subtrees passed to `a11y_set_subtree`:
/// - Flat pre-order list: entries appear in reading order with every parent
///   earlier than its children; `parent` is the 0-based array index of the
///   parent entry, or `-1` for a top-level entry that becomes a child of the
///   node holding the subtree.
/// - `role` is a `@bui.BK_ROLE_*` constant (WAI-ARIA-like roles; `BK_ROLE_GENERIC`
///   `0` is a pass-through container skipped by readers in favor of its
///   children). `flags` is a bitmask of `@bui.BK_A11Y_*` STATE flag bits
///   (`1 << 0` .. `1 << 24`), combined with `|`. Note these state flags share
///   the `BK_A11Y_` prefix with ACTION constants (`BK_A11Y_CLICK`, etc.): never
///   mix action codes into `flags`.
/// - `id` has two distinct roles depending on direction: when SUBMITTING a
///   subtree it is your host key (nonzero, unique within the subtree, kept
///   stable across updates); when READ from `a11y_tree` it is a kit-assigned
///   tree id (host keys are mixed with the holder's id and top bit set), which
///   is what `a11y_action` expects back. On `EventKind::A11yAction` events
///   (`Event::a11y()`), `A11yRequest.id` is translated back to your host key.
/// - All strings (`name`, `description`, `value`) are UTF-8 and copied by the
///   kit on `a11y_set_subtree` and copied out of C on `a11y_tree` (safe to
///   retain the returned `A11yNode` values after the call). Bounds `x`, `y`,
///   `w`, `h` are window-pixel `Double`s (stored as C `float`).
///
/// Example:
/// ```mbt nocheck
/// let group = A11yNode::new(id=1UL, role=@bui.BK_ROLE_GROUP, name="Audio")
/// let base = A11yNode::new(id=2UL, parent=0, role=@bui.BK_ROLE_SLIDER, name="Volume")
/// let with_state = base.with_flags(@bui.BK_A11Y_FOCUSABLE | @bui.BK_A11Y_NUMERIC).with_value("50%")
/// let slider = with_state.with_numeric(50.0, 0.0, 100.0, 1.0).with_rect(10.0, 30.0, 200.0, 24.0).with_description("Playback volume")
/// let nodes : Array[A11yNode] = [group, slider]
/// let req = A11yRequest::new(2UL, @bui.BK_A11Y_SET_VALUE, text="60")
/// let _ = (nodes, req.action, req.text)
/// ```
pub(all) struct A11yNode {
  /// Nonzero identifier (`UInt64`). In `a11y_set_subtree` input: your host key,
  /// unique within that subtree and stable across updates (kit rejects `0` or
  /// duplicates). In `a11y_tree` output: kit-assigned tree node id (unique in
  /// the tree), which is what `A11yRequest.id` needs for `a11y_action` and what
  /// `a11y_tree`'s returned focus `UInt64` refers to. On `EventKind::A11yAction`
  /// events delivered to the subtree holder, `A11yRequest.id` is converted back
  /// to this host key.
  id : UInt64
  /// Zero-based index of this entry's parent in the same flat `Array[A11yNode]`
  /// (must be strictly earlier than this entry's own index so parents precede
  /// children). `-1` means a root of the subtree: a direct child of the kit
  /// node passed to `a11y_set_subtree`. In `a11y_tree` output, `-1` marks the
  /// window root (`BK_ROLE_WINDOW`).
  parent : Int
  /// Semantic role from `@bui.BK_ROLE_*` (`@bui.BK_ROLE_GENERIC` = `0` default,
  /// `BK_ROLE_BUTTON` = `9`, `BK_ROLE_SLIDER` = `18`, `BK_ROLE_WINDOW` = `1`,
  /// etc., up to `BK_ROLE_COUNT` = `75`). `BK_ROLE_GENERIC` containers are
  /// skipped by screen readers (their children attach to the nearest visible
  /// ancestor role). Ignored when a backing `widget` supplies its own role.
  role : Int
  /// Nesting level (`UInt16` in C): heading depth `1..6` for `BK_ROLE_HEADING`,
  /// depth starting at `1` for `BK_ROLE_TREE_ITEM`; `0` (default) means no
  /// level. Set with `A11yNode::with_level` (or struct update).
  level : Int
  /// Bitmask of `@bui.BK_A11Y_*` state/ability flag values (`1` `FOCUSABLE`,
  /// `2` `FOCUSED`, `4` `DISABLED`, `8` `CHECKABLE`, `16` `CHECKED`, `32` `MIXED`,
  /// `64` `EXPANDABLE`, `128` `EXPANDED`, `256` `SELECTABLE`, `512` `SELECTED`,
  /// `1024` `CLICKABLE`, `2048` `EDITABLE`, `4096` `NUMERIC`, ..., `1 << 24`
  /// `DEFAULT`; `BK_A11Y_FLAGS_ALL = 33554431`). Combine with `|` and test with
  /// `&`. Ability/state pairing conventions: `CHECKED` and `MIXED` need
  /// `CHECKABLE` and are mutually exclusive; `EXPANDED` needs `EXPANDABLE`;
  /// `SELECTED` needs `SELECTABLE`; `FOCUSED` needs `FOCUSABLE` and at most one
  /// node in the tree has `FOCUSED`; at most one of `LIVE_POLITE` / `LIVE_ASSERTIVE`;
  /// set `NUMERIC` when `num`/`min`/`max`/`step` describe the value.
  flags : Int
  /// Accessible name (UTF-8) announced as the control's label, e.g. `"Save"`.
  /// `""` means no explicit name. When `widget` is `Some(...)`, a non-empty
  /// `name` replaces the kit widget's own name.
  name : String
  /// Longer accessible description (UTF-8) supplementing `name` (like ARIA
  /// description); `""` for none. Use `A11yNode::with_description` to set.
  description : String
  /// Current value formatted as text for screen readers (UTF-8), e.g. `"50%"`
  /// or text field contents (`"Alice"`). `""` when not applicable. Use
  /// `A11yNode::with_value` to set; for pure numeric range widgets prefer
  /// also setting `NUMERIC` and `num`/`min`/`max`/`step`.
  value : String
  /// Left edge of the accessible bounding box in window pixels (`Double`,
  /// stored as `Float` in C). Screen readers use it to position highlight
  /// overlays and braille/magnifier views. Set via `A11yNode::with_rect`.
  x : Double
  /// Top edge of the accessible bounding box in window pixels (`Double`,
  /// stored as `Float` in C). Set via `A11yNode::with_rect`.
  y : Double
  /// Width of the accessible bounding box in window pixels (`Double`, stored
  /// as `Float` in C). Set via `A11yNode::with_rect`.
  w : Double
  /// Height of the accessible bounding box in window pixels (`Double`, stored
  /// as `Float` in C). Set via `A11yNode::with_rect`.
  h : Double
  /// Current numeric value in `Double` (used when `flags` includes
  /// `BK_A11Y_NUMERIC`, e.g. sliders, spin buttons, meters, progress bars).
  num : Double
  /// Minimum numeric value for `BK_A11Y_NUMERIC` entries (`Double`); pass
  /// `0.0/0.0` (`NaN`) for an unbounded minimum per C `BKA11yNode` convention.
  min : Double
  /// Maximum numeric value for `BK_A11Y_NUMERIC` entries (`Double`); `NaN`
  /// (`0.0/0.0`) means unbounded maximum per C `BKA11yNode` convention.
  max : Double
  /// Numeric step increment for `BK_A11Y_NUMERIC` entries (`Double`), used by
  /// readers for increment/decrement semantics. Defaults to `0.0` from `new`.
  step : Double
  /// Optional kit widget (`Node?`) that stands for this entry — e.g. a native
  /// kit checkbox or text field backing an HTML element in a self-drawn view.
  /// When `Some(w)`, the kit widget's role, value, states and actions are used
  /// (a non-empty `name` here overrides its name), and the widget appears in
  /// the accessibility tree at this subtree position rather than its original
  /// kit-tree position. Constraints enforced by `a11y_set_subtree`: `w` must
  /// belong to the same top-level tree as the holder `node`, must not be `node`
  /// itself or an ancestor of `node`, and must not already be attached to a
  /// different holder's subtree. In `a11y_tree` output `widget` is a borrowed
  /// `Node` wrapper (`is_owned()` is `false`, `free()` is a no-op).
  widget : Node?
}

///|
/// Creates an `A11yNode` entry with optional basic fields. Defaults when
/// omitted:
/// - `id` = `0UL` (placeholder — you MUST pass a nonzero `id` unique within
///   the subtree for `a11y_set_subtree` to accept it, or set via struct update);
/// - `parent` = `-1` (top-level entry, direct child of the holder node);
/// - `role` = `@bui.BK_ROLE_GENERIC` (`0`, pass-through container skipped by
///   readers — pass e.g. `@bui.BK_ROLE_BUTTON` or `@bui.BK_ROLE_SLIDER` for real
///   controls);
/// - `name` = `""` (empty accessible name).
///
/// All other fields default to zero/empty: `level = 0`, `flags = 0`, `description
/// = ""`, `value = ""`, bounds `x = y = w = h = 0.0`, numeric `num = min = max =
/// step = 0.0`, and `widget = None`. Customize with the chainable `with_*`
/// methods below or `A11yNode` struct update `{ ..base, field: value }`.
pub fn A11yNode::new(
  id? : UInt64,
  parent? : Int,
  role? : Int,
  name? : String
) -> A11yNode {
  {
    id: id.unwrap_or(0UL),
    parent: parent.unwrap_or(-1),
    role: role.unwrap_or(@bui.BK_ROLE_GENERIC),
    level: 0,
    flags: 0,
    name: name.unwrap_or(""),
    description: "",
    value: "",
    x: 0.0,
    y: 0.0,
    w: 0.0,
    h: 0.0,
    num: 0.0,
    min: 0.0,
    max: 0.0,
    step: 0.0,
    widget: None,
  }
}

///|
/// Returns a copy of this entry with nesting `level` replaced by `level`
/// (all other fields, including `id` and `parent`, unchanged). Use heading
/// levels `1..6` for `@bui.BK_ROLE_HEADING` and depth from `1` for
/// `@bui.BK_ROLE_TREE_ITEM`; `0` means no level. Does not mutate `self`.
pub fn A11yNode::with_level(self : A11yNode, level : Int) -> A11yNode {
  { ..self, level }
}

///|
/// Returns a copy of this entry with `flags` REPLACED (not OR-merged) by
/// `flags` (pass a bitmask of `@bui.BK_A11Y_*` state flag constants combined
/// with `|`). Because this overwrites rather than appends, combine new bits
/// with existing ones explicitly if you want to keep them, e.g.
/// `n.with_flags(n.flags | @bui.BK_A11Y_FOCUSED)`. Does not mutate `self`.
pub fn A11yNode::with_flags(self : A11yNode, flags : Int) -> A11yNode {
  { ..self, flags }
}

///|
/// Returns a copy of this entry with accessible `description` set to the given
/// UTF-8 string (`""` clears it). All other fields unchanged; `self` is not
/// mutated.
pub fn A11yNode::with_description(self : A11yNode, description : String) -> A11yNode {
  { ..self, description }
}

///|
/// Returns a copy of this entry with current value text `value` set (UTF-8
/// string exposed to screen readers as the control's text/value, e.g.
/// `"50%"` or `"alice@example.com"`). All other fields unchanged; `self` is
/// not mutated.
pub fn A11yNode::with_value(self : A11yNode, value : String) -> A11yNode {
  { ..self, value }
}

///|
/// Returns a copy of this entry with bounding rectangle `(x, y, w, h)` set in
/// window pixels (top-left corner `(x, y)`, width `w`, height `h`, all
/// `Double` stored into C `float` fields). Screen readers use these window
/// coordinates to draw focus rings/magnification targets, so convert from
/// node-local coordinates to window space before calling when needed. All
/// other fields unchanged.
pub fn A11yNode::with_rect(
  self : A11yNode,
  x : Double,
  y : Double,
  w : Double,
  h : Double
) -> A11yNode {
  { ..self, x, y, w, h }
}

///|
/// Returns a copy of this entry with numeric value `num` and range/step
/// `(min, max, step)` set (all `Double`, stored directly without clamping or
/// finite-checking here). Intended for entries that also carry the
/// `@bui.BK_A11Y_NUMERIC` flag in `flags` (set it via `with_flags` or
/// `A11yNode::new` + struct update — `with_numeric` does NOT add `BK_A11Y_NUMERIC`
/// to `flags` automatically!). `NaN` min/max denote unbounded range to the
/// native bridge; all other fields unchanged.
pub fn A11yNode::with_numeric(
  self : A11yNode,
  num : Double,
  min : Double,
  max : Double,
  step : Double
) -> A11yNode {
  { ..self, num, min, max, step }
}

///|
/// Returns a copy of this entry with `widget` set to `Some(widget)`, linking
/// this accessibility entry to an existing kit `Node` (e.g. a native kit
/// control embedded at this position in a host-drawn subtree). The role,
/// value, states and actions come from `widget` when present (while a non-empty
/// `name` on this `A11yNode` overrides its name). All other fields unchanged;
/// see `A11yNode.widget` for placement/ancestor/same-tree constraints that
/// `a11y_set_subtree` validates. Does not change `Node` ownership.
pub fn A11yNode::with_widget(self : A11yNode, widget : Node) -> A11yNode {
  { ..self, widget: Some(widget) }
}

///|
/// A screen reader action request (wrapping C `BKA11yRequest`): both the value
/// you pass to `a11y_action` to perform/forward a request programmatically and
/// the decoded request delivered to a subtree holder node on an
/// `EventKind::A11yAction` event (read via `Event::a11y()` -> `A11yRequest?` or
/// `EventRef::RefA11y`). Pure `pub(all)` value struct; build with
/// `A11yRequest::new` or a struct literal.
///
/// ACTION vs STATE constants: `action` takes `@bui.BK_A11Y_*` ACTION codes
/// `0..8` (`BK_A11Y_CLICK = 0`, `BK_A11Y_FOCUS = 1`, `BK_A11Y_SET_VALUE = 2`,
/// `BK_A11Y_INCREMENT = 3`, `BK_A11Y_DECREMENT = 4`, `BK_A11Y_EXPAND = 5`,
/// `BK_A11Y_COLLAPSE = 6`, `BK_A11Y_SCROLL_INTO_VIEW = 7`,
/// `BK_A11Y_CONTEXT_MENU_SHOW = 8`; `BK_A11Y_ACTION_COUNT = 9`). These are small
/// sequential action codes, NOT the `1 << n` state bitmasks that also start
/// with `BK_A11Y_` (do not confuse `BK_A11Y_FOCUS` action `1` with
/// `BK_A11Y_FOCUSABLE` flag `1` or `BK_A11Y_FOCUSED` flag `2`).
///
/// Direction and `id` semantics:
/// - Passing to `a11y_action(ctx, req)`: `req.id` must be an entry `id` from
///   `a11y_tree`'s returned array (the kit tree id, NOT your raw host key from
///   `A11yNode.id` when submitting a subtree — kit rewrites ids for tree
///   entries). `a11y_action` rebuilds the current tree before resolving `id`.
/// - Received via `Event::a11y()` on `EventKind::A11yAction`: kit sends this
///   event on the node holding the subtree when a reader asks for an action on
///   a host subtree entry, and rewrites `req.id` to YOUR original host key
///   (`A11yNode.id` from `a11y_set_subtree`); `req.action` also appears in
///   `Event.a`. Perform the action in your widget state; kit's `a11y_action`
///   call on behalf of the platform bridge reports dispatch success once the
///   event was emitted to you.
pub(all) struct A11yRequest {
  /// Entry identifier (`UInt64`). For `a11y_action(ctx, req)` input: a tree
  /// entry `id` from `a11y_tree`'s returned `Array[A11yNode]` (`0` or unknown
  /// ids are not found -> `a11y_action` returns `false`). On an incoming
  /// `EventKind::A11yAction` event from kit: your host `A11yNode.id` key of the
  /// target subtree entry.
  id : UInt64
  /// Requested action code from `@bui.BK_A11Y_CLICK` (`0`) through
  /// `@bui.BK_A11Y_CONTEXT_MENU_SHOW` (`8`) — sequential action enum values,
  /// NOT `BK_A11Y_*` state flag bits. What kit's built-in widgets do:
  /// `CLICK` runs the control's default action (presses button, toggles
  /// checkable, etc.); `FOCUS` focuses it (and starts text edit for text
  /// inputs); `SET_VALUE` sets text value (see `text`/`num` below);
  /// `INCREMENT`/`DECREMENT` step numeric controls by one step; `EXPAND`/
  /// `COLLAPSE` open or close popups/collapsible nodes; `SCROLL_INTO_VIEW`
  /// scrolls ancestors to reveal bounds; `CONTEXT_MENU_SHOW` opens the
  /// context menu at the control.
  action : Int
  /// Numeric value used for `BK_A11Y_SET_VALUE` on numeric kit widgets by the
  /// C kit when `text` is `None` (C `text == NULL`) and `num` is finite
  /// (`isfinite`) on a widget with `CLS_VALUE` (sliders, numbers, checkboxes,
  /// toggles — radio lacks `CLS_VALUE` so C numeric `SET_VALUE` is unsupported
  /// on radio). `Double`, default `0.0` from `A11yRequest::new`. Also carried
  /// to host subtree handlers for their own use.
  num : Double
  /// Text value for `BK_A11Y_SET_VALUE` (`String?`, default `None` from
  /// `A11yRequest::new` when `text` is omitted). `Some(s)` passes a non-NULL C
  /// string (`Some("")` explicitly sets empty text on text fields and
  /// textareas, and `from_text` on a number/slider field parses the string);
  /// `None` leaves C `text == NULL`, selecting the numeric `num` fallback for
  /// `BK_A11Y_SET_VALUE` on kit widgets with `CLS_VALUE` and finite `num`.
  /// Incoming requests decoded via `Event::a11y()` preserve this distinction:
  /// `None` when C `text` was NULL, `Some(s)` when non-NULL.
  text : String?
}

///|
/// Creates an `A11yRequest` for entry `id` (`UInt64`) and action `action` (one
/// of `@bui.BK_A11Y_CLICK` .. `@bui.BK_A11Y_CONTEXT_MENU_SHOW`). Optional
/// `num` defaults to `0.0` and `text` defaults to `None` (C `text == NULL`,
/// enabling numeric `num` fallback for `BK_A11Y_SET_VALUE` — pass `text=""` as
/// `Some("")` explicitly when you want to clear text). Pass whichever payload
/// the action needs (e.g. `A11yRequest::new(tree_id, @bui.BK_A11Y_CLICK)` for a
/// click, `A11yRequest::new(tree_id, @bui.BK_A11Y_SET_VALUE, num=70.0)` for a
/// numeric slider value, or `A11yRequest::new(tree_id, @bui.BK_A11Y_SET_VALUE,
/// text="hello")` for text input). Values are stored verbatim without
/// validation (unknown action codes or ids simply fail later in `a11y_action`,
/// which returns `false`).
pub fn A11yRequest::new(
  id : UInt64,
  action : Int,
  num? : Double,
  text? : String
) -> A11yRequest {
  { id, action, num: num.unwrap_or(0.0), text }
}

///|
fn a11y_request_of_bui(req : @bui.A11yRequest) -> A11yRequest {
  {
    id: req.get_id(),
    action: req.get_action(),
    num: req.get_num(),
    text: req.get_text_opt(),
  }
}

///|
fn a11y_request_to_bui(req : A11yRequest) -> @bui.A11yRequest {
  let b = @bui.a11y_request_new_strings()
  b.set_id(req.id)
  b.set_action(req.action)
  b.set_num(req.num)
  match req.text {
    Some(t) => b.set_text(t)
    None => ()
  }
  b
}

///|
fn a11y_node_to_bui(n : A11yNode) -> @bui.A11yNode {
  let b = @bui.a11y_node_new_strings()
  b.set_id(n.id)
  b.set_parent(n.parent)
  b.set_role(n.role)
  b.set_level(n.level)
  b.set_flags(n.flags)
  b.set_x(Float::from_double(n.x))
  b.set_y(Float::from_double(n.y))
  b.set_w(Float::from_double(n.w))
  b.set_h(Float::from_double(n.h))
  b.set_num(n.num)
  b.set_min(n.min)
  b.set_max(n.max)
  b.set_step(n.step)
  b.set_name(n.name)
  b.set_description(n.description)
  b.set_value(n.value)
  match n.widget {
    Some(w) => b.set_widget(w.inner)
    None => ()
  }
  b
}

///|
fn a11y_node_of_bui(b : @bui.A11yNode) -> A11yNode {
  let widget = match b.get_widget() {
    Some(w) => Some(node_wrap(w, false))
    None => None
  }
  {
    id: b.get_id(),
    parent: b.get_parent(),
    role: b.get_role(),
    level: b.get_level(),
    flags: b.get_flags(),
    name: b.get_name(),
    description: b.get_description(),
    value: b.get_value(),
    x: b.get_x().to_double(),
    y: b.get_y().to_double(),
    w: b.get_w().to_double(),
    h: b.get_h().to_double(),
    num: b.get_num(),
    min: b.get_min(),
    max: b.get_max(),
    step: b.get_step(),
    widget,
  }
}

///|
/// Attaches a flat accessibility subtree (`nodes`) to `node`, replacing
/// `node`'s own kit children in the accessibility tree (the subtree entries
/// with `parent = -1` appear as children of `node`'s tree position instead of
/// `node`'s regular widget children). Passing an empty array `[]` removes any
/// previously attached subtree from `node` and returns it to describing its
/// own children. Returns `true` on success (or successful removal), or `false`
/// when input is rejected — in which case the PREVIOUS subtree stays attached
/// unchanged (replacement is atomic on validation failure).
///
/// Validation performed by the kit (C `BK_a11y_set_subtree` + validator):
/// - `node` must be non-null and the kit must be built with `a11y` — without
///   the `a11y` build feature this ALWAYS returns `false` (even for `[]`).
/// - `id` of every entry must be NONZERO (`A11yNode::new()` defaults to `0`,
///   so pass `id=` explicitly!) and unique within `nodes`; keep each entry's
///   `id` stable across updates so screen readers see the same logical
///   element and focus/announcements are preserved.
/// - `parent` must be `-1` or the index of an earlier entry in `nodes`
///   (parents strictly before children; siblings listed in reading order).
/// - `role` (`@bui.BK_ROLE_*`), `level` and `flags` (`@bui.BK_A11Y_*` state
///   flags, ability/state pairings) and UTF-8 strings (`name`, `description`,
///   `value`) must be valid. Remember `flags` takes state bitmask values, NOT
///   `BK_A11Y_CLICK` action codes.
/// - Every `widget` (`Some(w)` on entries): `w` must be in the same top-level
///   tree as `node` (`top_of(w) == top_of(node)`), must NOT be `node` itself or
///   an ancestor of `node`, and must not already be claimed by a different
///   node's subtree (`w` cannot appear in two holders' subtrees at once). When
///   replacing a subtree, previous `w->a11y_holder` links are cleared before
///   new ones are set (and linking `w` removes it from its normal kit a11y
///   position into this subtree).
///
/// Ownership/copying: the kit deep-copies the `BKA11yNode` structs and all
/// three strings into C-owned memory before returning — `nodes` and its
/// `String` fields do not need to stay alive after return, and later mutating
/// `nodes` has no effect until you call `a11y_set_subtree` again. `widget`
/// nodes are referenced by C pointer, NOT freed or retained as owned MoonBit
/// handles (links clear when the subtree is removed/replaced or holder freed).
/// On success, if `node` belongs to a context the kit marks its a11y state dirty
/// and requests a redraw/frame via the host (`bk_ctx_request`).
///
/// Typical host loop: when `a11y_wanted(node)` is `true` (and on
/// `EventKind::A11yTree` delivered to the context root), build an
/// `Array[A11yNode]` representing your self-drawn content and call this on the
/// canvas/custom node holding that content. Requests from screen readers for
/// these host entries later arrive as `EventKind::A11yAction` on `node` (read
/// with `Event::a11y()`).
///
/// C: `int BK_a11y_set_subtree(BKNode * node, const BKA11yNode * nodes, int n)`
pub fn a11y_set_subtree(node : Node, nodes : Array[A11yNode]) -> Bool {
  let n = nodes.length()
  if n == 0 {
    let empty : FixedArray[@bui.A11yNode] = []
    return @bui.a11y_set_subtree(node.inner, empty) != 0
  }
  let boxes : Array[@bui.A11yNode] = []
  for i = 0; i < n; i = i + 1 {
    boxes.push(a11y_node_to_bui(nodes[i]))
  }
  let arr : FixedArray[@bui.A11yNode] = FixedArray::make(n, boxes[0])
  for i = 0; i < n; i = i + 1 {
    arr[i] = boxes[i]
  }
  @bui.a11y_set_subtree(node.inner, arr) != 0
}

///|
/// Builds and reads the accessibility tree the kit currently describes for
/// `ctx` — the same tree the native window host serves to screen readers (and
/// the entry point headless hosts and tests use to inspect accessibility).
/// Returns `Some((nodes, focus_id))` normally:
/// - `nodes`: flat pre-order `Array[A11yNode]` in reading order, with the root
///   first (a `BK_ROLE_WINDOW` entry whose `name` is `title` and `parent = -1`),
///   and each child's `parent` equal to its parent's index in `nodes` (or `-1`
///   for the window root). Kit widgets describe themselves; host subtrees
///   attached with `a11y_set_subtree` appear in place of their holder node's
///   children. Entries that carry a `widget` link get that `widget` field as a
///   borrowed `Node` (`is_owned()` is `false`, `free()` is a no-op).
/// - `focus_id`: tree `id` of the currently focused entry (`nodes[i].id` of
///   the focused node, or `0` when nothing is focused). Match it against
///   `nodes[i].id` (which all have `.id` populated, with `FOCUSED` flag on the
///   focused one as well).
///
/// ID convention in the returned tree (important for `a11y_action`): `nodes[i].id`
/// are kit-assigned TREE ids (a kit node's derives from its address; a host
/// subtree entry's mixes your host key with the holder id and top bit set per
/// `a11y.c`), NOT your raw host `A11yNode.id` keys from `a11y_set_subtree`.
/// Pass `nodes[i].id` (not your original host key) in `A11yRequest.id` when
/// calling `a11y_action`. To get back from an `EventKind::A11yAction` callback
/// request to your entry, kit already rewrote `ev.a11y().id` to your host key.
///
/// Side effect — marks context as being read: on the first read of a context
/// (`a->read` false -> true), C `BK_a11y_tree` sets the context's read flag and
/// emits `BK_EV_A11Y_TREE` (`EventKind::A11yTree`) on `ctx`'s root node before
/// building. From then on `a11y_wanted(node)` for nodes in `ctx` returns
/// `true` until context teardown, and hosts should keep subtrees updated
/// while `a11y_wanted` holds. `title` names the root window entry in this tree
/// snapshot. Strings and widget wrappers are copied into fresh MoonBit values
/// so the returned array and its `String` fields stay valid indefinitely
/// (independent of later C tree rebuilds).
///
/// `Option` return: returns `Some((nodes, focus_id))` for every non-null
/// `Context` handle — including `Some(([], 0UL))` when the kit was built
/// WITHOUT the `a11y` feature (`BK_a11y_tree` returns count `0` and focus `0`
/// in that build). Returns `None` only when `ctx` wraps a NULL C `BKContext*`
/// (e.g. an already-freed handle), never for an empty/no-reader tree (calling
/// this function itself creates the read state).
///
/// C: `int BK_a11y_tree(BKContext * ctx, const char * title, const BKA11yNode ** r_nodes, uint64_t * r_focus)`
pub fn a11y_tree(ctx : Context, title : String) -> (Array[A11yNode], UInt64)? {
  match @bui.a11y_tree(ctx.inner, title) {
    Some((nodes, focus)) => {
      let out : Array[A11yNode] = []
      for i = 0; i < nodes.length(); i = i + 1 {
        out.push(a11y_node_of_bui(nodes[i]))
      }
      Some((out, focus))
    }
    None => None
  }
}

///|
/// Performs (or dispatches to its host) a screen-reader action request `req`
/// on a tree entry identified by `req.id`, wrapping `BK_a11y_action`.
///
/// How `req.id` is resolved (`BK_a11y_action` rebuilds this frame's tree nodes
/// first via `build(a, ctx, NULL)` before looking up the id, since the last
/// snapshot's entries may have moved or disappeared):
/// - `req.id` must be the kit-assigned TREE entry `id` (`A11yNode.id`) from a
///   current `a11y_tree(ctx, title)` result — NOT your raw host key passed to
///   `A11yNode::new(id=...)` for a subtree entry (kit hashes/combines host keys
///   with the holder id when building the tree). Pass an up-to-date id from
///   `a11y_tree`; stale or unknown ids return `false`.
/// - If the matched tree entry belongs to the kit's own widgets (or a widget
///   entry), kit performs the action itself (`kit_do`): returns `true` iff the
///   underlying widget operation succeeded — e.g. `CLICK` on a button
///   activates it, `FOCUS` focuses it, `INCREMENT`/`DECREMENT` step a numeric
///   widget that has a step handler, `COLLAPSE` only returns `true` when an
///   owned popup was open and closed (`false` otherwise), `SET_VALUE` sets
///   text when `req.text` is `Some(s)` (on text fields/textareas via set-text
///   or `from_text`) or sets numeric `num` when `req.text` is `None` (C
///   `text == NULL`) on widgets with `CLS_VALUE` and finite `num` (sliders,
///   numbers, checkboxes, toggles — not radio, which lacks `CLS_VALUE`). If
///   performed, kit marks a11y state dirty and requests a redraw
///   (`bk_ctx_request`).
/// - If the matched tree entry is a HOST subtree node (`src.key` set from an
///   `a11y_set_subtree` entry), kit rewrites `q.id` back to your host key
///   (`src.key` = your `A11yNode.id`), emits `BK_EV_A11Y_ACTION`
///   (`EventKind::A11yAction`) on the subtree's holder node (`ev.a` carries
///   `req.action`, `ev.a11y()` decodes the `A11yRequest`), and returns `true`
///   once the event is emitted — NOTE that `true` here means "dispatched to
///   host event handler" (kit sets `done = 1` without knowing what your event
///   handler did), not a return code from your handler. Handle the action and
///   update your subtree/app state inside `EventKind::A11yAction`.
///
/// Returns `false` when: kit built without the `a11y` feature (always `false`
/// in non-a11y builds), `ctx` is null/freed, `req.id` is `0` or not found in
/// the current tree, or kit's own widget action failed/unsupported (such as
/// `SET_VALUE` with `num` on a widget without `CLS_VALUE`, or non-finite
/// `num` when `req.text` is `None`).
///
/// `text` NULL vs string semantics: `a11y_request_to_bui` starts from a fresh
/// `@bui.a11y_request_new_strings()` box whose C `text` pointer is `NULL` and
/// only calls `set_text(t)` when `req.text` is `Some(t)`. So `None` leaves C
/// `text == NULL` and selects the C numeric `num` fallback (`isfinite(q->num)`
/// required), `Some(s)` passes a non-NULL string, and explicit `text=""` passes
/// `Some("")` which clears text on text inputs/textareas (and `from_text` on
/// number/slider fields parses `""`, returning `false` for empty numeric text).
/// Strings are not retained by C past the call. Incoming `Event::a11y()`
/// requests also preserve NULL vs non-NULL via `text : String?` (`None` for
/// C NULL, `Some(s)` for non-NULL, including `Some("")`).
///
/// C: `int BK_a11y_action(BKContext * ctx, const BKA11yRequest * req)`
pub fn a11y_action(ctx : Context, req : A11yRequest) -> Bool {
  @bui.a11y_action(ctx.inner, a11y_request_to_bui(req)) != 0
}
