///|
/// Host service and event callback table installed on a `BKContext` via
/// `BK_context_set_host(ctx, &host)` (or the `context_set_host` wrapper), which copies the
/// struct by value. It supplies render scheduling (`request(data)` asks for a redraw;
/// `schedule(data, ms, timer)` asks for `BK_timer` with `timer` after `ms` milliseconds),
/// cursor shape (`set_cursor` with `BK_CURSOR_*`) and pointer position (`warp(data, x, y)` in
/// window pixels), clipboard UTF-8 access (`clipboard_get` returns a `malloc`-allocated string
/// or `NULL` that the kit releases with `free()`; `clipboard_set` receives text), and widget
/// event delivery (`emit(data, node, kind, ref, a, b)` with `BK_EV_*` kinds and kind-specific
/// `ref` pointers such as `BKA11yRequest *`). `data` is the opaque host context pointer passed
/// to every callback (retrievable via `BK_context_host_data`); all callbacks run on the UI
/// thread and must stay valid while installed, and native `BKWindow` hosts preserve caller-set
/// `emit` while replacing `data` (use `BK_context_set_user` / `BK_context_user` to keep your
/// own binding object pointer).
///
/// C value struct `BKHost` exposed as the GC-managed box `Host`. Scalar and fixed-array fields
/// are read and written through `get_*`/`set_*` accessors; `new()` allocates a zero-initialized
/// box whose memory is reclaimed by the MoonBit GC (there is no manual `free` for these boxes).
///
/// C fields without generated `get_`/`set_` accessors: `data` (raw pointer), `request`
/// (callback function pointer), `set_cursor` (callback function pointer), `warp` (callback
/// function pointer), `clipboard_get` (callback function pointer), `clipboard_set` (callback
/// function pointer), `schedule` (callback function pointer), `emit` (callback function
/// pointer).
///
/// Where fields are strings, callbacks or C pointers, use the dedicated `*Ops`/manual helpers
/// or string setters documented on `Host` and related functions (see `Host` methods in
/// `pkg.generated.mbti`).
#external
pub type Host

///|
extern "c" fn ffi_Host_new() -> Host = "mb_Host_new"

///|
/// Allocates a zero-initialized `Host` box wrapping C `BKHost`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
pub fn Host::new() -> Host {
  ffi_Host_new()
}

///|
/// Payload filled by the kit and passed as a borrowed `const BKRowIcon *` to a `BKRowIconFn`
/// callback registered with `BK_tree_set_row_icon(tree, draw, user)`, letting a host draw its
/// own tree row disclosure triangles and item icons. Fields describe one mark: `item` (borrowed
/// row item), `raster` (target `BuiRaster *`, valid only during the call so draw into it
/// immediately), `part` (`BK_ROW_ICON_DISCLOSURE` or `BK_ROW_ICON_ITEM`), `icon` (the kit icon
/// id that would have been drawn, useful for icon-name lookup), `cx`/`cy` (mark center in tree
/// pixel coordinates), `size` (side of the square the mark fits in), `color` (row ink as
/// straight-alpha RGBA bytes `0..255`) and `selected` (non-zero on the selected row). The kit
/// still draws the row label and keeps layout metrics unchanged; callers never populate
/// `BKRowIcon` themselves, and the tree retains neither `draw` nor `user`, so call
/// `BK_node_clear_marks` before releasing callback owner objects of surviving nodes.
///
/// C value struct `BKRowIcon` exposed as the GC-managed box `RowIcon`. Scalar and fixed-array
/// fields are read and written through `get_*`/`set_*` accessors; `new()` allocates a
/// zero-initialized box whose memory is reclaimed by the MoonBit GC (there is no manual `free`
/// for these boxes).
///
/// C fields without generated `get_`/`set_` accessors: `item` (raw pointer), `raster` (raw
/// pointer), `color` (C char).
///
/// Where fields are strings, callbacks or C pointers, use the dedicated `*Ops`/manual helpers
/// or string setters documented on `RowIcon` and related functions (see `RowIcon` methods in
/// `pkg.generated.mbti`).
#external
pub type RowIcon

///|
extern "c" fn ffi_RowIcon_new() -> RowIcon = "mb_RowIcon_new"

///|
/// Allocates a zero-initialized `RowIcon` box wrapping C `BKRowIcon`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
pub fn RowIcon::new() -> RowIcon {
  ffi_RowIcon_new()
}

///|
#borrow(self)
extern "c" fn ffi_RowIcon_get_part(self : RowIcon) -> Int = "mb_RowIcon_get_part"
///|
#borrow(self)
extern "c" fn ffi_RowIcon_set_part(self : RowIcon, v : Int) -> Unit = "mb_RowIcon_set_part"
///|
/// Returns the value of field `part` of `BKRowIcon`.
///
/// BK_ROW_ICON_*.
pub fn RowIcon::get_part(self : RowIcon) -> Int {
  ffi_RowIcon_get_part(self)
}
///|
///|
/// Sets field `part` of `BKRowIcon` to `v`.
///
/// BK_ROW_ICON_*.
pub fn RowIcon::set_part(self : RowIcon, v : Int) -> Unit {
  ffi_RowIcon_set_part(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_RowIcon_get_icon(self : RowIcon) -> Int = "mb_RowIcon_get_icon"
///|
#borrow(self)
extern "c" fn ffi_RowIcon_set_icon(self : RowIcon, v : Int) -> Unit = "mb_RowIcon_set_icon"
///|
/// Returns the value of field `icon` of `BKRowIcon`.
///
/// The icon id the kit would have drawn.
pub fn RowIcon::get_icon(self : RowIcon) -> Int {
  ffi_RowIcon_get_icon(self)
}
///|
///|
/// Sets field `icon` of `BKRowIcon` to `v`.
///
/// The icon id the kit would have drawn.
pub fn RowIcon::set_icon(self : RowIcon, v : Int) -> Unit {
  ffi_RowIcon_set_icon(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_RowIcon_get_cx(self : RowIcon) -> Float = "mb_RowIcon_get_cx"
///|
#borrow(self)
extern "c" fn ffi_RowIcon_set_cx(self : RowIcon, v : Float) -> Unit = "mb_RowIcon_set_cx"
///|
/// Returns the value of field `cx` of `BKRowIcon`.
///
/// The mark's centre, in the tree's pixels.
pub fn RowIcon::get_cx(self : RowIcon) -> Float {
  ffi_RowIcon_get_cx(self)
}
///|
///|
/// Sets field `cx` of `BKRowIcon` to `v`.
///
/// The mark's centre, in the tree's pixels.
pub fn RowIcon::set_cx(self : RowIcon, v : Float) -> Unit {
  ffi_RowIcon_set_cx(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_RowIcon_get_cy(self : RowIcon) -> Float = "mb_RowIcon_get_cy"
///|
#borrow(self)
extern "c" fn ffi_RowIcon_set_cy(self : RowIcon, v : Float) -> Unit = "mb_RowIcon_set_cy"
///|
/// Returns the value of field `cy` of `BKRowIcon`.
///
/// The mark's centre, in the tree's pixels.
pub fn RowIcon::get_cy(self : RowIcon) -> Float {
  ffi_RowIcon_get_cy(self)
}
///|
///|
/// Sets field `cy` of `BKRowIcon` to `v`.
///
/// The mark's centre, in the tree's pixels.
pub fn RowIcon::set_cy(self : RowIcon, v : Float) -> Unit {
  ffi_RowIcon_set_cy(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_RowIcon_get_size(self : RowIcon) -> Float = "mb_RowIcon_get_size"
///|
#borrow(self)
extern "c" fn ffi_RowIcon_set_size(self : RowIcon, v : Float) -> Unit = "mb_RowIcon_set_size"
///|
/// Returns the value of field `size` of `BKRowIcon`.
///
/// The square the mark fits in.
pub fn RowIcon::get_size(self : RowIcon) -> Float {
  ffi_RowIcon_get_size(self)
}
///|
///|
/// Sets field `size` of `BKRowIcon` to `v`.
///
/// The square the mark fits in.
pub fn RowIcon::set_size(self : RowIcon, v : Float) -> Unit {
  ffi_RowIcon_set_size(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_RowIcon_get_selected(self : RowIcon) -> Int = "mb_RowIcon_get_selected"
///|
#borrow(self)
extern "c" fn ffi_RowIcon_set_selected(self : RowIcon, v : Int) -> Unit = "mb_RowIcon_set_selected"
///|
/// Returns the value of field `selected` of `BKRowIcon`.
///
/// Non-zero on the selected row.
pub fn RowIcon::get_selected(self : RowIcon) -> Int {
  ffi_RowIcon_get_selected(self)
}
///|
///|
/// Sets field `selected` of `BKRowIcon` to `v`.
///
/// Non-zero on the selected row.
pub fn RowIcon::set_selected(self : RowIcon, v : Int) -> Unit {
  ffi_RowIcon_set_selected(self, v)
}

///|
/// Menus. A spec array describes items; nested submenus via `sub`.
///
/// C value struct `BKMenuSpec` exposed as the GC-managed box `MenuSpec`. Scalar and fixed-array
/// fields are read and written through `get_*`/`set_*` accessors; `new()` allocates a
/// zero-initialized box whose memory is reclaimed by the MoonBit GC (there is no manual `free`
/// for these boxes).
///
/// C fields without generated `get_`/`set_` accessors: `text` (C string pointer), `shortcut` (C
/// string pointer), `ref` (raw pointer), `sub` (raw pointer), `data` (raw pointer), `fn`
/// (callback function pointer).
///
/// Where fields are strings, callbacks or C pointers, use the dedicated `*Ops`/manual helpers
/// or string setters documented on `MenuSpec` and related functions (see `MenuSpec` methods in
/// `pkg.generated.mbti`).
#external
pub type MenuSpec

///|
extern "c" fn ffi_MenuSpec_new() -> MenuSpec = "mb_MenuSpec_new"

///|
/// Allocates a zero-initialized `MenuSpec` box wrapping C `BKMenuSpec`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
pub fn MenuSpec::new() -> MenuSpec {
  ffi_MenuSpec_new()
}

///|
#borrow(self)
extern "c" fn ffi_MenuSpec_get_icon(self : MenuSpec) -> Int = "mb_MenuSpec_get_icon"
///|
#borrow(self)
extern "c" fn ffi_MenuSpec_set_icon(self : MenuSpec, v : Int) -> Unit = "mb_MenuSpec_set_icon"
///|
/// Returns the value of field `icon` of `BKMenuSpec`.
pub fn MenuSpec::get_icon(self : MenuSpec) -> Int {
  ffi_MenuSpec_get_icon(self)
}
///|
///|
/// Sets field `icon` of `BKMenuSpec` to `v`.
pub fn MenuSpec::set_icon(self : MenuSpec, v : Int) -> Unit {
  ffi_MenuSpec_set_icon(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_MenuSpec_get_checked(self : MenuSpec) -> Int = "mb_MenuSpec_get_checked"
///|
#borrow(self)
extern "c" fn ffi_MenuSpec_set_checked(self : MenuSpec, v : Int) -> Unit = "mb_MenuSpec_set_checked"
///|
/// Returns the value of field `checked` of `BKMenuSpec`.
///
/// -1 none, 0/1 checkbox.
pub fn MenuSpec::get_checked(self : MenuSpec) -> Int {
  ffi_MenuSpec_get_checked(self)
}
///|
///|
/// Sets field `checked` of `BKMenuSpec` to `v`.
///
/// -1 none, 0/1 checkbox.
pub fn MenuSpec::set_checked(self : MenuSpec, v : Int) -> Unit {
  ffi_MenuSpec_set_checked(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_MenuSpec_get_enabled(self : MenuSpec) -> Int = "mb_MenuSpec_get_enabled"
///|
#borrow(self)
extern "c" fn ffi_MenuSpec_set_enabled(self : MenuSpec, v : Int) -> Unit = "mb_MenuSpec_set_enabled"
///|
/// Returns the value of field `enabled` of `BKMenuSpec`.
pub fn MenuSpec::get_enabled(self : MenuSpec) -> Int {
  ffi_MenuSpec_get_enabled(self)
}
///|
///|
/// Sets field `enabled` of `BKMenuSpec` to `v`.
pub fn MenuSpec::set_enabled(self : MenuSpec, v : Int) -> Unit {
  ffi_MenuSpec_set_enabled(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_MenuSpec_get_nsub(self : MenuSpec) -> Int = "mb_MenuSpec_get_nsub"
///|
#borrow(self)
extern "c" fn ffi_MenuSpec_set_nsub(self : MenuSpec, v : Int) -> Unit = "mb_MenuSpec_set_nsub"
///|
/// Returns the value of field `nsub` of `BKMenuSpec`.
pub fn MenuSpec::get_nsub(self : MenuSpec) -> Int {
  ffi_MenuSpec_get_nsub(self)
}
///|
///|
/// Sets field `nsub` of `BKMenuSpec` to `v`.
pub fn MenuSpec::set_nsub(self : MenuSpec, v : Int) -> Unit {
  ffi_MenuSpec_set_nsub(self, v)
}

///|
/// Header-only image metadata struct filled by `BK_image_probe(data, len, &info)` and
/// `BK_image_probe_file(path, &info)` without decoding pixels; both return non-zero on success
/// and write the struct themselves (callers only supply the output storage, never populate
/// fields via setters). Fields are `format` (`BK_IMAGE_*`, `BK_IMAGE_NONE` when unrecognized),
/// intrinsic `width` and `height` in pixels after file/EXIF orientation, `frames` (frame count,
/// clamped to at least 1 for stills) and `flags` (`BK_IMAGE_INFO_*` bitmask). For vector images
/// (`BK_IMAGE_INFO_VECTOR`) `width`/`height` may carry viewBox ratio dimensions or fallback
/// object dimensions rather than natural CSS dimensions when `BK_IMAGE_INFO_NO_WIDTH`,
/// `BK_IMAGE_INFO_NO_HEIGHT` or `BK_IMAGE_INFO_NO_RATIO` is set.
///
/// C value struct `BKImageInfo` exposed as the GC-managed box `ImageInfo`. Scalar and
/// fixed-array fields are read and written through `get_*`/`set_*` accessors; `new()` allocates
/// a zero-initialized box whose memory is reclaimed by the MoonBit GC (there is no manual
/// `free` for these boxes).
#external
pub type ImageInfo

///|
extern "c" fn ffi_ImageInfo_new() -> ImageInfo = "mb_ImageInfo_new"

///|
/// Allocates a zero-initialized `ImageInfo` box wrapping C `BKImageInfo`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
pub fn ImageInfo::new() -> ImageInfo {
  ffi_ImageInfo_new()
}

///|
#borrow(self)
extern "c" fn ffi_ImageInfo_get_format(self : ImageInfo) -> Int = "mb_ImageInfo_get_format"
///|
#borrow(self)
extern "c" fn ffi_ImageInfo_set_format(self : ImageInfo, v : Int) -> Unit = "mb_ImageInfo_set_format"
///|
/// Returns the value of field `format` of `BKImageInfo`.
///
/// BK_IMAGE_*.
pub fn ImageInfo::get_format(self : ImageInfo) -> Int {
  ffi_ImageInfo_get_format(self)
}
///|
///|
/// Sets field `format` of `BKImageInfo` to `v`.
///
/// BK_IMAGE_*.
pub fn ImageInfo::set_format(self : ImageInfo, v : Int) -> Unit {
  ffi_ImageInfo_set_format(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_ImageInfo_get_width(self : ImageInfo) -> Int = "mb_ImageInfo_get_width"
///|
#borrow(self)
extern "c" fn ffi_ImageInfo_set_width(self : ImageInfo, v : Int) -> Unit = "mb_ImageInfo_set_width"
///|
/// Returns the value of field `width` of `BKImageInfo`.
pub fn ImageInfo::get_width(self : ImageInfo) -> Int {
  ffi_ImageInfo_get_width(self)
}
///|
///|
/// Sets field `width` of `BKImageInfo` to `v`.
pub fn ImageInfo::set_width(self : ImageInfo, v : Int) -> Unit {
  ffi_ImageInfo_set_width(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_ImageInfo_get_height(self : ImageInfo) -> Int = "mb_ImageInfo_get_height"
///|
#borrow(self)
extern "c" fn ffi_ImageInfo_set_height(self : ImageInfo, v : Int) -> Unit = "mb_ImageInfo_set_height"
///|
/// Returns the value of field `height` of `BKImageInfo`.
pub fn ImageInfo::get_height(self : ImageInfo) -> Int {
  ffi_ImageInfo_get_height(self)
}
///|
///|
/// Sets field `height` of `BKImageInfo` to `v`.
pub fn ImageInfo::set_height(self : ImageInfo, v : Int) -> Unit {
  ffi_ImageInfo_set_height(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_ImageInfo_get_frames(self : ImageInfo) -> Int = "mb_ImageInfo_get_frames"
///|
#borrow(self)
extern "c" fn ffi_ImageInfo_set_frames(self : ImageInfo, v : Int) -> Unit = "mb_ImageInfo_set_frames"
///|
/// Returns the value of field `frames` of `BKImageInfo`.
pub fn ImageInfo::get_frames(self : ImageInfo) -> Int {
  ffi_ImageInfo_get_frames(self)
}
///|
///|
/// Sets field `frames` of `BKImageInfo` to `v`.
pub fn ImageInfo::set_frames(self : ImageInfo, v : Int) -> Unit {
  ffi_ImageInfo_set_frames(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_ImageInfo_get_flags(self : ImageInfo) -> Int = "mb_ImageInfo_get_flags"
///|
#borrow(self)
extern "c" fn ffi_ImageInfo_set_flags(self : ImageInfo, v : Int) -> Unit = "mb_ImageInfo_set_flags"
///|
/// Returns the value of field `flags` of `BKImageInfo`.
///
/// BK_IMAGE_INFO_*.
pub fn ImageInfo::get_flags(self : ImageInfo) -> Int {
  ffi_ImageInfo_get_flags(self)
}
///|
///|
/// Sets field `flags` of `BKImageInfo` to `v`.
///
/// BK_IMAGE_INFO_*.
pub fn ImageInfo::set_flags(self : ImageInfo, v : Int) -> Unit {
  ffi_ImageInfo_set_flags(self, v)
}

///|
/// The shared cache and loader. Sources (file paths) decode on a few worker threads at the size
/// they are drawn, visible first; results arrive on the UI thread (the window loop wakes for
/// them) and redraw only where they show.
///
/// C value struct `BKImageStats` exposed as the GC-managed box `ImageStats`. Scalar and
/// fixed-array fields are read and written through `get_*`/`set_*` accessors; `new()` allocates
/// a zero-initialized box whose memory is reclaimed by the MoonBit GC (there is no manual
/// `free` for these boxes).
#external
pub type ImageStats

///|
extern "c" fn ffi_ImageStats_new() -> ImageStats = "mb_ImageStats_new"

///|
/// Allocates a zero-initialized `ImageStats` box wrapping C `BKImageStats`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
pub fn ImageStats::new() -> ImageStats {
  ffi_ImageStats_new()
}

///|
#borrow(self)
extern "c" fn ffi_ImageStats_get_bytes(self : ImageStats) -> UInt64 = "mb_ImageStats_get_bytes"
///|
#borrow(self)
extern "c" fn ffi_ImageStats_set_bytes(self : ImageStats, v : UInt64) -> Unit = "mb_ImageStats_set_bytes"
///|
/// Returns the value of field `bytes` of `BKImageStats`.
///
/// Decoded pixels held / the budget.
///
/// C field type: `size_t`.
pub fn ImageStats::get_bytes(self : ImageStats) -> UInt64 {
  ffi_ImageStats_get_bytes(self)
}
///|
///|
/// Sets field `bytes` of `BKImageStats` to `v`.
///
/// Decoded pixels held / the budget.
///
/// C field type: `size_t`.
pub fn ImageStats::set_bytes(self : ImageStats, v : UInt64) -> Unit {
  ffi_ImageStats_set_bytes(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_ImageStats_get_budget(self : ImageStats) -> UInt64 = "mb_ImageStats_get_budget"
///|
#borrow(self)
extern "c" fn ffi_ImageStats_set_budget(self : ImageStats, v : UInt64) -> Unit = "mb_ImageStats_set_budget"
///|
/// Returns the value of field `budget` of `BKImageStats`.
///
/// Decoded pixels held / the budget.
///
/// C field type: `size_t`.
pub fn ImageStats::get_budget(self : ImageStats) -> UInt64 {
  ffi_ImageStats_get_budget(self)
}
///|
///|
/// Sets field `budget` of `BKImageStats` to `v`.
///
/// Decoded pixels held / the budget.
///
/// C field type: `size_t`.
pub fn ImageStats::set_budget(self : ImageStats, v : UInt64) -> Unit {
  ffi_ImageStats_set_budget(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_ImageStats_get_entries(self : ImageStats) -> Int = "mb_ImageStats_get_entries"
///|
#borrow(self)
extern "c" fn ffi_ImageStats_set_entries(self : ImageStats, v : Int) -> Unit = "mb_ImageStats_set_entries"
///|
/// Returns the value of field `entries` of `BKImageStats`.
///
/// Cached entries, decodes queued or running.
pub fn ImageStats::get_entries(self : ImageStats) -> Int {
  ffi_ImageStats_get_entries(self)
}
///|
///|
/// Sets field `entries` of `BKImageStats` to `v`.
///
/// Cached entries, decodes queued or running.
pub fn ImageStats::set_entries(self : ImageStats, v : Int) -> Unit {
  ffi_ImageStats_set_entries(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_ImageStats_get_pending(self : ImageStats) -> Int = "mb_ImageStats_get_pending"
///|
#borrow(self)
extern "c" fn ffi_ImageStats_set_pending(self : ImageStats, v : Int) -> Unit = "mb_ImageStats_set_pending"
///|
/// Returns the value of field `pending` of `BKImageStats`.
///
/// Cached entries, decodes queued or running.
pub fn ImageStats::get_pending(self : ImageStats) -> Int {
  ffi_ImageStats_get_pending(self)
}
///|
///|
/// Sets field `pending` of `BKImageStats` to `v`.
///
/// Cached entries, decodes queued or running.
pub fn ImageStats::set_pending(self : ImageStats, v : Int) -> Unit {
  ffi_ImageStats_set_pending(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_ImageStats_get_decoded(self : ImageStats) -> Int = "mb_ImageStats_get_decoded"
///|
#borrow(self)
extern "c" fn ffi_ImageStats_set_decoded(self : ImageStats, v : Int) -> Unit = "mb_ImageStats_set_decoded"
///|
/// Returns the value of field `decoded` of `BKImageStats`.
///
/// Since start (or BK_image_exit).
pub fn ImageStats::get_decoded(self : ImageStats) -> Int {
  ffi_ImageStats_get_decoded(self)
}
///|
///|
/// Sets field `decoded` of `BKImageStats` to `v`.
///
/// Since start (or BK_image_exit).
pub fn ImageStats::set_decoded(self : ImageStats, v : Int) -> Unit {
  ffi_ImageStats_set_decoded(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_ImageStats_get_failed(self : ImageStats) -> Int = "mb_ImageStats_get_failed"
///|
#borrow(self)
extern "c" fn ffi_ImageStats_set_failed(self : ImageStats, v : Int) -> Unit = "mb_ImageStats_set_failed"
///|
/// Returns the value of field `failed` of `BKImageStats`.
///
/// Since start (or BK_image_exit).
pub fn ImageStats::get_failed(self : ImageStats) -> Int {
  ffi_ImageStats_get_failed(self)
}
///|
///|
/// Sets field `failed` of `BKImageStats` to `v`.
///
/// Since start (or BK_image_exit).
pub fn ImageStats::set_failed(self : ImageStats, v : Int) -> Unit {
  ffi_ImageStats_set_failed(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_ImageStats_get_cancelled(self : ImageStats) -> Int = "mb_ImageStats_get_cancelled"
///|
#borrow(self)
extern "c" fn ffi_ImageStats_set_cancelled(self : ImageStats, v : Int) -> Unit = "mb_ImageStats_set_cancelled"
///|
/// Returns the value of field `cancelled` of `BKImageStats`.
///
/// Since start (or BK_image_exit).
pub fn ImageStats::get_cancelled(self : ImageStats) -> Int {
  ffi_ImageStats_get_cancelled(self)
}
///|
///|
/// Sets field `cancelled` of `BKImageStats` to `v`.
///
/// Since start (or BK_image_exit).
pub fn ImageStats::set_cancelled(self : ImageStats, v : Int) -> Unit {
  ffi_ImageStats_set_cancelled(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_ImageStats_get_evicted(self : ImageStats) -> Int = "mb_ImageStats_get_evicted"
///|
#borrow(self)
extern "c" fn ffi_ImageStats_set_evicted(self : ImageStats, v : Int) -> Unit = "mb_ImageStats_set_evicted"
///|
/// Returns the value of field `evicted` of `BKImageStats`.
///
/// Since start (or BK_image_exit).
pub fn ImageStats::get_evicted(self : ImageStats) -> Int {
  ffi_ImageStats_get_evicted(self)
}
///|
///|
/// Sets field `evicted` of `BKImageStats` to `v`.
///
/// Since start (or BK_image_exit).
pub fn ImageStats::set_evicted(self : ImageStats, v : Int) -> Unit {
  ffi_ImageStats_set_evicted(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_ImageStats_get_decode_ms(self : ImageStats) -> Double = "mb_ImageStats_get_decode_ms"
///|
#borrow(self)
extern "c" fn ffi_ImageStats_set_decode_ms(self : ImageStats, v : Double) -> Unit = "mb_ImageStats_set_decode_ms"
///|
/// Returns the value of field `decode_ms` of `BKImageStats`.
///
/// Time the workers spent decoding, since the process started.
pub fn ImageStats::get_decode_ms(self : ImageStats) -> Double {
  ffi_ImageStats_get_decode_ms(self)
}
///|
///|
/// Sets field `decode_ms` of `BKImageStats` to `v`.
///
/// Time the workers spent decoding, since the process started.
pub fn ImageStats::set_decode_ms(self : ImageStats, v : Double) -> Unit {
  ffi_ImageStats_set_decode_ms(self, v)
}

///|
/// BK_ITEM_SHADOW: CSS `box-shadow` (an outer one). 8 coords: the shadow's box x0 y0 x1 y1
/// (offset and spread already applied), then the box that casts it, x0 y0 x1 y1 (the shadow is
/// drawn only outside it). `radius`: the shadow box's corner radius; `size`: the casting box's;
/// `width`: the blur's Gaussian sigma (0: a hard edge); `fill`: the colour.
///
/// C value struct `BKCanvasItem` exposed as the GC-managed box `CanvasItem`. Scalar and
/// fixed-array fields are read and written through `get_*`/`set_*` accessors; `new()` allocates
/// a zero-initialized box whose memory is reclaimed by the MoonBit GC (there is no manual
/// `free` for these boxes).
///
/// C fields without generated `get_`/`set_` accessors: `coords` (raw pointer), `text` (C string
/// pointer), `rgba` (C string pointer), `family` (C string pointer), `imbuf` (raw pointer),
/// `src` (C string pointer), `video` (raw pointer), `effect_floats` (raw pointer).
///
/// Where fields are strings, callbacks or C pointers, use the dedicated `*Ops`/manual helpers
/// or string setters documented on `CanvasItem` and related functions (see `CanvasItem` methods
/// in `pkg.generated.mbti`).
#external
pub type CanvasItem

///|
extern "c" fn ffi_CanvasItem_new() -> CanvasItem = "mb_CanvasItem_new"

///|
/// Allocates a zero-initialized `CanvasItem` box wrapping C `BKCanvasItem`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
pub fn CanvasItem::new() -> CanvasItem {
  ffi_CanvasItem_new()
}

///|
#borrow(self)
extern "c" fn ffi_CanvasItem_get_id(self : CanvasItem) -> Int = "mb_CanvasItem_get_id"
///|
#borrow(self)
extern "c" fn ffi_CanvasItem_set_id(self : CanvasItem, v : Int) -> Unit = "mb_CanvasItem_set_id"
///|
/// Returns the value of field `id` of `BKCanvasItem`.
pub fn CanvasItem::get_id(self : CanvasItem) -> Int {
  ffi_CanvasItem_get_id(self)
}
///|
///|
/// Sets field `id` of `BKCanvasItem` to `v`.
pub fn CanvasItem::set_id(self : CanvasItem, v : Int) -> Unit {
  ffi_CanvasItem_set_id(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CanvasItem_get_type(self : CanvasItem) -> Int = "mb_CanvasItem_get_type"
///|
#borrow(self)
extern "c" fn ffi_CanvasItem_set_type(self : CanvasItem, v : Int) -> Unit = "mb_CanvasItem_set_type"
///|
/// Returns the value of field `type` of `BKCanvasItem`.
pub fn CanvasItem::get_type(self : CanvasItem) -> Int {
  ffi_CanvasItem_get_type(self)
}
///|
///|
/// Sets field `type` of `BKCanvasItem` to `v`.
pub fn CanvasItem::set_type(self : CanvasItem, v : Int) -> Unit {
  ffi_CanvasItem_set_type(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CanvasItem_get_ncoords(self : CanvasItem) -> Int = "mb_CanvasItem_get_ncoords"
///|
#borrow(self)
extern "c" fn ffi_CanvasItem_set_ncoords(self : CanvasItem, v : Int) -> Unit = "mb_CanvasItem_set_ncoords"
///|
/// Returns the value of field `ncoords` of `BKCanvasItem`.
pub fn CanvasItem::get_ncoords(self : CanvasItem) -> Int {
  ffi_CanvasItem_get_ncoords(self)
}
///|
///|
/// Sets field `ncoords` of `BKCanvasItem` to `v`.
pub fn CanvasItem::set_ncoords(self : CanvasItem, v : Int) -> Unit {
  ffi_CanvasItem_set_ncoords(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CanvasItem_get_fill(self : CanvasItem, i : Int) -> Float = "mb_CanvasItem_get_fill"
///|
#borrow(self)
extern "c" fn ffi_CanvasItem_set_fill(self : CanvasItem, i : Int, v : Float) -> Unit = "mb_CanvasItem_set_fill"
///|
/// Reads element `i` of array field `fill` (length 4) of `BKCanvasItem`; out-of-range `i`
/// returns zero.
///
/// Alpha 0 = none.
pub fn CanvasItem::get_fill(self : CanvasItem, i : Int) -> Float {
  ffi_CanvasItem_get_fill(self, i)
}
///|
///|
/// Sets element `i` of array field `fill` (length 4) of `BKCanvasItem`; out-of-range `i` is
/// ignored.
///
/// Alpha 0 = none.
pub fn CanvasItem::set_fill(self : CanvasItem, i : Int, v : Float) -> Unit {
  ffi_CanvasItem_set_fill(self, i, v)
}

///|
#borrow(self)
extern "c" fn ffi_CanvasItem_get_outline(self : CanvasItem, i : Int) -> Float = "mb_CanvasItem_get_outline"
///|
#borrow(self)
extern "c" fn ffi_CanvasItem_set_outline(self : CanvasItem, i : Int, v : Float) -> Unit = "mb_CanvasItem_set_outline"
///|
/// Reads element `i` of array field `outline` (length 4) of `BKCanvasItem`; out-of-range `i`
/// returns zero.
///
/// Alpha 0 = none.
pub fn CanvasItem::get_outline(self : CanvasItem, i : Int) -> Float {
  ffi_CanvasItem_get_outline(self, i)
}
///|
///|
/// Sets element `i` of array field `outline` (length 4) of `BKCanvasItem`; out-of-range `i` is
/// ignored.
///
/// Alpha 0 = none.
pub fn CanvasItem::set_outline(self : CanvasItem, i : Int, v : Float) -> Unit {
  ffi_CanvasItem_set_outline(self, i, v)
}

///|
#borrow(self)
extern "c" fn ffi_CanvasItem_get_width(self : CanvasItem) -> Float = "mb_CanvasItem_get_width"
///|
#borrow(self)
extern "c" fn ffi_CanvasItem_set_width(self : CanvasItem, v : Float) -> Unit = "mb_CanvasItem_set_width"
///|
/// Returns the value of field `width` of `BKCanvasItem`.
///
/// Line width, corner radius, text size (0 = UI).
pub fn CanvasItem::get_width(self : CanvasItem) -> Float {
  ffi_CanvasItem_get_width(self)
}
///|
///|
/// Sets field `width` of `BKCanvasItem` to `v`.
///
/// Line width, corner radius, text size (0 = UI).
pub fn CanvasItem::set_width(self : CanvasItem, v : Float) -> Unit {
  ffi_CanvasItem_set_width(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CanvasItem_get_radius(self : CanvasItem) -> Float = "mb_CanvasItem_get_radius"
///|
#borrow(self)
extern "c" fn ffi_CanvasItem_set_radius(self : CanvasItem, v : Float) -> Unit = "mb_CanvasItem_set_radius"
///|
/// Returns the value of field `radius` of `BKCanvasItem`.
///
/// Line width, corner radius, text size (0 = UI).
pub fn CanvasItem::get_radius(self : CanvasItem) -> Float {
  ffi_CanvasItem_get_radius(self)
}
///|
///|
/// Sets field `radius` of `BKCanvasItem` to `v`.
///
/// Line width, corner radius, text size (0 = UI).
pub fn CanvasItem::set_radius(self : CanvasItem, v : Float) -> Unit {
  ffi_CanvasItem_set_radius(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CanvasItem_get_size(self : CanvasItem) -> Float = "mb_CanvasItem_get_size"
///|
#borrow(self)
extern "c" fn ffi_CanvasItem_set_size(self : CanvasItem, v : Float) -> Unit = "mb_CanvasItem_set_size"
///|
/// Returns the value of field `size` of `BKCanvasItem`.
///
/// Line width, corner radius, text size (0 = UI).
pub fn CanvasItem::get_size(self : CanvasItem) -> Float {
  ffi_CanvasItem_get_size(self)
}
///|
///|
/// Sets field `size` of `BKCanvasItem` to `v`.
///
/// Line width, corner radius, text size (0 = UI).
pub fn CanvasItem::set_size(self : CanvasItem, v : Float) -> Unit {
  ffi_CanvasItem_set_size(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CanvasItem_get_start(self : CanvasItem) -> Float = "mb_CanvasItem_get_start"
///|
#borrow(self)
extern "c" fn ffi_CanvasItem_set_start(self : CanvasItem, v : Float) -> Unit = "mb_CanvasItem_set_start"
///|
/// Returns the value of field `start` of `BKCanvasItem`.
///
/// Arcs, degrees.
pub fn CanvasItem::get_start(self : CanvasItem) -> Float {
  ffi_CanvasItem_get_start(self)
}
///|
///|
/// Sets field `start` of `BKCanvasItem` to `v`.
///
/// Arcs, degrees.
pub fn CanvasItem::set_start(self : CanvasItem, v : Float) -> Unit {
  ffi_CanvasItem_set_start(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CanvasItem_get_extent(self : CanvasItem) -> Float = "mb_CanvasItem_get_extent"
///|
#borrow(self)
extern "c" fn ffi_CanvasItem_set_extent(self : CanvasItem, v : Float) -> Unit = "mb_CanvasItem_set_extent"
///|
/// Returns the value of field `extent` of `BKCanvasItem`.
///
/// Arcs, degrees.
pub fn CanvasItem::get_extent(self : CanvasItem) -> Float {
  ffi_CanvasItem_get_extent(self)
}
///|
///|
/// Sets field `extent` of `BKCanvasItem` to `v`.
///
/// Arcs, degrees.
pub fn CanvasItem::set_extent(self : CanvasItem, v : Float) -> Unit {
  ffi_CanvasItem_set_extent(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CanvasItem_get_anchor(self : CanvasItem) -> Int = "mb_CanvasItem_get_anchor"
///|
#borrow(self)
extern "c" fn ffi_CanvasItem_set_anchor(self : CanvasItem, v : Int) -> Unit = "mb_CanvasItem_set_anchor"
///|
/// Returns the value of field `anchor` of `BKCanvasItem`.
///
/// BK_ANCHOR_* bits, 0 = center.
pub fn CanvasItem::get_anchor(self : CanvasItem) -> Int {
  ffi_CanvasItem_get_anchor(self)
}
///|
///|
/// Sets field `anchor` of `BKCanvasItem` to `v`.
///
/// BK_ANCHOR_* bits, 0 = center.
pub fn CanvasItem::set_anchor(self : CanvasItem, v : Int) -> Unit {
  ffi_CanvasItem_set_anchor(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CanvasItem_get_iw(self : CanvasItem) -> Int = "mb_CanvasItem_get_iw"
///|
#borrow(self)
extern "c" fn ffi_CanvasItem_set_iw(self : CanvasItem, v : Int) -> Unit = "mb_CanvasItem_set_iw"
///|
/// Returns the value of field `iw` of `BKCanvasItem`.
pub fn CanvasItem::get_iw(self : CanvasItem) -> Int {
  ffi_CanvasItem_get_iw(self)
}
///|
///|
/// Sets field `iw` of `BKCanvasItem` to `v`.
pub fn CanvasItem::set_iw(self : CanvasItem, v : Int) -> Unit {
  ffi_CanvasItem_set_iw(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CanvasItem_get_ih(self : CanvasItem) -> Int = "mb_CanvasItem_get_ih"
///|
#borrow(self)
extern "c" fn ffi_CanvasItem_set_ih(self : CanvasItem, v : Int) -> Unit = "mb_CanvasItem_set_ih"
///|
/// Returns the value of field `ih` of `BKCanvasItem`.
pub fn CanvasItem::get_ih(self : CanvasItem) -> Int {
  ffi_CanvasItem_get_ih(self)
}
///|
///|
/// Sets field `ih` of `BKCanvasItem` to `v`.
pub fn CanvasItem::set_ih(self : CanvasItem, v : Int) -> Unit {
  ffi_CanvasItem_set_ih(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CanvasItem_get_hidden(self : CanvasItem) -> Int = "mb_CanvasItem_get_hidden"
///|
#borrow(self)
extern "c" fn ffi_CanvasItem_set_hidden(self : CanvasItem, v : Int) -> Unit = "mb_CanvasItem_set_hidden"
///|
/// Returns the value of field `hidden` of `BKCanvasItem`.
pub fn CanvasItem::get_hidden(self : CanvasItem) -> Int {
  ffi_CanvasItem_get_hidden(self)
}
///|
///|
/// Sets field `hidden` of `BKCanvasItem` to `v`.
pub fn CanvasItem::set_hidden(self : CanvasItem, v : Int) -> Unit {
  ffi_CanvasItem_set_hidden(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CanvasItem_get_text_flags(self : CanvasItem) -> Int = "mb_CanvasItem_get_text_flags"
///|
#borrow(self)
extern "c" fn ffi_CanvasItem_set_text_flags(self : CanvasItem, v : Int) -> Unit = "mb_CanvasItem_set_text_flags"
///|
/// Returns the value of field `text_flags` of `BKCanvasItem`.
///
/// BUI_FONT_BOLD | ITALIC | UNDERLINE.
pub fn CanvasItem::get_text_flags(self : CanvasItem) -> Int {
  ffi_CanvasItem_get_text_flags(self)
}
///|
///|
/// Sets field `text_flags` of `BKCanvasItem` to `v`.
///
/// BUI_FONT_BOLD | ITALIC | UNDERLINE.
pub fn CanvasItem::set_text_flags(self : CanvasItem, v : Int) -> Unit {
  ffi_CanvasItem_set_text_flags(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CanvasItem_get_clip_on(self : CanvasItem) -> Int = "mb_CanvasItem_get_clip_on"
///|
#borrow(self)
extern "c" fn ffi_CanvasItem_set_clip_on(self : CanvasItem, v : Int) -> Unit = "mb_CanvasItem_set_clip_on"
///|
/// Returns the value of field `clip_on` of `BKCanvasItem`.
///
/// Clip the item to `clip` (x, y, w, h in canvas space).
pub fn CanvasItem::get_clip_on(self : CanvasItem) -> Int {
  ffi_CanvasItem_get_clip_on(self)
}
///|
///|
/// Sets field `clip_on` of `BKCanvasItem` to `v`.
///
/// Clip the item to `clip` (x, y, w, h in canvas space).
pub fn CanvasItem::set_clip_on(self : CanvasItem, v : Int) -> Unit {
  ffi_CanvasItem_set_clip_on(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CanvasItem_get_clip(self : CanvasItem, i : Int) -> Float = "mb_CanvasItem_get_clip"
///|
#borrow(self)
extern "c" fn ffi_CanvasItem_set_clip(self : CanvasItem, i : Int, v : Float) -> Unit = "mb_CanvasItem_set_clip"
///|
/// Reads element `i` of array field `clip` (length 4) of `BKCanvasItem`; out-of-range `i`
/// returns zero.
pub fn CanvasItem::get_clip(self : CanvasItem, i : Int) -> Float {
  ffi_CanvasItem_get_clip(self, i)
}
///|
///|
/// Sets element `i` of array field `clip` (length 4) of `BKCanvasItem`; out-of-range `i` is
/// ignored.
pub fn CanvasItem::set_clip(self : CanvasItem, i : Int, v : Float) -> Unit {
  ffi_CanvasItem_set_clip(self, i, v)
}

///|
#borrow(self)
extern "c" fn ffi_CanvasItem_get_fit(self : CanvasItem) -> Int = "mb_CanvasItem_get_fit"
///|
#borrow(self)
extern "c" fn ffi_CanvasItem_set_fit(self : CanvasItem, v : Int) -> Unit = "mb_CanvasItem_set_fit"
///|
/// Returns the value of field `fit` of `BKCanvasItem`.
///
/// BK_FIT_*.
pub fn CanvasItem::get_fit(self : CanvasItem) -> Int {
  ffi_CanvasItem_get_fit(self)
}
///|
///|
/// Sets field `fit` of `BKCanvasItem` to `v`.
///
/// BK_FIT_*.
pub fn CanvasItem::set_fit(self : CanvasItem, v : Int) -> Unit {
  ffi_CanvasItem_set_fit(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CanvasItem_get_frame(self : CanvasItem) -> Int = "mb_CanvasItem_get_frame"
///|
#borrow(self)
extern "c" fn ffi_CanvasItem_set_frame(self : CanvasItem, v : Int) -> Unit = "mb_CanvasItem_set_frame"
///|
/// Returns the value of field `frame` of `BKCanvasItem`.
///
/// Animated src: 0 plays (each frame for its delay, looping as the file.
pub fn CanvasItem::get_frame(self : CanvasItem) -> Int {
  ffi_CanvasItem_get_frame(self)
}
///|
///|
/// Sets field `frame` of `BKCanvasItem` to `v`.
///
/// Animated src: 0 plays (each frame for its delay, looping as the file.
pub fn CanvasItem::set_frame(self : CanvasItem, v : Int) -> Unit {
  ffi_CanvasItem_set_frame(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CanvasItem_get_no_hit(self : CanvasItem) -> Int = "mb_CanvasItem_get_no_hit"
///|
#borrow(self)
extern "c" fn ffi_CanvasItem_set_no_hit(self : CanvasItem, v : Int) -> Unit = "mb_CanvasItem_set_no_hit"
///|
/// Returns the value of field `no_hit` of `BKCanvasItem`.
///
/// A canvas with `hititems` lets the pointer through this item.
pub fn CanvasItem::get_no_hit(self : CanvasItem) -> Int {
  ffi_CanvasItem_get_no_hit(self)
}
///|
///|
/// Sets field `no_hit` of `BKCanvasItem` to `v`.
///
/// A canvas with `hititems` lets the pointer through this item.
pub fn CanvasItem::set_no_hit(self : CanvasItem, v : Int) -> Unit {
  ffi_CanvasItem_set_no_hit(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CanvasItem_get_effect(self : CanvasItem) -> Int = "mb_CanvasItem_get_effect"
///|
#borrow(self)
extern "c" fn ffi_CanvasItem_set_effect(self : CanvasItem, v : Int) -> Unit = "mb_CanvasItem_set_effect"
///|
/// Returns the value of field `effect` of `BKCanvasItem`.
pub fn CanvasItem::get_effect(self : CanvasItem) -> Int {
  ffi_CanvasItem_get_effect(self)
}
///|
///|
/// Sets field `effect` of `BKCanvasItem` to `v`.
pub fn CanvasItem::set_effect(self : CanvasItem, v : Int) -> Unit {
  ffi_CanvasItem_set_effect(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CanvasItem_get_effect_inputs(self : CanvasItem, i : Int) -> Int = "mb_CanvasItem_get_effect_inputs"
///|
#borrow(self)
extern "c" fn ffi_CanvasItem_set_effect_inputs(self : CanvasItem, i : Int, v : Int) -> Unit = "mb_CanvasItem_set_effect_inputs"
///|
/// Reads element `i` of array field `effect_inputs` (length 8) of `BKCanvasItem`; out-of-range
/// `i` returns zero.
pub fn CanvasItem::get_effect_inputs(self : CanvasItem, i : Int) -> Int {
  ffi_CanvasItem_get_effect_inputs(self, i)
}
///|
///|
/// Sets element `i` of array field `effect_inputs` (length 8) of `BKCanvasItem`; out-of-range
/// `i` is ignored.
pub fn CanvasItem::set_effect_inputs(self : CanvasItem, i : Int, v : Int) -> Unit {
  ffi_CanvasItem_set_effect_inputs(self, i, v)
}

///|
#borrow(self)
extern "c" fn ffi_CanvasItem_get_n_effect_floats(self : CanvasItem) -> Int = "mb_CanvasItem_get_n_effect_floats"
///|
#borrow(self)
extern "c" fn ffi_CanvasItem_set_n_effect_floats(self : CanvasItem, v : Int) -> Unit = "mb_CanvasItem_set_n_effect_floats"
///|
/// Returns the value of field `n_effect_floats` of `BKCanvasItem`.
pub fn CanvasItem::get_n_effect_floats(self : CanvasItem) -> Int {
  ffi_CanvasItem_get_n_effect_floats(self)
}
///|
///|
/// Sets field `n_effect_floats` of `BKCanvasItem` to `v`.
pub fn CanvasItem::set_n_effect_floats(self : CanvasItem, v : Int) -> Unit {
  ffi_CanvasItem_set_n_effect_floats(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CanvasItem_get_fade(self : CanvasItem) -> Float = "mb_CanvasItem_get_fade"
///|
#borrow(self)
extern "c" fn ffi_CanvasItem_set_fade(self : CanvasItem, v : Float) -> Unit = "mb_CanvasItem_set_fade"
///|
/// Returns the value of field `fade` of `BKCanvasItem`.
pub fn CanvasItem::get_fade(self : CanvasItem) -> Float {
  ffi_CanvasItem_get_fade(self)
}
///|
///|
/// Sets field `fade` of `BKCanvasItem` to `v`.
pub fn CanvasItem::set_fade(self : CanvasItem, v : Float) -> Unit {
  ffi_CanvasItem_set_fade(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CanvasItem_get_effect_target(self : CanvasItem) -> Int = "mb_CanvasItem_get_effect_target"
///|
#borrow(self)
extern "c" fn ffi_CanvasItem_set_effect_target(self : CanvasItem, v : Int) -> Unit = "mb_CanvasItem_set_effect_target"
///|
/// Returns the value of field `effect_target` of `BKCanvasItem`.
pub fn CanvasItem::get_effect_target(self : CanvasItem) -> Int {
  ffi_CanvasItem_get_effect_target(self)
}
///|
///|
/// Sets field `effect_target` of `BKCanvasItem` to `v`.
pub fn CanvasItem::set_effect_target(self : CanvasItem, v : Int) -> Unit {
  ffi_CanvasItem_set_effect_target(self, v)
}

///|
/// Event record passed by the kit as `const BKCustomEvent *` to `BKCustomClass.event` for a
/// `"custom"` node attached with `BK_custom_set`; callers read it and never retain or modify
/// it. `type` is one of `BK_CUSTOM_*` (`PRESS`, `RELEASE`, `MOTION`, `LEAVE`, `WHEEL`, `KEY`,
/// `KEYUP`, `FOCUS`, `BLUR`, `TOUCH`, `MAGNIFY`, `ROTATE`), with float `x`/`y` pointer
/// positions in raster pixels relative to the node's top-left corner, `button` 1 left / 2
/// middle / 3 right, `mods` combining `BK_SHIFT`/`BK_CTRL`/`BK_ALT` and `BK_BUTTON*` bits on
/// pointer events, and `clicks` equal to 2 on a double-click press. `wheel_x`/`wheel_y` are
/// scroll amounts in notches (positive `wheel_x` scrolls right, positive `wheel_y` scrolls up),
/// `touch_id` and `touch_phase` (`BK_TOUCH_DOWN`/`MOVE`/`UP`/`CANCEL`) describe
/// `BK_CUSTOM_TOUCH` contacts in `BK_TOUCH_MODE_RAW`, `magnify` (scale change since last pinch,
/// where 0.1 means 10% larger) and `rotate` (degrees since last turn, positive
/// counter-clockwise) describe gestures, and `text` (UTF-8 typed text) plus `keysym` (X11
/// keysym name such as `"Return"` or `"a"`) are borrowed NUL-terminated strings owned by the
/// kit and valid only during the `event` call.
///
/// C value struct `BKCustomEvent` exposed as the GC-managed box `CustomEvent`. Scalar and
/// fixed-array fields are read and written through `get_*`/`set_*` accessors; `new()` allocates
/// a zero-initialized box whose memory is reclaimed by the MoonBit GC (there is no manual
/// `free` for these boxes).
///
/// C fields without generated `get_`/`set_` accessors: `text` (C string pointer), `keysym` (C
/// string pointer).
///
/// Where fields are strings, callbacks or C pointers, use the dedicated `*Ops`/manual helpers
/// or string setters documented on `CustomEvent` and related functions (see `CustomEvent`
/// methods in `pkg.generated.mbti`).
#external
pub type CustomEvent

///|
extern "c" fn ffi_CustomEvent_new() -> CustomEvent = "mb_CustomEvent_new"

///|
/// Allocates a zero-initialized `CustomEvent` box wrapping C `BKCustomEvent`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
pub fn CustomEvent::new() -> CustomEvent {
  ffi_CustomEvent_new()
}

///|
#borrow(self)
extern "c" fn ffi_CustomEvent_get_type(self : CustomEvent) -> Int = "mb_CustomEvent_get_type"
///|
#borrow(self)
extern "c" fn ffi_CustomEvent_set_type(self : CustomEvent, v : Int) -> Unit = "mb_CustomEvent_set_type"
///|
/// Returns the value of field `type` of `BKCustomEvent`.
///
/// BK_CUSTOM_*.
pub fn CustomEvent::get_type(self : CustomEvent) -> Int {
  ffi_CustomEvent_get_type(self)
}
///|
///|
/// Sets field `type` of `BKCustomEvent` to `v`.
///
/// BK_CUSTOM_*.
pub fn CustomEvent::set_type(self : CustomEvent, v : Int) -> Unit {
  ffi_CustomEvent_set_type(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CustomEvent_get_x(self : CustomEvent) -> Float = "mb_CustomEvent_get_x"
///|
#borrow(self)
extern "c" fn ffi_CustomEvent_set_x(self : CustomEvent, v : Float) -> Unit = "mb_CustomEvent_set_x"
///|
/// Returns the value of field `x` of `BKCustomEvent`.
///
/// Pointer, relative to the node.
pub fn CustomEvent::get_x(self : CustomEvent) -> Float {
  ffi_CustomEvent_get_x(self)
}
///|
///|
/// Sets field `x` of `BKCustomEvent` to `v`.
///
/// Pointer, relative to the node.
pub fn CustomEvent::set_x(self : CustomEvent, v : Float) -> Unit {
  ffi_CustomEvent_set_x(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CustomEvent_get_y(self : CustomEvent) -> Float = "mb_CustomEvent_get_y"
///|
#borrow(self)
extern "c" fn ffi_CustomEvent_set_y(self : CustomEvent, v : Float) -> Unit = "mb_CustomEvent_set_y"
///|
/// Returns the value of field `y` of `BKCustomEvent`.
///
/// Pointer, relative to the node.
pub fn CustomEvent::get_y(self : CustomEvent) -> Float {
  ffi_CustomEvent_get_y(self)
}
///|
///|
/// Sets field `y` of `BKCustomEvent` to `v`.
///
/// Pointer, relative to the node.
pub fn CustomEvent::set_y(self : CustomEvent, v : Float) -> Unit {
  ffi_CustomEvent_set_y(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CustomEvent_get_button(self : CustomEvent) -> Int = "mb_CustomEvent_get_button"
///|
#borrow(self)
extern "c" fn ffi_CustomEvent_set_button(self : CustomEvent, v : Int) -> Unit = "mb_CustomEvent_set_button"
///|
/// Returns the value of field `button` of `BKCustomEvent`.
///
/// PRESS / RELEASE.
pub fn CustomEvent::get_button(self : CustomEvent) -> Int {
  ffi_CustomEvent_get_button(self)
}
///|
///|
/// Sets field `button` of `BKCustomEvent` to `v`.
///
/// PRESS / RELEASE.
pub fn CustomEvent::set_button(self : CustomEvent, v : Int) -> Unit {
  ffi_CustomEvent_set_button(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CustomEvent_get_mods(self : CustomEvent) -> Int = "mb_CustomEvent_get_mods"
///|
#borrow(self)
extern "c" fn ffi_CustomEvent_set_mods(self : CustomEvent, v : Int) -> Unit = "mb_CustomEvent_set_mods"
///|
/// Returns the value of field `mods` of `BKCustomEvent`.
///
/// BK_SHIFT | BK_CTRL | BK_ALT (| BK_BUTTON* on pointer events).
pub fn CustomEvent::get_mods(self : CustomEvent) -> Int {
  ffi_CustomEvent_get_mods(self)
}
///|
///|
/// Sets field `mods` of `BKCustomEvent` to `v`.
///
/// BK_SHIFT | BK_CTRL | BK_ALT (| BK_BUTTON* on pointer events).
pub fn CustomEvent::set_mods(self : CustomEvent, v : Int) -> Unit {
  ffi_CustomEvent_set_mods(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CustomEvent_get_clicks(self : CustomEvent) -> Int = "mb_CustomEvent_get_clicks"
///|
#borrow(self)
extern "c" fn ffi_CustomEvent_set_clicks(self : CustomEvent, v : Int) -> Unit = "mb_CustomEvent_set_clicks"
///|
/// Returns the value of field `clicks` of `BKCustomEvent`.
///
/// PRESS: 2 for a double click.
pub fn CustomEvent::get_clicks(self : CustomEvent) -> Int {
  ffi_CustomEvent_get_clicks(self)
}
///|
///|
/// Sets field `clicks` of `BKCustomEvent` to `v`.
///
/// PRESS: 2 for a double click.
pub fn CustomEvent::set_clicks(self : CustomEvent, v : Int) -> Unit {
  ffi_CustomEvent_set_clicks(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CustomEvent_get_wheel_x(self : CustomEvent) -> Float = "mb_CustomEvent_get_wheel_x"
///|
#borrow(self)
extern "c" fn ffi_CustomEvent_set_wheel_x(self : CustomEvent, v : Float) -> Unit = "mb_CustomEvent_set_wheel_x"
///|
/// Returns the value of field `wheel_x` of `BKCustomEvent`.
///
/// Notches; > 0: scroll right (wheel tilted right).
pub fn CustomEvent::get_wheel_x(self : CustomEvent) -> Float {
  ffi_CustomEvent_get_wheel_x(self)
}
///|
///|
/// Sets field `wheel_x` of `BKCustomEvent` to `v`.
///
/// Notches; > 0: scroll right (wheel tilted right).
pub fn CustomEvent::set_wheel_x(self : CustomEvent, v : Float) -> Unit {
  ffi_CustomEvent_set_wheel_x(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CustomEvent_get_wheel_y(self : CustomEvent) -> Float = "mb_CustomEvent_get_wheel_y"
///|
#borrow(self)
extern "c" fn ffi_CustomEvent_set_wheel_y(self : CustomEvent, v : Float) -> Unit = "mb_CustomEvent_set_wheel_y"
///|
/// Returns the value of field `wheel_y` of `BKCustomEvent`.
///
/// Notches; > 0: scroll up (wheel turned away).
pub fn CustomEvent::get_wheel_y(self : CustomEvent) -> Float {
  ffi_CustomEvent_get_wheel_y(self)
}
///|
///|
/// Sets field `wheel_y` of `BKCustomEvent` to `v`.
///
/// Notches; > 0: scroll up (wheel turned away).
pub fn CustomEvent::set_wheel_y(self : CustomEvent, v : Float) -> Unit {
  ffi_CustomEvent_set_wheel_y(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CustomEvent_get_touch_id(self : CustomEvent) -> Int = "mb_CustomEvent_get_touch_id"
///|
#borrow(self)
extern "c" fn ffi_CustomEvent_set_touch_id(self : CustomEvent, v : Int) -> Unit = "mb_CustomEvent_set_touch_id"
///|
/// Returns the value of field `touch_id` of `BKCustomEvent`.
///
/// TOUCH: the host's id of the contact (unique while it is down).
pub fn CustomEvent::get_touch_id(self : CustomEvent) -> Int {
  ffi_CustomEvent_get_touch_id(self)
}
///|
///|
/// Sets field `touch_id` of `BKCustomEvent` to `v`.
///
/// TOUCH: the host's id of the contact (unique while it is down).
pub fn CustomEvent::set_touch_id(self : CustomEvent, v : Int) -> Unit {
  ffi_CustomEvent_set_touch_id(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CustomEvent_get_touch_phase(self : CustomEvent) -> Int = "mb_CustomEvent_get_touch_phase"
///|
#borrow(self)
extern "c" fn ffi_CustomEvent_set_touch_phase(self : CustomEvent, v : Int) -> Unit = "mb_CustomEvent_set_touch_phase"
///|
/// Returns the value of field `touch_phase` of `BKCustomEvent`.
///
/// TOUCH: BK_TOUCH_DOWN / MOVE / UP / CANCEL.
pub fn CustomEvent::get_touch_phase(self : CustomEvent) -> Int {
  ffi_CustomEvent_get_touch_phase(self)
}
///|
///|
/// Sets field `touch_phase` of `BKCustomEvent` to `v`.
///
/// TOUCH: BK_TOUCH_DOWN / MOVE / UP / CANCEL.
pub fn CustomEvent::set_touch_phase(self : CustomEvent, v : Int) -> Unit {
  ffi_CustomEvent_set_touch_phase(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CustomEvent_get_magnify(self : CustomEvent) -> Float = "mb_CustomEvent_get_magnify"
///|
#borrow(self)
extern "c" fn ffi_CustomEvent_set_magnify(self : CustomEvent, v : Float) -> Unit = "mb_CustomEvent_set_magnify"
///|
/// Returns the value of field `magnify` of `BKCustomEvent`.
///
/// MAGNIFY: scale change since the last one (0.1 = 10% larger).
pub fn CustomEvent::get_magnify(self : CustomEvent) -> Float {
  ffi_CustomEvent_get_magnify(self)
}
///|
///|
/// Sets field `magnify` of `BKCustomEvent` to `v`.
///
/// MAGNIFY: scale change since the last one (0.1 = 10% larger).
pub fn CustomEvent::set_magnify(self : CustomEvent, v : Float) -> Unit {
  ffi_CustomEvent_set_magnify(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CustomEvent_get_rotate(self : CustomEvent) -> Float = "mb_CustomEvent_get_rotate"
///|
#borrow(self)
extern "c" fn ffi_CustomEvent_set_rotate(self : CustomEvent, v : Float) -> Unit = "mb_CustomEvent_set_rotate"
///|
/// Returns the value of field `rotate` of `BKCustomEvent`.
///
/// ROTATE: degrees since the last one, > 0 counter-clockwise.
pub fn CustomEvent::get_rotate(self : CustomEvent) -> Float {
  ffi_CustomEvent_get_rotate(self)
}
///|
///|
/// Sets field `rotate` of `BKCustomEvent` to `v`.
///
/// ROTATE: degrees since the last one, > 0 counter-clockwise.
pub fn CustomEvent::set_rotate(self : CustomEvent, v : Float) -> Unit {
  ffi_CustomEvent_set_rotate(self, v)
}

///|
/// Callback class (vtable plus natural size) for a `"custom"` node, passed with a separate
/// opaque `data` pointer to `BK_custom_set(node, &cls, data)` on a node created with kind
/// `"custom"`; the kit copies the struct by value (`BK_custom_set` also accepts `NULL` to
/// clear). All fields are optional: `event(data, node, e)` receives `BKCustomEvent` input and
/// returns non-zero if it consumed the event (unconsumed keys reach the kit's shortcuts);
/// `frame(data, node)` runs at the start of `BK_render` after `BK_custom_request_frame`, on
/// size change or before first draw so immediate-mode widgets can update state and call
/// `BK_node_invalidate`; `draw(data, node, r, rect)` paints into `BuiRaster *r` whose clip is
/// already set within `rect` (`x, y, w, h` four ints in raster pixels) and may be called
/// multiple times per render for different damaged regions, so it must draw current state
/// without mutating it; `free(data, node)` runs when the node is freed and is where the host
/// releases its `data` state. `natural_w` and `natural_h` set the node's natural size (zero
/// falls back to 8x8 widget units); callbacks run on the UI thread and function-pointer fields
/// are set directly (or via struct literal), with `data` lifetime owned by the host.
///
/// C value struct `BKCustomClass` exposed as the GC-managed box `CustomClass`. Scalar and
/// fixed-array fields are read and written through `get_*`/`set_*` accessors; `new()` allocates
/// a zero-initialized box whose memory is reclaimed by the MoonBit GC (there is no manual
/// `free` for these boxes).
///
/// C fields without generated `get_`/`set_` accessors: `event` (callback function pointer),
/// `frame` (callback function pointer), `draw` (callback function pointer), `free` (callback
/// function pointer).
///
/// Where fields are strings, callbacks or C pointers, use the dedicated `*Ops`/manual helpers
/// or string setters documented on `CustomClass` and related functions (see `CustomClass`
/// methods in `pkg.generated.mbti`).
#external
pub type CustomClass

///|
extern "c" fn ffi_CustomClass_new() -> CustomClass = "mb_CustomClass_new"

///|
/// Allocates a zero-initialized `CustomClass` box wrapping C `BKCustomClass`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
pub fn CustomClass::new() -> CustomClass {
  ffi_CustomClass_new()
}

///|
#borrow(self)
extern "c" fn ffi_CustomClass_get_natural_w(self : CustomClass) -> Int = "mb_CustomClass_get_natural_w"
///|
#borrow(self)
extern "c" fn ffi_CustomClass_set_natural_w(self : CustomClass, v : Int) -> Unit = "mb_CustomClass_set_natural_w"
///|
/// Returns the value of field `natural_w` of `BKCustomClass`.
///
/// Natural size (0: 8 x 8 widget units).
pub fn CustomClass::get_natural_w(self : CustomClass) -> Int {
  ffi_CustomClass_get_natural_w(self)
}
///|
///|
/// Sets field `natural_w` of `BKCustomClass` to `v`.
///
/// Natural size (0: 8 x 8 widget units).
pub fn CustomClass::set_natural_w(self : CustomClass, v : Int) -> Unit {
  ffi_CustomClass_set_natural_w(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_CustomClass_get_natural_h(self : CustomClass) -> Int = "mb_CustomClass_get_natural_h"
///|
#borrow(self)
extern "c" fn ffi_CustomClass_set_natural_h(self : CustomClass, v : Int) -> Unit = "mb_CustomClass_set_natural_h"
///|
/// Returns the value of field `natural_h` of `BKCustomClass`.
///
/// Natural size (0: 8 x 8 widget units).
pub fn CustomClass::get_natural_h(self : CustomClass) -> Int {
  ffi_CustomClass_get_natural_h(self)
}
///|
///|
/// Sets field `natural_h` of `BKCustomClass` to `v`.
///
/// Natural size (0: 8 x 8 widget units).
pub fn CustomClass::set_natural_h(self : CustomClass, v : Int) -> Unit {
  ffi_CustomClass_set_natural_h(self, v)
}

///|
/// Styled ranges (Tk text tags): foreground and/or background color.
///
/// C value struct `BKTextSpan` exposed as the GC-managed box `TextSpan`. Scalar and fixed-array
/// fields are read and written through `get_*`/`set_*` accessors; `new()` allocates a
/// zero-initialized box whose memory is reclaimed by the MoonBit GC (there is no manual `free`
/// for these boxes).
#external
pub type TextSpan

///|
extern "c" fn ffi_TextSpan_new() -> TextSpan = "mb_TextSpan_new"

///|
/// Allocates a zero-initialized `TextSpan` box wrapping C `BKTextSpan`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
pub fn TextSpan::new() -> TextSpan {
  ffi_TextSpan_new()
}

///|
#borrow(self)
extern "c" fn ffi_TextSpan_get_start(self : TextSpan) -> Int = "mb_TextSpan_get_start"
///|
#borrow(self)
extern "c" fn ffi_TextSpan_set_start(self : TextSpan, v : Int) -> Unit = "mb_TextSpan_set_start"
///|
/// Returns the value of field `start` of `BKTextSpan`.
///
/// Byte offsets.
pub fn TextSpan::get_start(self : TextSpan) -> Int {
  ffi_TextSpan_get_start(self)
}
///|
///|
/// Sets field `start` of `BKTextSpan` to `v`.
///
/// Byte offsets.
pub fn TextSpan::set_start(self : TextSpan, v : Int) -> Unit {
  ffi_TextSpan_set_start(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_TextSpan_get_end(self : TextSpan) -> Int = "mb_TextSpan_get_end"
///|
#borrow(self)
extern "c" fn ffi_TextSpan_set_end(self : TextSpan, v : Int) -> Unit = "mb_TextSpan_set_end"
///|
/// Returns the value of field `end` of `BKTextSpan`.
///
/// Byte offsets.
pub fn TextSpan::get_end(self : TextSpan) -> Int {
  ffi_TextSpan_get_end(self)
}
///|
///|
/// Sets field `end` of `BKTextSpan` to `v`.
///
/// Byte offsets.
pub fn TextSpan::set_end(self : TextSpan, v : Int) -> Unit {
  ffi_TextSpan_set_end(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_TextSpan_get_fg(self : TextSpan, i : Int) -> Float = "mb_TextSpan_get_fg"
///|
#borrow(self)
extern "c" fn ffi_TextSpan_set_fg(self : TextSpan, i : Int, v : Float) -> Unit = "mb_TextSpan_set_fg"
///|
/// Reads element `i` of array field `fg` (length 4) of `BKTextSpan`; out-of-range `i` returns
/// zero.
pub fn TextSpan::get_fg(self : TextSpan, i : Int) -> Float {
  ffi_TextSpan_get_fg(self, i)
}
///|
///|
/// Sets element `i` of array field `fg` (length 4) of `BKTextSpan`; out-of-range `i` is
/// ignored.
pub fn TextSpan::set_fg(self : TextSpan, i : Int, v : Float) -> Unit {
  ffi_TextSpan_set_fg(self, i, v)
}

///|
#borrow(self)
extern "c" fn ffi_TextSpan_get_bg(self : TextSpan, i : Int) -> Float = "mb_TextSpan_get_bg"
///|
#borrow(self)
extern "c" fn ffi_TextSpan_set_bg(self : TextSpan, i : Int, v : Float) -> Unit = "mb_TextSpan_set_bg"
///|
/// Reads element `i` of array field `bg` (length 4) of `BKTextSpan`; out-of-range `i` returns
/// zero.
pub fn TextSpan::get_bg(self : TextSpan, i : Int) -> Float {
  ffi_TextSpan_get_bg(self, i)
}
///|
///|
/// Sets element `i` of array field `bg` (length 4) of `BKTextSpan`; out-of-range `i` is
/// ignored.
pub fn TextSpan::set_bg(self : TextSpan, i : Int, v : Float) -> Unit {
  ffi_TextSpan_set_bg(self, i, v)
}

///|
#borrow(self)
extern "c" fn ffi_TextSpan_get_has_fg(self : TextSpan) -> Int = "mb_TextSpan_get_has_fg"
///|
#borrow(self)
extern "c" fn ffi_TextSpan_set_has_fg(self : TextSpan, v : Int) -> Unit = "mb_TextSpan_set_has_fg"
///|
/// Returns the value of field `has_fg` of `BKTextSpan`.
pub fn TextSpan::get_has_fg(self : TextSpan) -> Int {
  ffi_TextSpan_get_has_fg(self)
}
///|
///|
/// Sets field `has_fg` of `BKTextSpan` to `v`.
pub fn TextSpan::set_has_fg(self : TextSpan, v : Int) -> Unit {
  ffi_TextSpan_set_has_fg(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_TextSpan_get_has_bg(self : TextSpan) -> Int = "mb_TextSpan_get_has_bg"
///|
#borrow(self)
extern "c" fn ffi_TextSpan_set_has_bg(self : TextSpan, v : Int) -> Unit = "mb_TextSpan_set_has_bg"
///|
/// Returns the value of field `has_bg` of `BKTextSpan`.
pub fn TextSpan::get_has_bg(self : TextSpan) -> Int {
  ffi_TextSpan_get_has_bg(self)
}
///|
///|
/// Sets field `has_bg` of `BKTextSpan` to `v`.
pub fn TextSpan::set_has_bg(self : TextSpan, v : Int) -> Unit {
  ffi_TextSpan_set_has_bg(self, v)
}

///|
/// -- Input methods (IME) Blender's model (GHOST_ImeWin32, wmIMEData, the text button's IME
/// handling), one API for every window host and binding. The IME is off until a text field or
/// text area is being edited and on only while it is, so shortcuts keep working with a CJK
/// keyboard.
///
/// Host side: forward the platform's composition events to BK_ime_event, then after each render
/// ask BK_ime_state whether the IME must be (re)started or moved, and tell the platform. The
/// kit draws the composition (underlined, at the caret) and inserts the result.
///
/// C value struct `BKImeEvent` exposed as the GC-managed box `ImeEvent`. Scalar and fixed-array
/// fields are read and written through `get_*`/`set_*` accessors; `new()` allocates a
/// zero-initialized box whose memory is reclaimed by the MoonBit GC (there is no manual `free`
/// for these boxes).
///
/// C fields without generated `get_`/`set_` accessors: `result` (C string pointer), `composite`
/// (C string pointer).
///
/// Where fields are strings, callbacks or C pointers, use the dedicated `*Ops`/manual helpers
/// or string setters documented on `ImeEvent` and related functions (see `ImeEvent` methods in
/// `pkg.generated.mbti`).
#external
pub type ImeEvent

///|
extern "c" fn ffi_ImeEvent_new() -> ImeEvent = "mb_ImeEvent_new"

///|
/// Allocates a zero-initialized `ImeEvent` box wrapping C `BKImeEvent`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
pub fn ImeEvent::new() -> ImeEvent {
  ffi_ImeEvent_new()
}

///|
#borrow(self)
extern "c" fn ffi_ImeEvent_get_cursor_pos(self : ImeEvent) -> Int = "mb_ImeEvent_get_cursor_pos"
///|
#borrow(self)
extern "c" fn ffi_ImeEvent_set_cursor_pos(self : ImeEvent, v : Int) -> Unit = "mb_ImeEvent_set_cursor_pos"
///|
/// Returns the value of field `cursor_pos` of `BKImeEvent`.
///
/// The IME's caret as a byte offset in composite, -1 = none.
pub fn ImeEvent::get_cursor_pos(self : ImeEvent) -> Int {
  ffi_ImeEvent_get_cursor_pos(self)
}
///|
///|
/// Sets field `cursor_pos` of `BKImeEvent` to `v`.
///
/// The IME's caret as a byte offset in composite, -1 = none.
pub fn ImeEvent::set_cursor_pos(self : ImeEvent, v : Int) -> Unit {
  ffi_ImeEvent_set_cursor_pos(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_ImeEvent_get_sel_start(self : ImeEvent) -> Int = "mb_ImeEvent_get_sel_start"
///|
#borrow(self)
extern "c" fn ffi_ImeEvent_set_sel_start(self : ImeEvent, v : Int) -> Unit = "mb_ImeEvent_set_sel_start"
///|
/// Returns the value of field `sel_start` of `BKImeEvent`.
///
/// The clause being converted, bytes in composite, -1 = none.
pub fn ImeEvent::get_sel_start(self : ImeEvent) -> Int {
  ffi_ImeEvent_get_sel_start(self)
}
///|
///|
/// Sets field `sel_start` of `BKImeEvent` to `v`.
///
/// The clause being converted, bytes in composite, -1 = none.
pub fn ImeEvent::set_sel_start(self : ImeEvent, v : Int) -> Unit {
  ffi_ImeEvent_set_sel_start(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_ImeEvent_get_sel_end(self : ImeEvent) -> Int = "mb_ImeEvent_get_sel_end"
///|
#borrow(self)
extern "c" fn ffi_ImeEvent_set_sel_end(self : ImeEvent, v : Int) -> Unit = "mb_ImeEvent_set_sel_end"
///|
/// Returns the value of field `sel_end` of `BKImeEvent`.
///
/// The clause being converted, bytes in composite, -1 = none.
pub fn ImeEvent::get_sel_end(self : ImeEvent) -> Int {
  ffi_ImeEvent_get_sel_end(self)
}
///|
///|
/// Sets field `sel_end` of `BKImeEvent` to `v`.
///
/// The clause being converted, bytes in composite, -1 = none.
pub fn ImeEvent::set_sel_end(self : ImeEvent, v : Int) -> Unit {
  ffi_ImeEvent_set_sel_end(self, v)
}

///|
/// Platform IME configuration and candidate-window placement struct filled by
/// `BK_ime_state(ctx, &state)` (call it after each render) so a window host can keep the OS
/// input method synchronized with the kit's text editing state. `enabled` is non-zero while a
/// field takes text and wants the IME on, `restart` is non-zero when another field began being
/// edited (end any active composition on the platform, then begin again), and `x`, `y` give the
/// candidate window top-left position in window pixels with a top-left origin. It is an
/// output-only struct filled by `BK_ime_state`, which returns non-zero only when `enabled`,
/// `restart` or position changed since the previous call — only then does the host need to
/// notify the platform.
///
/// C value struct `BKImeState` exposed as the GC-managed box `ImeState`. Scalar and fixed-array
/// fields are read and written through `get_*`/`set_*` accessors; `new()` allocates a
/// zero-initialized box whose memory is reclaimed by the MoonBit GC (there is no manual `free`
/// for these boxes).
#external
pub type ImeState

///|
extern "c" fn ffi_ImeState_new() -> ImeState = "mb_ImeState_new"

///|
/// Allocates a zero-initialized `ImeState` box wrapping C `BKImeState`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
pub fn ImeState::new() -> ImeState {
  ffi_ImeState_new()
}

///|
#borrow(self)
extern "c" fn ffi_ImeState_get_enabled(self : ImeState) -> Int = "mb_ImeState_get_enabled"
///|
#borrow(self)
extern "c" fn ffi_ImeState_set_enabled(self : ImeState, v : Int) -> Unit = "mb_ImeState_set_enabled"
///|
/// Returns the value of field `enabled` of `BKImeState`.
///
/// A field takes text: the IME should be on.
pub fn ImeState::get_enabled(self : ImeState) -> Int {
  ffi_ImeState_get_enabled(self)
}
///|
///|
/// Sets field `enabled` of `BKImeState` to `v`.
///
/// A field takes text: the IME should be on.
pub fn ImeState::set_enabled(self : ImeState, v : Int) -> Unit {
  ffi_ImeState_set_enabled(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_ImeState_get_restart(self : ImeState) -> Int = "mb_ImeState_get_restart"
///|
#borrow(self)
extern "c" fn ffi_ImeState_set_restart(self : ImeState, v : Int) -> Unit = "mb_ImeState_set_restart"
///|
/// Returns the value of field `restart` of `BKImeState`.
///
/// Another field began being edited: end any composition, then begin.
pub fn ImeState::get_restart(self : ImeState) -> Int {
  ffi_ImeState_get_restart(self)
}
///|
///|
/// Sets field `restart` of `BKImeState` to `v`.
///
/// Another field began being edited: end any composition, then begin.
pub fn ImeState::set_restart(self : ImeState, v : Int) -> Unit {
  ffi_ImeState_set_restart(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_ImeState_get_x(self : ImeState) -> Int = "mb_ImeState_get_x"
///|
#borrow(self)
extern "c" fn ffi_ImeState_set_x(self : ImeState, v : Int) -> Unit = "mb_ImeState_set_x"
///|
/// Returns the value of field `x` of `BKImeState`.
///
/// Candidate window position in window pixels (top left origin).
pub fn ImeState::get_x(self : ImeState) -> Int {
  ffi_ImeState_get_x(self)
}
///|
///|
/// Sets field `x` of `BKImeState` to `v`.
///
/// Candidate window position in window pixels (top left origin).
pub fn ImeState::set_x(self : ImeState, v : Int) -> Unit {
  ffi_ImeState_set_x(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_ImeState_get_y(self : ImeState) -> Int = "mb_ImeState_get_y"
///|
#borrow(self)
extern "c" fn ffi_ImeState_set_y(self : ImeState, v : Int) -> Unit = "mb_ImeState_set_y"
///|
/// Returns the value of field `y` of `BKImeState`.
///
/// Candidate window position in window pixels (top left origin).
pub fn ImeState::get_y(self : ImeState) -> Int {
  ffi_ImeState_get_y(self)
}
///|
///|
/// Sets field `y` of `BKImeState` to `v`.
///
/// Candidate window position in window pixels (top left origin).
pub fn ImeState::set_y(self : ImeState, v : Int) -> Unit {
  ffi_ImeState_set_y(self, v)
}

///|
/// One node of a flat accessibility tree: a parent comes before its children, and siblings come
/// in reading order.
///
/// C value struct `BKA11yNode` exposed as the GC-managed box `A11yNode`. Scalar and fixed-array
/// fields are read and written through `get_*`/`set_*` accessors; `new()` allocates a
/// zero-initialized box whose memory is reclaimed by the MoonBit GC (there is no manual `free`
/// for these boxes).
///
/// C fields without generated `get_`/`set_` accessors: `name` (C string pointer), `description`
/// (C string pointer), `value` (C string pointer), `widget` (raw pointer).
///
/// Where fields are strings, callbacks or C pointers, use the dedicated `*Ops`/manual helpers
/// or string setters documented on `A11yNode` and related functions (see `A11yNode` methods in
/// `pkg.generated.mbti`).
#external
pub type A11yNode

///|
extern "c" fn ffi_A11yNode_new() -> A11yNode = "mb_A11yNode_new"

///|
/// Allocates a zero-initialized `A11yNode` box wrapping C `BKA11yNode`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
pub fn A11yNode::new() -> A11yNode {
  ffi_A11yNode_new()
}

///|
#borrow(self)
extern "c" fn ffi_A11yNode_get_id(self : A11yNode) -> UInt64 = "mb_A11yNode_get_id"
///|
#borrow(self)
extern "c" fn ffi_A11yNode_set_id(self : A11yNode, v : UInt64) -> Unit = "mb_A11yNode_set_id"
///|
/// Returns the value of field `id` of `BKA11yNode`.
///
/// A subtree: the host's key, nonzero and unique in it (kept across updates).
///
/// C field type: `uint64_t`.
pub fn A11yNode::get_id(self : A11yNode) -> UInt64 {
  ffi_A11yNode_get_id(self)
}
///|
///|
/// Sets field `id` of `BKA11yNode` to `v`.
///
/// A subtree: the host's key, nonzero and unique in it (kept across updates).
///
/// C field type: `uint64_t`.
pub fn A11yNode::set_id(self : A11yNode, v : UInt64) -> Unit {
  ffi_A11yNode_set_id(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_A11yNode_get_parent(self : A11yNode) -> Int = "mb_A11yNode_get_parent"
///|
#borrow(self)
extern "c" fn ffi_A11yNode_set_parent(self : A11yNode, v : Int) -> Unit = "mb_A11yNode_set_parent"
///|
/// Returns the value of field `parent` of `BKA11yNode`.
///
/// Index of the parent node; -1: a child of the node holding the subtree.
///
/// C field type: `int32_t`.
pub fn A11yNode::get_parent(self : A11yNode) -> Int {
  ffi_A11yNode_get_parent(self)
}
///|
///|
/// Sets field `parent` of `BKA11yNode` to `v`.
///
/// Index of the parent node; -1: a child of the node holding the subtree.
///
/// C field type: `int32_t`.
pub fn A11yNode::set_parent(self : A11yNode, v : Int) -> Unit {
  ffi_A11yNode_set_parent(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_A11yNode_get_role(self : A11yNode) -> Int = "mb_A11yNode_get_role"
///|
#borrow(self)
extern "c" fn ffi_A11yNode_set_role(self : A11yNode, v : Int) -> Unit = "mb_A11yNode_set_role"
///|
/// Returns the value of field `role` of `BKA11yNode`.
///
/// BK_ROLE_*.
///
/// C field type: `uint16_t`.
pub fn A11yNode::get_role(self : A11yNode) -> Int {
  ffi_A11yNode_get_role(self)
}
///|
///|
/// Sets field `role` of `BKA11yNode` to `v`.
///
/// BK_ROLE_*.
///
/// C field type: `uint16_t`.
pub fn A11yNode::set_role(self : A11yNode, v : Int) -> Unit {
  ffi_A11yNode_set_role(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_A11yNode_get_level(self : A11yNode) -> Int = "mb_A11yNode_get_level"
///|
#borrow(self)
extern "c" fn ffi_A11yNode_set_level(self : A11yNode, v : Int) -> Unit = "mb_A11yNode_set_level"
///|
/// Returns the value of field `level` of `BKA11yNode`.
///
/// Headings 1..6, tree items' depth from 1; 0: none.
///
/// C field type: `uint16_t`.
pub fn A11yNode::get_level(self : A11yNode) -> Int {
  ffi_A11yNode_get_level(self)
}
///|
///|
/// Sets field `level` of `BKA11yNode` to `v`.
///
/// Headings 1..6, tree items' depth from 1; 0: none.
///
/// C field type: `uint16_t`.
pub fn A11yNode::set_level(self : A11yNode, v : Int) -> Unit {
  ffi_A11yNode_set_level(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_A11yNode_get_flags(self : A11yNode) -> Int = "mb_A11yNode_get_flags"
///|
#borrow(self)
extern "c" fn ffi_A11yNode_set_flags(self : A11yNode, v : Int) -> Unit = "mb_A11yNode_set_flags"
///|
/// Returns the value of field `flags` of `BKA11yNode`.
///
/// BK_A11Y_*.
///
/// C field type: `uint32_t`.
pub fn A11yNode::get_flags(self : A11yNode) -> Int {
  ffi_A11yNode_get_flags(self)
}
///|
///|
/// Sets field `flags` of `BKA11yNode` to `v`.
///
/// BK_A11Y_*.
///
/// C field type: `uint32_t`.
pub fn A11yNode::set_flags(self : A11yNode, v : Int) -> Unit {
  ffi_A11yNode_set_flags(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_A11yNode_get_x(self : A11yNode) -> Float = "mb_A11yNode_get_x"
///|
#borrow(self)
extern "c" fn ffi_A11yNode_set_x(self : A11yNode, v : Float) -> Unit = "mb_A11yNode_set_x"
///|
/// Returns the value of field `x` of `BKA11yNode`.
///
/// Bounds in window pixels.
pub fn A11yNode::get_x(self : A11yNode) -> Float {
  ffi_A11yNode_get_x(self)
}
///|
///|
/// Sets field `x` of `BKA11yNode` to `v`.
///
/// Bounds in window pixels.
pub fn A11yNode::set_x(self : A11yNode, v : Float) -> Unit {
  ffi_A11yNode_set_x(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_A11yNode_get_y(self : A11yNode) -> Float = "mb_A11yNode_get_y"
///|
#borrow(self)
extern "c" fn ffi_A11yNode_set_y(self : A11yNode, v : Float) -> Unit = "mb_A11yNode_set_y"
///|
/// Returns the value of field `y` of `BKA11yNode`.
///
/// Bounds in window pixels.
pub fn A11yNode::get_y(self : A11yNode) -> Float {
  ffi_A11yNode_get_y(self)
}
///|
///|
/// Sets field `y` of `BKA11yNode` to `v`.
///
/// Bounds in window pixels.
pub fn A11yNode::set_y(self : A11yNode, v : Float) -> Unit {
  ffi_A11yNode_set_y(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_A11yNode_get_w(self : A11yNode) -> Float = "mb_A11yNode_get_w"
///|
#borrow(self)
extern "c" fn ffi_A11yNode_set_w(self : A11yNode, v : Float) -> Unit = "mb_A11yNode_set_w"
///|
/// Returns the value of field `w` of `BKA11yNode`.
///
/// Bounds in window pixels.
pub fn A11yNode::get_w(self : A11yNode) -> Float {
  ffi_A11yNode_get_w(self)
}
///|
///|
/// Sets field `w` of `BKA11yNode` to `v`.
///
/// Bounds in window pixels.
pub fn A11yNode::set_w(self : A11yNode, v : Float) -> Unit {
  ffi_A11yNode_set_w(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_A11yNode_get_h(self : A11yNode) -> Float = "mb_A11yNode_get_h"
///|
#borrow(self)
extern "c" fn ffi_A11yNode_set_h(self : A11yNode, v : Float) -> Unit = "mb_A11yNode_set_h"
///|
/// Returns the value of field `h` of `BKA11yNode`.
///
/// Bounds in window pixels.
pub fn A11yNode::get_h(self : A11yNode) -> Float {
  ffi_A11yNode_get_h(self)
}
///|
///|
/// Sets field `h` of `BKA11yNode` to `v`.
///
/// Bounds in window pixels.
pub fn A11yNode::set_h(self : A11yNode, v : Float) -> Unit {
  ffi_A11yNode_set_h(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_A11yNode_get_num(self : A11yNode) -> Double = "mb_A11yNode_get_num"
///|
#borrow(self)
extern "c" fn ffi_A11yNode_set_num(self : A11yNode, v : Double) -> Unit = "mb_A11yNode_set_num"
///|
/// Returns the value of field `num` of `BKA11yNode`.
///
/// BK_A11Y_NUMERIC: the value and its range (NaN: unbounded).
pub fn A11yNode::get_num(self : A11yNode) -> Double {
  ffi_A11yNode_get_num(self)
}
///|
///|
/// Sets field `num` of `BKA11yNode` to `v`.
///
/// BK_A11Y_NUMERIC: the value and its range (NaN: unbounded).
pub fn A11yNode::set_num(self : A11yNode, v : Double) -> Unit {
  ffi_A11yNode_set_num(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_A11yNode_get_min(self : A11yNode) -> Double = "mb_A11yNode_get_min"
///|
#borrow(self)
extern "c" fn ffi_A11yNode_set_min(self : A11yNode, v : Double) -> Unit = "mb_A11yNode_set_min"
///|
/// Returns the value of field `min` of `BKA11yNode`.
///
/// BK_A11Y_NUMERIC: the value and its range (NaN: unbounded).
pub fn A11yNode::get_min(self : A11yNode) -> Double {
  ffi_A11yNode_get_min(self)
}
///|
///|
/// Sets field `min` of `BKA11yNode` to `v`.
///
/// BK_A11Y_NUMERIC: the value and its range (NaN: unbounded).
pub fn A11yNode::set_min(self : A11yNode, v : Double) -> Unit {
  ffi_A11yNode_set_min(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_A11yNode_get_max(self : A11yNode) -> Double = "mb_A11yNode_get_max"
///|
#borrow(self)
extern "c" fn ffi_A11yNode_set_max(self : A11yNode, v : Double) -> Unit = "mb_A11yNode_set_max"
///|
/// Returns the value of field `max` of `BKA11yNode`.
///
/// BK_A11Y_NUMERIC: the value and its range (NaN: unbounded).
pub fn A11yNode::get_max(self : A11yNode) -> Double {
  ffi_A11yNode_get_max(self)
}
///|
///|
/// Sets field `max` of `BKA11yNode` to `v`.
///
/// BK_A11Y_NUMERIC: the value and its range (NaN: unbounded).
pub fn A11yNode::set_max(self : A11yNode, v : Double) -> Unit {
  ffi_A11yNode_set_max(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_A11yNode_get_step(self : A11yNode) -> Double = "mb_A11yNode_get_step"
///|
#borrow(self)
extern "c" fn ffi_A11yNode_set_step(self : A11yNode, v : Double) -> Unit = "mb_A11yNode_set_step"
///|
/// Returns the value of field `step` of `BKA11yNode`.
///
/// BK_A11Y_NUMERIC: the value and its range (NaN: unbounded).
pub fn A11yNode::get_step(self : A11yNode) -> Double {
  ffi_A11yNode_get_step(self)
}
///|
///|
/// Sets field `step` of `BKA11yNode` to `v`.
///
/// BK_A11Y_NUMERIC: the value and its range (NaN: unbounded).
pub fn A11yNode::set_step(self : A11yNode, v : Double) -> Unit {
  ffi_A11yNode_set_step(self, v)
}

///|
/// Screen-reader action request struct with two roles: callers pass it to `BK_a11y_action(ctx,
/// &req)` to perform `action` on node `id` of the last tree built by `BK_a11y_tree`, and the
/// kit passes a borrowed `BKA11yRequest *` as `ref` on `BK_EV_A11Y_ACTION` when a screen reader
/// targets a node inside a host subtree attached with `BK_a11y_set_subtree` (valid only during
/// that event). `id` is the `BKA11yNode.id` of a node in the last built tree for
/// `BK_a11y_action`, or the host's own `BKA11yNode.id` key on `BK_EV_A11Y_ACTION` (the host
/// performs the action itself on its subtree nodes). `action` is a `BK_A11Y_*` code
/// (`BK_A11Y_CLICK` default action, `BK_A11Y_FOCUS`, `BK_A11Y_SET_VALUE`, `BK_A11Y_INCREMENT`,
/// `BK_A11Y_DECREMENT`, `BK_A11Y_EXPAND`, `BK_A11Y_COLLAPSE`, `BK_A11Y_SCROLL_INTO_VIEW`,
/// `BK_A11Y_CONTEXT_MENU_SHOW`); for `BK_A11Y_SET_VALUE`, `text` gives UTF-8 text when non-NULL
/// (borrowed string, NULL selects numeric `num` instead) and `num` carries numeric values.
///
/// C value struct `BKA11yRequest` exposed as the GC-managed box `A11yRequest`. Scalar and
/// fixed-array fields are read and written through `get_*`/`set_*` accessors; `new()` allocates
/// a zero-initialized box whose memory is reclaimed by the MoonBit GC (there is no manual
/// `free` for these boxes).
///
/// C fields without generated `get_`/`set_` accessors: `text` (C string pointer).
///
/// Where fields are strings, callbacks or C pointers, use the dedicated `*Ops`/manual helpers
/// or string setters documented on `A11yRequest` and related functions (see `A11yRequest`
/// methods in `pkg.generated.mbti`).
#external
pub type A11yRequest

///|
extern "c" fn ffi_A11yRequest_new() -> A11yRequest = "mb_A11yRequest_new"

///|
/// Allocates a zero-initialized `A11yRequest` box wrapping C `BKA11yRequest`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
pub fn A11yRequest::new() -> A11yRequest {
  ffi_A11yRequest_new()
}

///|
#borrow(self)
extern "c" fn ffi_A11yRequest_get_id(self : A11yRequest) -> UInt64 = "mb_A11yRequest_get_id"
///|
#borrow(self)
extern "c" fn ffi_A11yRequest_set_id(self : A11yRequest, v : UInt64) -> Unit = "mb_A11yRequest_set_id"
///|
/// Returns the value of field `id` of `BKA11yRequest`.
///
/// BK_a11y_action: a tree node's id; BK_EV_A11Y_ACTION: the host's key.
///
/// C field type: `uint64_t`.
pub fn A11yRequest::get_id(self : A11yRequest) -> UInt64 {
  ffi_A11yRequest_get_id(self)
}
///|
///|
/// Sets field `id` of `BKA11yRequest` to `v`.
///
/// BK_a11y_action: a tree node's id; BK_EV_A11Y_ACTION: the host's key.
///
/// C field type: `uint64_t`.
pub fn A11yRequest::set_id(self : A11yRequest, v : UInt64) -> Unit {
  ffi_A11yRequest_set_id(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_A11yRequest_get_action(self : A11yRequest) -> Int = "mb_A11yRequest_get_action"
///|
#borrow(self)
extern "c" fn ffi_A11yRequest_set_action(self : A11yRequest, v : Int) -> Unit = "mb_A11yRequest_set_action"
///|
/// Returns the value of field `action` of `BKA11yRequest`.
///
/// BK_A11Y_CLICK ...
pub fn A11yRequest::get_action(self : A11yRequest) -> Int {
  ffi_A11yRequest_get_action(self)
}
///|
///|
/// Sets field `action` of `BKA11yRequest` to `v`.
///
/// BK_A11Y_CLICK ...
pub fn A11yRequest::set_action(self : A11yRequest, v : Int) -> Unit {
  ffi_A11yRequest_set_action(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_A11yRequest_get_num(self : A11yRequest) -> Double = "mb_A11yRequest_get_num"
///|
#borrow(self)
extern "c" fn ffi_A11yRequest_set_num(self : A11yRequest, v : Double) -> Unit = "mb_A11yRequest_set_num"
///|
/// Returns the value of field `num` of `BKA11yRequest`.
pub fn A11yRequest::get_num(self : A11yRequest) -> Double {
  ffi_A11yRequest_get_num(self)
}
///|
///|
/// Sets field `num` of `BKA11yRequest` to `v`.
pub fn A11yRequest::set_num(self : A11yRequest, v : Double) -> Unit {
  ffi_A11yRequest_set_num(self, v)
}

///|
/// Callback table for a native `BKWindow` passed to `BK_window_set_callbacks(win, &cb)`, which
/// copies the struct by value; `data` is an opaque host pointer handed back to every callback
/// (the kit never reads or frees it). Optional callbacks (all invoked on the window loop's UI
/// thread): `on_timer(data, win, id)` for one-shot timers started with `BK_window_timer`;
/// `on_close(data, win)` returns non-zero to allow closing or `0` to keep the window open;
/// `on_frame(data, win)` runs right before rendering a frame requested by
/// `BK_window_request_frame(win, vsync)` so the app can rebuild UI for the exact frame being
/// presented; `on_focus(data, win, active)` reports keyboard focus gained (`1`) or lost (`0`);
/// `hit_test(data, win, x, y)` receives physical-pixel coordinates and returns a
/// `BK_WINDOW_AREA_*` code in a window whose title bar the app draws (`BK_window_wm`
/// `"override"` set to `2`), letting Windows handle window moves, snap layouts and caption
/// buttons (`NULL` leaves the whole window as client area). Keep `data` valid until the
/// callbacks are replaced or the window is freed.
///
/// C value struct `BKWindowCallbacks` exposed as the GC-managed box `WindowCallbacks`. Scalar
/// and fixed-array fields are read and written through `get_*`/`set_*` accessors; `new()`
/// allocates a zero-initialized box whose memory is reclaimed by the MoonBit GC (there is no
/// manual `free` for these boxes).
///
/// C fields without generated `get_`/`set_` accessors: `data` (raw pointer), `on_timer`
/// (callback function pointer), `on_close` (callback function pointer), `on_frame` (callback
/// function pointer), `on_focus` (callback function pointer), `hit_test` (callback function
/// pointer).
///
/// Where fields are strings, callbacks or C pointers, use the dedicated `*Ops`/manual helpers
/// or string setters documented on `WindowCallbacks` and related functions (see
/// `WindowCallbacks` methods in `pkg.generated.mbti`).
#external
pub type WindowCallbacks

///|
extern "c" fn ffi_WindowCallbacks_new() -> WindowCallbacks = "mb_WindowCallbacks_new"

///|
/// Allocates a zero-initialized `WindowCallbacks` box wrapping C `BKWindowCallbacks`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
pub fn WindowCallbacks::new() -> WindowCallbacks {
  ffi_WindowCallbacks_new()
}

///|
/// Process-wide desktop shell event listener table registered via `BK_shell_set_callbacks(&cb)`
/// (copied by value into one global listener slot; passing `NULL` clears it, and each call
/// replaces the previous listener). Its single callback `emit(data, tray, kind, ref, a, b)` is
/// called on the UI thread by the window loop with `data` as opaque caller context: `kind ==
/// BK_EV_CLICK` for a tray icon click (`a` = button 1 left, 2 middle, 3 right; right-click on
/// an icon with a menu opens the menu instead), `BK_EV_DOUBLE` for a tray double-click
/// (Windows), `BK_EV_CALL` for a chosen tray menu item (`ref` is that item's `BKMenuSpec.ref`
/// if set and `a` is its id numbered from 1 in menu order with submenu items after their
/// parent; items with `fn` call `fn` instead), or `BK_EV_ACTIVATE` for a clicked notification
/// (`tray` is `NULL` and `a` is the id returned by `BK_notify`). The caller owns `data` and
/// referenced `BKMenuSpec.ref` lifetimes (nothing is retained or freed by the kit) and should
/// check `BK_shell_features()` (`BK_SHELL_TRAY`, `BK_SHELL_NOTIFY`, etc.) for supported shell
/// features on the current system.
///
/// C value struct `BKShellCallbacks` exposed as the GC-managed box `ShellCallbacks`. Scalar and
/// fixed-array fields are read and written through `get_*`/`set_*` accessors; `new()` allocates
/// a zero-initialized box whose memory is reclaimed by the MoonBit GC (there is no manual
/// `free` for these boxes).
///
/// C fields without generated `get_`/`set_` accessors: `data` (raw pointer), `emit` (callback
/// function pointer).
///
/// Where fields are strings, callbacks or C pointers, use the dedicated `*Ops`/manual helpers
/// or string setters documented on `ShellCallbacks` and related functions (see `ShellCallbacks`
/// methods in `pkg.generated.mbti`).
#external
pub type ShellCallbacks

///|
extern "c" fn ffi_ShellCallbacks_new() -> ShellCallbacks = "mb_ShellCallbacks_new"

///|
/// Allocates a zero-initialized `ShellCallbacks` box wrapping C `BKShellCallbacks`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
pub fn ShellCallbacks::new() -> ShellCallbacks {
  ffi_ShellCallbacks_new()
}

///|
/// Parameter block read by `BK_draw_widget(BuiRaster *r, const BKWidgetDraw *w)` to draw one
/// Blender-style widget directly into a raster outside any `BKContext` (for external toolkits
/// embedding Blender-style controls); callers fill its fields (or `set_*` helpers where bound)
/// and string fields are borrowed pointers only read during `BK_draw_widget`. `kind` selects
/// the widget type (`BK_WIDGET_*`), `state` combines `BK_WS_*` state flags, `corners` combines
/// corner mask bits (`BK_CORNERS_ALL` for a standalone widget) and `align` sets text alignment
/// (`0` left, `1` center, `2` right, `-1` widget default); `rect` (`x, y, w, h`), `clip` (`x0,
/// y0, x1, y1` narrowing the raster's clip, ignored when `x1 <= x0`) and `text_rect` (text
/// placement for `LABEL`/`LIST_ITEM`/`MENU_ITEM`/`DISCLOSURE` where `w <= 0` means widget
/// default) are in raster pixels at `BK_scale()`. `value` holds kind-specific scalars
/// (slider/progress fill factor, number value, `ARROW` direction code, etc.), `color[4]` holds
/// RGBA floats for `SWATCH` color or `LABEL` text color (`color[3]` < 0 selects theme text
/// color), `aux[4]` holds kind-specific extra parameters (such as disclosure triangle center or
/// checkbox box coords), and `text` (UTF-8 label, may be `NULL`) and `text2` (`NUMBER`/`SLIDER`
/// value text drawn right of `text`, `MENU_ITEM` shortcut) supply strings.
///
/// C value struct `BKWidgetDraw` exposed as the GC-managed box `WidgetDraw`. Scalar and
/// fixed-array fields are read and written through `get_*`/`set_*` accessors; `new()` allocates
/// a zero-initialized box whose memory is reclaimed by the MoonBit GC (there is no manual
/// `free` for these boxes).
///
/// C fields without generated `get_`/`set_` accessors: `text` (C string pointer), `text2` (C
/// string pointer).
///
/// Where fields are strings, callbacks or C pointers, use the dedicated `*Ops`/manual helpers
/// or string setters documented on `WidgetDraw` and related functions (see `WidgetDraw` methods
/// in `pkg.generated.mbti`).
#external
pub type WidgetDraw

///|
extern "c" fn ffi_WidgetDraw_new() -> WidgetDraw = "mb_WidgetDraw_new"

///|
/// Allocates a zero-initialized `WidgetDraw` box wrapping C `BKWidgetDraw`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
pub fn WidgetDraw::new() -> WidgetDraw {
  ffi_WidgetDraw_new()
}

///|
#borrow(self)
extern "c" fn ffi_WidgetDraw_get_kind(self : WidgetDraw) -> Int = "mb_WidgetDraw_get_kind"
///|
#borrow(self)
extern "c" fn ffi_WidgetDraw_set_kind(self : WidgetDraw, v : Int) -> Unit = "mb_WidgetDraw_set_kind"
///|
/// Returns the value of field `kind` of `BKWidgetDraw`.
pub fn WidgetDraw::get_kind(self : WidgetDraw) -> Int {
  ffi_WidgetDraw_get_kind(self)
}
///|
///|
/// Sets field `kind` of `BKWidgetDraw` to `v`.
pub fn WidgetDraw::set_kind(self : WidgetDraw, v : Int) -> Unit {
  ffi_WidgetDraw_set_kind(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_WidgetDraw_get_state(self : WidgetDraw) -> Int = "mb_WidgetDraw_get_state"
///|
#borrow(self)
extern "c" fn ffi_WidgetDraw_set_state(self : WidgetDraw, v : Int) -> Unit = "mb_WidgetDraw_set_state"
///|
/// Returns the value of field `state` of `BKWidgetDraw`.
pub fn WidgetDraw::get_state(self : WidgetDraw) -> Int {
  ffi_WidgetDraw_get_state(self)
}
///|
///|
/// Sets field `state` of `BKWidgetDraw` to `v`.
pub fn WidgetDraw::set_state(self : WidgetDraw, v : Int) -> Unit {
  ffi_WidgetDraw_set_state(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_WidgetDraw_get_corners(self : WidgetDraw) -> Int = "mb_WidgetDraw_get_corners"
///|
#borrow(self)
extern "c" fn ffi_WidgetDraw_set_corners(self : WidgetDraw, v : Int) -> Unit = "mb_WidgetDraw_set_corners"
///|
/// Returns the value of field `corners` of `BKWidgetDraw`.
pub fn WidgetDraw::get_corners(self : WidgetDraw) -> Int {
  ffi_WidgetDraw_get_corners(self)
}
///|
///|
/// Sets field `corners` of `BKWidgetDraw` to `v`.
pub fn WidgetDraw::set_corners(self : WidgetDraw, v : Int) -> Unit {
  ffi_WidgetDraw_set_corners(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_WidgetDraw_get_align(self : WidgetDraw) -> Int = "mb_WidgetDraw_get_align"
///|
#borrow(self)
extern "c" fn ffi_WidgetDraw_set_align(self : WidgetDraw, v : Int) -> Unit = "mb_WidgetDraw_set_align"
///|
/// Returns the value of field `align` of `BKWidgetDraw`.
///
/// Text alignment: 0 left, 1 center, 2 right; -1 the widget's own.
pub fn WidgetDraw::get_align(self : WidgetDraw) -> Int {
  ffi_WidgetDraw_get_align(self)
}
///|
///|
/// Sets field `align` of `BKWidgetDraw` to `v`.
///
/// Text alignment: 0 left, 1 center, 2 right; -1 the widget's own.
pub fn WidgetDraw::set_align(self : WidgetDraw, v : Int) -> Unit {
  ffi_WidgetDraw_set_align(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_WidgetDraw_get_rect(self : WidgetDraw, i : Int) -> Float = "mb_WidgetDraw_get_rect"
///|
#borrow(self)
extern "c" fn ffi_WidgetDraw_set_rect(self : WidgetDraw, i : Int, v : Float) -> Unit = "mb_WidgetDraw_set_rect"
///|
/// Reads element `i` of array field `rect` (length 4) of `BKWidgetDraw`; out-of-range `i`
/// returns zero.
///
/// X, y, w, h.
pub fn WidgetDraw::get_rect(self : WidgetDraw, i : Int) -> Float {
  ffi_WidgetDraw_get_rect(self, i)
}
///|
///|
/// Sets element `i` of array field `rect` (length 4) of `BKWidgetDraw`; out-of-range `i` is
/// ignored.
///
/// X, y, w, h.
pub fn WidgetDraw::set_rect(self : WidgetDraw, i : Int, v : Float) -> Unit {
  ffi_WidgetDraw_set_rect(self, i, v)
}

///|
#borrow(self)
extern "c" fn ffi_WidgetDraw_get_clip(self : WidgetDraw, i : Int) -> Float = "mb_WidgetDraw_get_clip"
///|
#borrow(self)
extern "c" fn ffi_WidgetDraw_set_clip(self : WidgetDraw, i : Int, v : Float) -> Unit = "mb_WidgetDraw_set_clip"
///|
/// Reads element `i` of array field `clip` (length 4) of `BKWidgetDraw`; out-of-range `i`
/// returns zero.
///
/// X0, y0, x1, y1 narrowing the raster's clip; x1 <= x0: none.
pub fn WidgetDraw::get_clip(self : WidgetDraw, i : Int) -> Float {
  ffi_WidgetDraw_get_clip(self, i)
}
///|
///|
/// Sets element `i` of array field `clip` (length 4) of `BKWidgetDraw`; out-of-range `i` is
/// ignored.
///
/// X0, y0, x1, y1 narrowing the raster's clip; x1 <= x0: none.
pub fn WidgetDraw::set_clip(self : WidgetDraw, i : Int, v : Float) -> Unit {
  ffi_WidgetDraw_set_clip(self, i, v)
}

///|
#borrow(self)
extern "c" fn ffi_WidgetDraw_get_text_rect(self : WidgetDraw, i : Int) -> Float = "mb_WidgetDraw_get_text_rect"
///|
#borrow(self)
extern "c" fn ffi_WidgetDraw_set_text_rect(self : WidgetDraw, i : Int, v : Float) -> Unit = "mb_WidgetDraw_set_text_rect"
///|
/// Reads element `i` of array field `text_rect` (length 4) of `BKWidgetDraw`; out-of-range `i`
/// returns zero.
///
/// Where text goes for LABEL / LIST_ITEM / MENU_ITEM / DISCLOSURE;.
pub fn WidgetDraw::get_text_rect(self : WidgetDraw, i : Int) -> Float {
  ffi_WidgetDraw_get_text_rect(self, i)
}
///|
///|
/// Sets element `i` of array field `text_rect` (length 4) of `BKWidgetDraw`; out-of-range `i`
/// is ignored.
///
/// Where text goes for LABEL / LIST_ITEM / MENU_ITEM / DISCLOSURE;.
pub fn WidgetDraw::set_text_rect(self : WidgetDraw, i : Int, v : Float) -> Unit {
  ffi_WidgetDraw_set_text_rect(self, i, v)
}

///|
#borrow(self)
extern "c" fn ffi_WidgetDraw_get_value(self : WidgetDraw) -> Float = "mb_WidgetDraw_get_value"
///|
#borrow(self)
extern "c" fn ffi_WidgetDraw_set_value(self : WidgetDraw, v : Float) -> Unit = "mb_WidgetDraw_set_value"
///|
/// Returns the value of field `value` of `BKWidgetDraw`.
pub fn WidgetDraw::get_value(self : WidgetDraw) -> Float {
  ffi_WidgetDraw_get_value(self)
}
///|
///|
/// Sets field `value` of `BKWidgetDraw` to `v`.
pub fn WidgetDraw::set_value(self : WidgetDraw, v : Float) -> Unit {
  ffi_WidgetDraw_set_value(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_WidgetDraw_get_color(self : WidgetDraw, i : Int) -> Float = "mb_WidgetDraw_get_color"
///|
#borrow(self)
extern "c" fn ffi_WidgetDraw_set_color(self : WidgetDraw, i : Int, v : Float) -> Unit = "mb_WidgetDraw_set_color"
///|
/// Reads element `i` of array field `color` (length 4) of `BKWidgetDraw`; out-of-range `i`
/// returns zero.
///
/// SWATCH color; LABEL text color (a < 0: theme).
pub fn WidgetDraw::get_color(self : WidgetDraw, i : Int) -> Float {
  ffi_WidgetDraw_get_color(self, i)
}
///|
///|
/// Sets element `i` of array field `color` (length 4) of `BKWidgetDraw`; out-of-range `i` is
/// ignored.
///
/// SWATCH color; LABEL text color (a < 0: theme).
pub fn WidgetDraw::set_color(self : WidgetDraw, i : Int, v : Float) -> Unit {
  ffi_WidgetDraw_set_color(self, i, v)
}

///|
#borrow(self)
extern "c" fn ffi_WidgetDraw_get_aux(self : WidgetDraw, i : Int) -> Float = "mb_WidgetDraw_get_aux"
///|
#borrow(self)
extern "c" fn ffi_WidgetDraw_set_aux(self : WidgetDraw, i : Int, v : Float) -> Unit = "mb_WidgetDraw_set_aux"
///|
/// Reads element `i` of array field `aux` (length 4) of `BKWidgetDraw`; out-of-range `i`
/// returns zero.
pub fn WidgetDraw::get_aux(self : WidgetDraw, i : Int) -> Float {
  ffi_WidgetDraw_get_aux(self, i)
}
///|
///|
/// Sets element `i` of array field `aux` (length 4) of `BKWidgetDraw`; out-of-range `i` is
/// ignored.
pub fn WidgetDraw::set_aux(self : WidgetDraw, i : Int, v : Float) -> Unit {
  ffi_WidgetDraw_set_aux(self, i, v)
}

///|
/// Compact value-type description of an easing curve used by the BUI animation engine
/// (`BUI_anim.h`), passed by value in `BKMotionVars.ease` and pointed to per track segment by
/// `BKTrack.eases`, and evaluated via `BK_ease_eval(&e, t)` for `t` in `0..1` (curves continue
/// outside that interval). Populate it with `BK_ease_parse(name, &e)` (GSAP, Motion, CSS and
/// Blender names, case-insensitive; returns 0 and writes linear on unknown name or full pool),
/// `BK_ease_bezier(x1, y1, x2, y2)`, `BK_ease_points` or `BK_ease_path`, or by setting fields
/// directly: `kind` is `BK_EASE_*`, `mode` is
/// `BK_EASE_IN`/`BK_EASE_OUT`/`BK_EASE_IN_OUT`/`BK_EASE_AS_IS` (base curves only; whole curves
/// such as bezier, steps and tables are used as-is), `table` is an ease-pool table index (`0`
/// means none, used by `BK_EASE_TABLE`), and `p[4]` holds curve parameters (such as
/// `BK_EASE_POWER` exponent in `p[0]`, `BK_EASE_ELASTIC` amplitude and period in `p[0]`/`p[1]`,
/// `BK_EASE_BEZIER` four control coordinates, and `BK_EASE_STEPS` step count plus `BK_STEPS_*`
/// position). Sampled or point curve tables live in a shared content-addressed ease pool capped
/// at `BK_EASE_POOL_MAX` tables, so `BKEase` itself owns no heap memory or pointers and needs
/// no cleanup.
///
/// C value struct `BKEase` exposed as the GC-managed box `Ease`. Scalar and fixed-array fields
/// are read and written through `get_*`/`set_*` accessors; `new()` allocates a zero-initialized
/// box whose memory is reclaimed by the MoonBit GC (there is no manual `free` for these boxes).
#external
pub type Ease

///|
extern "c" fn ffi_Ease_new() -> Ease = "mb_Ease_new"

///|
/// Allocates a zero-initialized `Ease` box wrapping C `BKEase`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
pub fn Ease::new() -> Ease {
  ffi_Ease_new()
}

///|
#borrow(self)
extern "c" fn ffi_Ease_get_kind(self : Ease) -> Int = "mb_Ease_get_kind"
///|
#borrow(self)
extern "c" fn ffi_Ease_set_kind(self : Ease, v : Int) -> Unit = "mb_Ease_set_kind"
///|
/// Returns the value of field `kind` of `BKEase`.
///
/// BK_EASE_*.
///
/// C field type: `uint8_t`.
pub fn Ease::get_kind(self : Ease) -> Int {
  ffi_Ease_get_kind(self)
}
///|
///|
/// Sets field `kind` of `BKEase` to `v`.
///
/// BK_EASE_*.
///
/// C field type: `uint8_t`.
pub fn Ease::set_kind(self : Ease, v : Int) -> Unit {
  ffi_Ease_set_kind(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Ease_get_mode(self : Ease) -> Int = "mb_Ease_get_mode"
///|
#borrow(self)
extern "c" fn ffi_Ease_set_mode(self : Ease, v : Int) -> Unit = "mb_Ease_set_mode"
///|
/// Returns the value of field `mode` of `BKEase`.
///
/// BK_EASE_IN .. AS_IS.
///
/// C field type: `uint8_t`.
pub fn Ease::get_mode(self : Ease) -> Int {
  ffi_Ease_get_mode(self)
}
///|
///|
/// Sets field `mode` of `BKEase` to `v`.
///
/// BK_EASE_IN .. AS_IS.
///
/// C field type: `uint8_t`.
pub fn Ease::set_mode(self : Ease, v : Int) -> Unit {
  ffi_Ease_set_mode(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Ease_get_table(self : Ease) -> Int = "mb_Ease_get_table"
///|
#borrow(self)
extern "c" fn ffi_Ease_set_table(self : Ease, v : Int) -> Unit = "mb_Ease_set_table"
///|
/// Returns the value of field `table` of `BKEase`.
///
/// A sampled curve or points in the ease pool (0: none).
///
/// C field type: `uint16_t`.
pub fn Ease::get_table(self : Ease) -> Int {
  ffi_Ease_get_table(self)
}
///|
///|
/// Sets field `table` of `BKEase` to `v`.
///
/// A sampled curve or points in the ease pool (0: none).
///
/// C field type: `uint16_t`.
pub fn Ease::set_table(self : Ease, v : Int) -> Unit {
  ffi_Ease_set_table(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Ease_get_p(self : Ease, i : Int) -> Float = "mb_Ease_get_p"
///|
#borrow(self)
extern "c" fn ffi_Ease_set_p(self : Ease, i : Int, v : Float) -> Unit = "mb_Ease_set_p"
///|
/// Reads element `i` of array field `p` (length 4) of `BKEase`; out-of-range `i` returns zero.
pub fn Ease::get_p(self : Ease, i : Int) -> Float {
  ffi_Ease_get_p(self, i)
}
///|
///|
/// Sets element `i` of array field `p` (length 4) of `BKEase`; out-of-range `i` is ignored.
pub fn Ease::set_p(self : Ease, i : Int, v : Float) -> Unit {
  ffi_Ease_set_p(self, i, v)
}

///|
/// \name Springs and inertia (Motion's, in closed form)
///
/// C value struct `BKSpring` exposed as the GC-managed box `Spring`. Scalar and fixed-array
/// fields are read and written through `get_*`/`set_*` accessors; `new()` allocates a
/// zero-initialized box whose memory is reclaimed by the MoonBit GC (there is no manual `free`
/// for these boxes).
#external
pub type Spring

///|
extern "c" fn ffi_Spring_new() -> Spring = "mb_Spring_new"

///|
/// Allocates a zero-initialized `Spring` box wrapping C `BKSpring`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
pub fn Spring::new() -> Spring {
  ffi_Spring_new()
}

///|
#borrow(self)
extern "c" fn ffi_Spring_get_stiffness(self : Spring) -> Float = "mb_Spring_get_stiffness"
///|
#borrow(self)
extern "c" fn ffi_Spring_set_stiffness(self : Spring, v : Float) -> Unit = "mb_Spring_set_stiffness"
///|
/// Returns the value of field `stiffness` of `BKSpring`.
///
/// Default value: `100`.
pub fn Spring::get_stiffness(self : Spring) -> Float {
  ffi_Spring_get_stiffness(self)
}
///|
///|
/// Sets field `stiffness` of `BKSpring` to `v`.
///
/// Default value: `100`.
pub fn Spring::set_stiffness(self : Spring, v : Float) -> Unit {
  ffi_Spring_set_stiffness(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Spring_get_damping(self : Spring) -> Float = "mb_Spring_get_damping"
///|
#borrow(self)
extern "c" fn ffi_Spring_set_damping(self : Spring, v : Float) -> Unit = "mb_Spring_set_damping"
///|
/// Returns the value of field `damping` of `BKSpring`.
///
/// Default value: `10`.
pub fn Spring::get_damping(self : Spring) -> Float {
  ffi_Spring_get_damping(self)
}
///|
///|
/// Sets field `damping` of `BKSpring` to `v`.
///
/// Default value: `10`.
pub fn Spring::set_damping(self : Spring, v : Float) -> Unit {
  ffi_Spring_set_damping(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Spring_get_mass(self : Spring) -> Float = "mb_Spring_get_mass"
///|
#borrow(self)
extern "c" fn ffi_Spring_set_mass(self : Spring, v : Float) -> Unit = "mb_Spring_set_mass"
///|
/// Returns the value of field `mass` of `BKSpring`.
///
/// Default value: `1`.
pub fn Spring::get_mass(self : Spring) -> Float {
  ffi_Spring_get_mass(self)
}
///|
///|
/// Sets field `mass` of `BKSpring` to `v`.
///
/// Default value: `1`.
pub fn Spring::set_mass(self : Spring, v : Float) -> Unit {
  ffi_Spring_set_mass(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Spring_get_velocity(self : Spring) -> Float = "mb_Spring_get_velocity"
///|
#borrow(self)
extern "c" fn ffi_Spring_set_velocity(self : Spring, v : Float) -> Unit = "mb_Spring_set_velocity"
///|
/// Returns the value of field `velocity` of `BKSpring`.
///
/// Units per second at the start.
pub fn Spring::get_velocity(self : Spring) -> Float {
  ffi_Spring_get_velocity(self)
}
///|
///|
/// Sets field `velocity` of `BKSpring` to `v`.
///
/// Units per second at the start.
pub fn Spring::set_velocity(self : Spring, v : Float) -> Unit {
  ffi_Spring_set_velocity(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Spring_get_rest_delta(self : Spring) -> Float = "mb_Spring_get_rest_delta"
///|
#borrow(self)
extern "c" fn ffi_Spring_set_rest_delta(self : Spring, v : Float) -> Unit = "mb_Spring_set_rest_delta"
///|
/// Returns the value of field `rest_delta` of `BKSpring`.
///
/// Settled within these (0: Motion's defaults for the distance).
pub fn Spring::get_rest_delta(self : Spring) -> Float {
  ffi_Spring_get_rest_delta(self)
}
///|
///|
/// Sets field `rest_delta` of `BKSpring` to `v`.
///
/// Settled within these (0: Motion's defaults for the distance).
pub fn Spring::set_rest_delta(self : Spring, v : Float) -> Unit {
  ffi_Spring_set_rest_delta(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Spring_get_rest_speed(self : Spring) -> Float = "mb_Spring_get_rest_speed"
///|
#borrow(self)
extern "c" fn ffi_Spring_set_rest_speed(self : Spring, v : Float) -> Unit = "mb_Spring_set_rest_speed"
///|
/// Returns the value of field `rest_speed` of `BKSpring`.
///
/// Settled within these (0: Motion's defaults for the distance).
pub fn Spring::get_rest_speed(self : Spring) -> Float {
  ffi_Spring_get_rest_speed(self)
}
///|
///|
/// Sets field `rest_speed` of `BKSpring` to `v`.
///
/// Settled within these (0: Motion's defaults for the distance).
pub fn Spring::set_rest_speed(self : Spring, v : Float) -> Unit {
  ffi_Spring_set_rest_speed(self, v)
}

///|
/// Physics parameters for Motion-style inertia (decay from an initial velocity plus a spring
/// bounce at optional bounds), stored in `BKMotionVars.inertia` and used for tween tracks when
/// `BKMotionVars.kind` is `BK_MOTION_INERTIA_KIND` (passed via `BK_tween`). `velocity` is
/// initial speed in units per second (when `0`, the motion inherits velocity handed over from
/// an interrupted motion on that property), `power` (default 0.8) scales initial velocity into
/// the decay amplitude (`target = start + power * velocity`), `time_constant` (default 0.325 s)
/// is the exponential decay time constant, `min`/`max` are bounds (`min > max` means
/// unbounded), `bounce_stiffness` (500) and `bounce_damping` (10) configure the spring at a
/// bound, and `rest_delta` (0.5) is the settle threshold. Initialize with
/// `BK_inertia_default(velocity)` and then adjust fields rather than zero-initializing: the
/// engine only substitutes defaults for NaN or infinity, so a zeroed struct keeps `min == max
/// == 0` (a fixed bound at zero) and gets `time_constant` clamped to a tiny 0.001 s value.
///
/// C value struct `BKInertia` exposed as the GC-managed box `Inertia`. Scalar and fixed-array
/// fields are read and written through `get_*`/`set_*` accessors; `new()` allocates a
/// zero-initialized box whose memory is reclaimed by the MoonBit GC (there is no manual `free`
/// for these boxes).
#external
pub type Inertia

///|
extern "c" fn ffi_Inertia_new() -> Inertia = "mb_Inertia_new"

///|
/// Allocates a zero-initialized `Inertia` box wrapping C `BKInertia`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
///
/// Physics note: all-zero inertia fields are finite so C keeps them (zero bounds and tiny time
/// constant). Prefer `inertia_default(velocity)` and then adjust fields.
pub fn Inertia::new() -> Inertia {
  ffi_Inertia_new()
}

///|
#borrow(self)
extern "c" fn ffi_Inertia_get_velocity(self : Inertia) -> Float = "mb_Inertia_get_velocity"
///|
#borrow(self)
extern "c" fn ffi_Inertia_set_velocity(self : Inertia, v : Float) -> Unit = "mb_Inertia_set_velocity"
///|
/// Returns the value of field `velocity` of `BKInertia`.
///
/// Units per second.
pub fn Inertia::get_velocity(self : Inertia) -> Float {
  ffi_Inertia_get_velocity(self)
}
///|
///|
/// Sets field `velocity` of `BKInertia` to `v`.
///
/// Units per second.
pub fn Inertia::set_velocity(self : Inertia, v : Float) -> Unit {
  ffi_Inertia_set_velocity(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Inertia_get_power(self : Inertia) -> Float = "mb_Inertia_get_power"
///|
#borrow(self)
extern "c" fn ffi_Inertia_set_power(self : Inertia, v : Float) -> Unit = "mb_Inertia_set_power"
///|
/// Returns the value of field `power` of `BKInertia`.
///
/// Default value: `0.8`.
pub fn Inertia::get_power(self : Inertia) -> Float {
  ffi_Inertia_get_power(self)
}
///|
///|
/// Sets field `power` of `BKInertia` to `v`.
///
/// Default value: `0.8`.
pub fn Inertia::set_power(self : Inertia, v : Float) -> Unit {
  ffi_Inertia_set_power(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Inertia_get_time_constant(self : Inertia) -> Float = "mb_Inertia_get_time_constant"
///|
#borrow(self)
extern "c" fn ffi_Inertia_set_time_constant(self : Inertia, v : Float) -> Unit = "mb_Inertia_set_time_constant"
///|
/// Returns the value of field `time_constant` of `BKInertia`.
///
/// 0.325 s.
pub fn Inertia::get_time_constant(self : Inertia) -> Float {
  ffi_Inertia_get_time_constant(self)
}
///|
///|
/// Sets field `time_constant` of `BKInertia` to `v`.
///
/// 0.325 s.
pub fn Inertia::set_time_constant(self : Inertia, v : Float) -> Unit {
  ffi_Inertia_set_time_constant(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Inertia_get_min(self : Inertia) -> Float = "mb_Inertia_get_min"
///|
#borrow(self)
extern "c" fn ffi_Inertia_set_min(self : Inertia, v : Float) -> Unit = "mb_Inertia_set_min"
///|
/// Returns the value of field `min` of `BKInertia`.
///
/// Bounds (min > max: none).
pub fn Inertia::get_min(self : Inertia) -> Float {
  ffi_Inertia_get_min(self)
}
///|
///|
/// Sets field `min` of `BKInertia` to `v`.
///
/// Bounds (min > max: none).
pub fn Inertia::set_min(self : Inertia, v : Float) -> Unit {
  ffi_Inertia_set_min(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Inertia_get_max(self : Inertia) -> Float = "mb_Inertia_get_max"
///|
#borrow(self)
extern "c" fn ffi_Inertia_set_max(self : Inertia, v : Float) -> Unit = "mb_Inertia_set_max"
///|
/// Returns the value of field `max` of `BKInertia`.
///
/// Bounds (min > max: none).
pub fn Inertia::get_max(self : Inertia) -> Float {
  ffi_Inertia_get_max(self)
}
///|
///|
/// Sets field `max` of `BKInertia` to `v`.
///
/// Bounds (min > max: none).
pub fn Inertia::set_max(self : Inertia, v : Float) -> Unit {
  ffi_Inertia_set_max(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Inertia_get_bounce_stiffness(self : Inertia) -> Float = "mb_Inertia_get_bounce_stiffness"
///|
#borrow(self)
extern "c" fn ffi_Inertia_set_bounce_stiffness(self : Inertia, v : Float) -> Unit = "mb_Inertia_set_bounce_stiffness"
///|
/// Returns the value of field `bounce_stiffness` of `BKInertia`.
///
/// The spring at a bound: 500, 10.
pub fn Inertia::get_bounce_stiffness(self : Inertia) -> Float {
  ffi_Inertia_get_bounce_stiffness(self)
}
///|
///|
/// Sets field `bounce_stiffness` of `BKInertia` to `v`.
///
/// The spring at a bound: 500, 10.
pub fn Inertia::set_bounce_stiffness(self : Inertia, v : Float) -> Unit {
  ffi_Inertia_set_bounce_stiffness(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Inertia_get_bounce_damping(self : Inertia) -> Float = "mb_Inertia_get_bounce_damping"
///|
#borrow(self)
extern "c" fn ffi_Inertia_set_bounce_damping(self : Inertia, v : Float) -> Unit = "mb_Inertia_set_bounce_damping"
///|
/// Returns the value of field `bounce_damping` of `BKInertia`.
///
/// The spring at a bound: 500, 10.
pub fn Inertia::get_bounce_damping(self : Inertia) -> Float {
  ffi_Inertia_get_bounce_damping(self)
}
///|
///|
/// Sets field `bounce_damping` of `BKInertia` to `v`.
///
/// The spring at a bound: 500, 10.
pub fn Inertia::set_bounce_damping(self : Inertia, v : Float) -> Unit {
  ffi_Inertia_set_bounce_damping(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Inertia_get_rest_delta(self : Inertia) -> Float = "mb_Inertia_get_rest_delta"
///|
#borrow(self)
extern "c" fn ffi_Inertia_set_rest_delta(self : Inertia, v : Float) -> Unit = "mb_Inertia_set_rest_delta"
///|
/// Returns the value of field `rest_delta` of `BKInertia`.
///
/// Default value: `0.5`.
pub fn Inertia::get_rest_delta(self : Inertia) -> Float {
  ffi_Inertia_get_rest_delta(self)
}
///|
///|
/// Sets field `rest_delta` of `BKInertia` to `v`.
///
/// Default value: `0.5`.
pub fn Inertia::set_rest_delta(self : Inertia, v : Float) -> Unit {
  ffi_Inertia_set_rest_delta(self, v)
}

///|
/// What gets animated: an object of a class that reads and writes properties by id.
///
/// C value struct `BKAnimClass` exposed as the GC-managed box `AnimClass`. Scalar and
/// fixed-array fields are read and written through `get_*`/`set_*` accessors; `new()` allocates
/// a zero-initialized box whose memory is reclaimed by the MoonBit GC (there is no manual
/// `free` for these boxes).
///
/// C fields without generated `get_`/`set_` accessors: `get` (callback function pointer), `set`
/// (callback function pointer), `retain` (callback function pointer), `release` (callback
/// function pointer).
///
/// Where fields are strings, callbacks or C pointers, use the dedicated `*Ops`/manual helpers
/// or string setters documented on `AnimClass` and related functions (see `AnimClass` methods
/// in `pkg.generated.mbti`).
#external
pub type AnimClass

///|
extern "c" fn ffi_AnimClass_new() -> AnimClass = "mb_AnimClass_new"

///|
/// Allocates a zero-initialized `AnimClass` box wrapping C `BKAnimClass`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
pub fn AnimClass::new() -> AnimClass {
  ffi_AnimClass_new()
}

///|
/// One property's keyframes in a tween.
///
/// C value struct `BKTrack` exposed as the GC-managed box `Track`. Scalar and fixed-array
/// fields are read and written through `get_*`/`set_*` accessors; `new()` allocates a
/// zero-initialized box whose memory is reclaimed by the MoonBit GC (there is no manual `free`
/// for these boxes).
///
/// C fields without generated `get_`/`set_` accessors: `values` (raw pointer), `current` (raw
/// pointer), `rel` (raw pointer), `times` (raw pointer), `eases` (raw pointer).
///
/// Where fields are strings, callbacks or C pointers, use the dedicated `*Ops`/manual helpers
/// or string setters documented on `Track` and related functions (see `Track` methods in
/// `pkg.generated.mbti`).
#external
pub type Track

///|
extern "c" fn ffi_Track_new() -> Track = "mb_Track_new"

///|
/// Allocates a zero-initialized `Track` box wrapping C `BKTrack`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
pub fn Track::new() -> Track {
  ffi_Track_new()
}

///|
#borrow(self)
extern "c" fn ffi_Track_get_prop(self : Track) -> Int = "mb_Track_get_prop"
///|
#borrow(self)
extern "c" fn ffi_Track_set_prop(self : Track, v : Int) -> Unit = "mb_Track_set_prop"
///|
/// Returns the value of field `prop` of `BKTrack`.
///
/// BK_anim_prop.
pub fn Track::get_prop(self : Track) -> Int {
  ffi_Track_get_prop(self)
}
///|
///|
/// Sets field `prop` of `BKTrack` to `v`.
///
/// BK_anim_prop.
pub fn Track::set_prop(self : Track, v : Int) -> Unit {
  ffi_Track_set_prop(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Track_get_n(self : Track) -> Int = "mb_Track_get_n"
///|
#borrow(self)
extern "c" fn ffi_Track_set_n(self : Track, v : Int) -> Unit = "mb_Track_set_n"
///|
/// Returns the value of field `n` of `BKTrack`.
///
/// Numbers per value: 1, or 4 for colors.
pub fn Track::get_n(self : Track) -> Int {
  ffi_Track_get_n(self)
}
///|
///|
/// Sets field `n` of `BKTrack` to `v`.
///
/// Numbers per value: 1, or 4 for colors.
pub fn Track::set_n(self : Track, v : Int) -> Unit {
  ffi_Track_set_n(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Track_get_nkeys(self : Track) -> Int = "mb_Track_get_nkeys"
///|
#borrow(self)
extern "c" fn ffi_Track_set_nkeys(self : Track, v : Int) -> Unit = "mb_Track_set_nkeys"
///|
/// Returns the value of field `nkeys` of `BKTrack`.
///
/// Values: 1 (to), 2 (from, to) or more (keyframes).
pub fn Track::get_nkeys(self : Track) -> Int {
  ffi_Track_get_nkeys(self)
}
///|
///|
/// Sets field `nkeys` of `BKTrack` to `v`.
///
/// Values: 1 (to), 2 (from, to) or more (keyframes).
pub fn Track::set_nkeys(self : Track, v : Int) -> Unit {
  ffi_Track_set_nkeys(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Track_get_unit(self : Track) -> Int = "mb_Track_get_unit"
///|
#borrow(self)
extern "c" fn ffi_Track_set_unit(self : Track, v : Int) -> Unit = "mb_Track_set_unit"
///|
/// Returns the value of field `unit` of `BKTrack`.
///
/// BK_UNIT_* of the values.
pub fn Track::get_unit(self : Track) -> Int {
  ffi_Track_get_unit(self)
}
///|
///|
/// Sets field `unit` of `BKTrack` to `v`.
///
/// BK_UNIT_* of the values.
pub fn Track::set_unit(self : Track, v : Int) -> Unit {
  ffi_Track_set_unit(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Track_get_from(self : Track) -> Int = "mb_Track_get_from"
///|
#borrow(self)
extern "c" fn ffi_Track_set_from(self : Track, v : Int) -> Unit = "mb_Track_set_from"
///|
/// Returns the value of field `from` of `BKTrack`.
///
/// 1: values[0..] are where it starts and it goes to the current value (gsap.from).
pub fn Track::get_from(self : Track) -> Int {
  ffi_Track_get_from(self)
}
///|
///|
/// Sets field `from` of `BKTrack` to `v`.
///
/// 1: values[0..] are where it starts and it goes to the current value (gsap.from).
pub fn Track::set_from(self : Track, v : Int) -> Unit {
  ffi_Track_set_from(self, v)
}

///|
/// Configuration struct controlling a motion (tween or timeline) created by `BK_tween(cls, obj,
/// tracks, ntracks, &vars)` or `BK_timeline(&vars)` (passing `NULL` for `vars` gives `BK_tween`
/// `BK_motion_vars_default()` defaults). Fields cover timing and playback (`duration` and
/// `delay` in seconds, negative `delay` starts partway; `repeat` with `-1` for forever clamped
/// to `BK_MOTION_MAX_REPEAT` via `BK_motion_clamp_repeat`, `repeat_delay` in seconds, `yoyo`,
/// `time_scale` multiplier default 1, `paused`, `reversed`), curve and physics selection
/// (`ease` of type `BKEase` default `power1.out`, `kind` as `BK_MOTION_*_KIND` with nested
/// `spring` `BKSpring` and `inertia` `BKInertia` used when kind is physics, `overwrite` as
/// `BK_OVERWRITE_*` defaulting to `BK_OVERWRITE_AUTO`, and `immediate` to render right away as
/// in gsap `from`/`set`), and callbacks (`on` of type `BKMotionFn` called as `on(m, event,
/// data)` with a single `BK_EV_MOTION_*` event selected by bitmask `events`, plus opaque `data`
/// and optional `free_data(data)` destructor). Prefer starting from `BK_motion_vars_default()`
/// and editing fields, because `new()` zero-init keeps finite zeros rather than defaults (a
/// zeroed `time_scale` does become 1, but `duration`, `ease` and `overwrite` stay zero); `on`
/// runs on the UI thread, the motion takes ownership of `data` and calls `free_data(data)` both
/// when freed and when `BK_tween` rejects invalid tracks (do not free `data` yourself after
/// passing it), and `BK_motion_vars_check` normalizes times in place or returns 0 on
/// NaN/infinite values.
///
/// C value struct `BKMotionVars` exposed as the GC-managed box `MotionVars`. Scalar and
/// fixed-array fields are read and written through `get_*`/`set_*` accessors; `new()` allocates
/// a zero-initialized box whose memory is reclaimed by the MoonBit GC (there is no manual
/// `free` for these boxes).
///
/// C fields without generated `get_`/`set_` accessors: `on` (unsupported field type
/// `BKMotionFn`), `data` (raw pointer), `free_data` (callback function pointer).
///
/// Where fields are strings, callbacks or C pointers, use the dedicated `*Ops`/manual helpers
/// or string setters documented on `MotionVars` and related functions (see `MotionVars` methods
/// in `pkg.generated.mbti`).
#external
pub type MotionVars

///|
extern "c" fn ffi_MotionVars_new() -> MotionVars = "mb_MotionVars_new"

///|
/// Allocates a zero-initialized `MotionVars` box wrapping C `BKMotionVars`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
///
/// Defaults note: zero-init leaves `duration`/`ease`/`overwrite` at 0. Prefer
/// `motion_vars_default()` and then adjust fields (or pass default vars to tween/timeline
/// APIs).
pub fn MotionVars::new() -> MotionVars {
  ffi_MotionVars_new()
}

///|
#borrow(self)
extern "c" fn ffi_MotionVars_get_duration(self : MotionVars) -> Double = "mb_MotionVars_get_duration"
///|
#borrow(self)
extern "c" fn ffi_MotionVars_set_duration(self : MotionVars, v : Double) -> Unit = "mb_MotionVars_set_duration"
///|
/// Returns the value of field `duration` of `BKMotionVars`.
///
/// Seconds (0.5); springs and inertia compute theirs.
pub fn MotionVars::get_duration(self : MotionVars) -> Double {
  ffi_MotionVars_get_duration(self)
}
///|
///|
/// Sets field `duration` of `BKMotionVars` to `v`.
///
/// Seconds (0.5); springs and inertia compute theirs.
pub fn MotionVars::set_duration(self : MotionVars, v : Double) -> Unit {
  ffi_MotionVars_set_duration(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_MotionVars_get_delay(self : MotionVars) -> Double = "mb_MotionVars_get_delay"
///|
#borrow(self)
extern "c" fn ffi_MotionVars_set_delay(self : MotionVars, v : Double) -> Unit = "mb_MotionVars_set_delay"
///|
/// Returns the value of field `delay` of `BKMotionVars`.
///
/// Seconds before it starts (negative: it starts that far in).
pub fn MotionVars::get_delay(self : MotionVars) -> Double {
  ffi_MotionVars_get_delay(self)
}
///|
///|
/// Sets field `delay` of `BKMotionVars` to `v`.
///
/// Seconds before it starts (negative: it starts that far in).
pub fn MotionVars::set_delay(self : MotionVars, v : Double) -> Unit {
  ffi_MotionVars_set_delay(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_MotionVars_get_repeat(self : MotionVars) -> Int = "mb_MotionVars_get_repeat"
///|
#borrow(self)
extern "c" fn ffi_MotionVars_set_repeat(self : MotionVars, v : Int) -> Unit = "mb_MotionVars_set_repeat"
///|
/// Returns the value of field `repeat` of `BKMotionVars`.
///
/// -1 forever; else at most BK_MOTION_MAX_REPEAT.
pub fn MotionVars::get_repeat(self : MotionVars) -> Int {
  ffi_MotionVars_get_repeat(self)
}
///|
///|
/// Sets field `repeat` of `BKMotionVars` to `v`.
///
/// -1 forever; else at most BK_MOTION_MAX_REPEAT.
pub fn MotionVars::set_repeat(self : MotionVars, v : Int) -> Unit {
  ffi_MotionVars_set_repeat(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_MotionVars_get_repeat_delay(self : MotionVars) -> Double = "mb_MotionVars_get_repeat_delay"
///|
#borrow(self)
extern "c" fn ffi_MotionVars_set_repeat_delay(self : MotionVars, v : Double) -> Unit = "mb_MotionVars_set_repeat_delay"
///|
/// Returns the value of field `repeat_delay` of `BKMotionVars`.
pub fn MotionVars::get_repeat_delay(self : MotionVars) -> Double {
  ffi_MotionVars_get_repeat_delay(self)
}
///|
///|
/// Sets field `repeat_delay` of `BKMotionVars` to `v`.
pub fn MotionVars::set_repeat_delay(self : MotionVars, v : Double) -> Unit {
  ffi_MotionVars_set_repeat_delay(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_MotionVars_get_yoyo(self : MotionVars) -> Int = "mb_MotionVars_get_yoyo"
///|
#borrow(self)
extern "c" fn ffi_MotionVars_set_yoyo(self : MotionVars, v : Int) -> Unit = "mb_MotionVars_set_yoyo"
///|
/// Returns the value of field `yoyo` of `BKMotionVars`.
pub fn MotionVars::get_yoyo(self : MotionVars) -> Int {
  ffi_MotionVars_get_yoyo(self)
}
///|
///|
/// Sets field `yoyo` of `BKMotionVars` to `v`.
pub fn MotionVars::set_yoyo(self : MotionVars, v : Int) -> Unit {
  ffi_MotionVars_set_yoyo(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_MotionVars_get_time_scale(self : MotionVars) -> Double = "mb_MotionVars_get_time_scale"
///|
#borrow(self)
extern "c" fn ffi_MotionVars_set_time_scale(self : MotionVars, v : Double) -> Unit = "mb_MotionVars_set_time_scale"
///|
/// Returns the value of field `time_scale` of `BKMotionVars`.
///
/// Default value: `1`.
pub fn MotionVars::get_time_scale(self : MotionVars) -> Double {
  ffi_MotionVars_get_time_scale(self)
}
///|
///|
/// Sets field `time_scale` of `BKMotionVars` to `v`.
///
/// Default value: `1`.
pub fn MotionVars::set_time_scale(self : MotionVars, v : Double) -> Unit {
  ffi_MotionVars_set_time_scale(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_MotionVars_get_paused(self : MotionVars) -> Int = "mb_MotionVars_get_paused"
///|
#borrow(self)
extern "c" fn ffi_MotionVars_set_paused(self : MotionVars, v : Int) -> Unit = "mb_MotionVars_set_paused"
///|
/// Returns the value of field `paused` of `BKMotionVars`.
///
/// Made paused.
pub fn MotionVars::get_paused(self : MotionVars) -> Int {
  ffi_MotionVars_get_paused(self)
}
///|
///|
/// Sets field `paused` of `BKMotionVars` to `v`.
///
/// Made paused.
pub fn MotionVars::set_paused(self : MotionVars, v : Int) -> Unit {
  ffi_MotionVars_set_paused(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_MotionVars_get_reversed(self : MotionVars) -> Int = "mb_MotionVars_get_reversed"
///|
#borrow(self)
extern "c" fn ffi_MotionVars_set_reversed(self : MotionVars, v : Int) -> Unit = "mb_MotionVars_set_reversed"
///|
/// Returns the value of field `reversed` of `BKMotionVars`.
pub fn MotionVars::get_reversed(self : MotionVars) -> Int {
  ffi_MotionVars_get_reversed(self)
}
///|
///|
/// Sets field `reversed` of `BKMotionVars` to `v`.
pub fn MotionVars::set_reversed(self : MotionVars, v : Int) -> Unit {
  ffi_MotionVars_set_reversed(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_MotionVars_get_ease(self : MotionVars) -> Ease = "mb_MotionVars_get_ease"
///|
#borrow(self, sub)
extern "c" fn ffi_MotionVars_set_ease(self : MotionVars, sub : Ease) -> Unit = "mb_MotionVars_set_ease"
///|
/// Returns a copy of nested struct field `ease` of `BKMotionVars` (C field `BKEase`) in a new
/// `Ease` box.
///
/// The returned box is a value copy: editing its fields does not change the parent struct until
/// written back with `set_ease`.
///
/// The default: power1.out (GSAP's).
pub fn MotionVars::get_ease(self : MotionVars) -> Ease {
  ffi_MotionVars_get_ease(self)
}
///|
///|
/// Copies `v` into nested struct field `ease` of `BKMotionVars`.
///
/// Copies by value: later changes to `v` do not change the parent struct.
///
/// The default: power1.out (GSAP's).
pub fn MotionVars::set_ease(self : MotionVars, v : Ease) -> Unit {
  ffi_MotionVars_set_ease(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_MotionVars_get_kind(self : MotionVars) -> Int = "mb_MotionVars_get_kind"
///|
#borrow(self)
extern "c" fn ffi_MotionVars_set_kind(self : MotionVars, v : Int) -> Unit = "mb_MotionVars_set_kind"
///|
/// Returns the value of field `kind` of `BKMotionVars`.
///
/// BK_MOTION_TWEEN_KIND / SPRING_KIND / INERTIA_KIND.
pub fn MotionVars::get_kind(self : MotionVars) -> Int {
  ffi_MotionVars_get_kind(self)
}
///|
///|
/// Sets field `kind` of `BKMotionVars` to `v`.
///
/// BK_MOTION_TWEEN_KIND / SPRING_KIND / INERTIA_KIND.
pub fn MotionVars::set_kind(self : MotionVars, v : Int) -> Unit {
  ffi_MotionVars_set_kind(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_MotionVars_get_spring(self : MotionVars) -> Spring = "mb_MotionVars_get_spring"
///|
#borrow(self, sub)
extern "c" fn ffi_MotionVars_set_spring(self : MotionVars, sub : Spring) -> Unit = "mb_MotionVars_set_spring"
///|
/// Returns a copy of nested struct field `spring` of `BKMotionVars` (C field `BKSpring`) in a
/// new `Spring` box.
///
/// The returned box is a value copy: editing its fields does not change the parent struct until
/// written back with `set_spring`.
pub fn MotionVars::get_spring(self : MotionVars) -> Spring {
  ffi_MotionVars_get_spring(self)
}
///|
///|
/// Copies `v` into nested struct field `spring` of `BKMotionVars`.
///
/// Copies by value: later changes to `v` do not change the parent struct.
pub fn MotionVars::set_spring(self : MotionVars, v : Spring) -> Unit {
  ffi_MotionVars_set_spring(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_MotionVars_get_inertia(self : MotionVars) -> Inertia = "mb_MotionVars_get_inertia"
///|
#borrow(self, sub)
extern "c" fn ffi_MotionVars_set_inertia(self : MotionVars, sub : Inertia) -> Unit = "mb_MotionVars_set_inertia"
///|
/// Returns a copy of nested struct field `inertia` of `BKMotionVars` (C field `BKInertia`) in a
/// new `Inertia` box.
///
/// The returned box is a value copy: editing its fields does not change the parent struct until
/// written back with `set_inertia`.
pub fn MotionVars::get_inertia(self : MotionVars) -> Inertia {
  ffi_MotionVars_get_inertia(self)
}
///|
///|
/// Copies `v` into nested struct field `inertia` of `BKMotionVars`.
///
/// Copies by value: later changes to `v` do not change the parent struct.
pub fn MotionVars::set_inertia(self : MotionVars, v : Inertia) -> Unit {
  ffi_MotionVars_set_inertia(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_MotionVars_get_overwrite(self : MotionVars) -> Int = "mb_MotionVars_get_overwrite"
///|
#borrow(self)
extern "c" fn ffi_MotionVars_set_overwrite(self : MotionVars, v : Int) -> Unit = "mb_MotionVars_set_overwrite"
///|
/// Returns the value of field `overwrite` of `BKMotionVars`.
///
/// BK_OVERWRITE_* (motions on the same properties of the same target).
pub fn MotionVars::get_overwrite(self : MotionVars) -> Int {
  ffi_MotionVars_get_overwrite(self)
}
///|
///|
/// Sets field `overwrite` of `BKMotionVars` to `v`.
///
/// BK_OVERWRITE_* (motions on the same properties of the same target).
pub fn MotionVars::set_overwrite(self : MotionVars, v : Int) -> Unit {
  ffi_MotionVars_set_overwrite(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_MotionVars_get_immediate(self : MotionVars) -> Int = "mb_MotionVars_get_immediate"
///|
#borrow(self)
extern "c" fn ffi_MotionVars_set_immediate(self : MotionVars, v : Int) -> Unit = "mb_MotionVars_set_immediate"
///|
/// Returns the value of field `immediate` of `BKMotionVars`.
///
/// Render at once (gsap.from / fromTo / set).
pub fn MotionVars::get_immediate(self : MotionVars) -> Int {
  ffi_MotionVars_get_immediate(self)
}
///|
///|
/// Sets field `immediate` of `BKMotionVars` to `v`.
///
/// Render at once (gsap.from / fromTo / set).
pub fn MotionVars::set_immediate(self : MotionVars, v : Int) -> Unit {
  ffi_MotionVars_set_immediate(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_MotionVars_get_events(self : MotionVars) -> Int = "mb_MotionVars_get_events"
///|
#borrow(self)
extern "c" fn ffi_MotionVars_set_events(self : MotionVars, v : Int) -> Unit = "mb_MotionVars_set_events"
///|
/// Returns the value of field `events` of `BKMotionVars`.
pub fn MotionVars::get_events(self : MotionVars) -> Int {
  ffi_MotionVars_get_events(self)
}
///|
///|
/// Sets field `events` of `BKMotionVars` to `v`.
pub fn MotionVars::set_events(self : MotionVars, v : Int) -> Unit {
  ffi_MotionVars_set_events(self, v)
}

///|
/// GSAP's stagger: the start offsets of `count` targets (seconds). `from`: "start", "center",
/// "end", "edges", "random" or an index; `grid` rows x columns (0: a line, -1: auto) with
/// `axis` "x" / "y" / NULL; `amount` total (else `each`); `ease` shapes the spread.
///
/// C value struct `BKStagger` exposed as the GC-managed box `Stagger`. Scalar and fixed-array
/// fields are read and written through `get_*`/`set_*` accessors; `new()` allocates a
/// zero-initialized box whose memory is reclaimed by the MoonBit GC (there is no manual `free`
/// for these boxes).
///
/// C fields without generated `get_`/`set_` accessors: `from` (C string pointer), `axis` (C
/// string pointer).
///
/// Where fields are strings, callbacks or C pointers, use the dedicated `*Ops`/manual helpers
/// or string setters documented on `Stagger` and related functions (see `Stagger` methods in
/// `pkg.generated.mbti`).
#external
pub type Stagger

///|
extern "c" fn ffi_Stagger_new() -> Stagger = "mb_Stagger_new"

///|
/// Allocates a zero-initialized `Stagger` box wrapping C `BKStagger`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
pub fn Stagger::new() -> Stagger {
  ffi_Stagger_new()
}

///|
#borrow(self)
extern "c" fn ffi_Stagger_get_each(self : Stagger) -> Double = "mb_Stagger_get_each"
///|
#borrow(self)
extern "c" fn ffi_Stagger_set_each(self : Stagger, v : Double) -> Unit = "mb_Stagger_set_each"
///|
/// Returns the value of field `each` of `BKStagger`.
pub fn Stagger::get_each(self : Stagger) -> Double {
  ffi_Stagger_get_each(self)
}
///|
///|
/// Sets field `each` of `BKStagger` to `v`.
pub fn Stagger::set_each(self : Stagger, v : Double) -> Unit {
  ffi_Stagger_set_each(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Stagger_get_amount(self : Stagger) -> Double = "mb_Stagger_get_amount"
///|
#borrow(self)
extern "c" fn ffi_Stagger_set_amount(self : Stagger, v : Double) -> Unit = "mb_Stagger_set_amount"
///|
/// Returns the value of field `amount` of `BKStagger`.
pub fn Stagger::get_amount(self : Stagger) -> Double {
  ffi_Stagger_get_amount(self)
}
///|
///|
/// Sets field `amount` of `BKStagger` to `v`.
pub fn Stagger::set_amount(self : Stagger, v : Double) -> Unit {
  ffi_Stagger_set_amount(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Stagger_get_from_index(self : Stagger) -> Int = "mb_Stagger_get_from_index"
///|
#borrow(self)
extern "c" fn ffi_Stagger_set_from_index(self : Stagger, v : Int) -> Unit = "mb_Stagger_set_from_index"
///|
/// Returns the value of field `from_index` of `BKStagger`.
pub fn Stagger::get_from_index(self : Stagger) -> Int {
  ffi_Stagger_get_from_index(self)
}
///|
///|
/// Sets field `from_index` of `BKStagger` to `v`.
pub fn Stagger::set_from_index(self : Stagger, v : Int) -> Unit {
  ffi_Stagger_set_from_index(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Stagger_get_grid_rows(self : Stagger) -> Int = "mb_Stagger_get_grid_rows"
///|
#borrow(self)
extern "c" fn ffi_Stagger_set_grid_rows(self : Stagger, v : Int) -> Unit = "mb_Stagger_set_grid_rows"
///|
/// Returns the value of field `grid_rows` of `BKStagger`.
pub fn Stagger::get_grid_rows(self : Stagger) -> Int {
  ffi_Stagger_get_grid_rows(self)
}
///|
///|
/// Sets field `grid_rows` of `BKStagger` to `v`.
pub fn Stagger::set_grid_rows(self : Stagger, v : Int) -> Unit {
  ffi_Stagger_set_grid_rows(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Stagger_get_grid_cols(self : Stagger) -> Int = "mb_Stagger_get_grid_cols"
///|
#borrow(self)
extern "c" fn ffi_Stagger_set_grid_cols(self : Stagger, v : Int) -> Unit = "mb_Stagger_set_grid_cols"
///|
/// Returns the value of field `grid_cols` of `BKStagger`.
pub fn Stagger::get_grid_cols(self : Stagger) -> Int {
  ffi_Stagger_get_grid_cols(self)
}
///|
///|
/// Sets field `grid_cols` of `BKStagger` to `v`.
pub fn Stagger::set_grid_cols(self : Stagger, v : Int) -> Unit {
  ffi_Stagger_set_grid_cols(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Stagger_get_ease(self : Stagger) -> Ease = "mb_Stagger_get_ease"
///|
#borrow(self, sub)
extern "c" fn ffi_Stagger_set_ease(self : Stagger, sub : Ease) -> Unit = "mb_Stagger_set_ease"
///|
/// Returns a copy of nested struct field `ease` of `BKStagger` (C field `BKEase`) in a new
/// `Ease` box.
///
/// The returned box is a value copy: editing its fields does not change the parent struct until
/// written back with `set_ease`.
pub fn Stagger::get_ease(self : Stagger) -> Ease {
  ffi_Stagger_get_ease(self)
}
///|
///|
/// Copies `v` into nested struct field `ease` of `BKStagger`.
///
/// Copies by value: later changes to `v` do not change the parent struct.
pub fn Stagger::set_ease(self : Stagger, v : Ease) -> Unit {
  ffi_Stagger_set_ease(self, v)
}

///|
/// Parameters of Blender's widget-base shader (WidgetBaseParameters), in screen space (y down).
///
/// C value struct `BuiWidgetBase` exposed as the GC-managed box `WidgetBase`. Scalar and
/// fixed-array fields are read and written through `get_*`/`set_*` accessors; `new()` allocates
/// a zero-initialized box whose memory is reclaimed by the MoonBit GC (there is no manual
/// `free` for these boxes).
#external
pub type WidgetBase

///|
extern "c" fn ffi_WidgetBase_new() -> WidgetBase = "mb_WidgetBase_new"

///|
/// Allocates a zero-initialized `WidgetBase` box wrapping C `BuiWidgetBase`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
pub fn WidgetBase::new() -> WidgetBase {
  ffi_WidgetBase_new()
}

///|
#borrow(self)
extern "c" fn ffi_WidgetBase_get_rect(self : WidgetBase, i : Int) -> Float = "mb_WidgetBase_get_rect"
///|
#borrow(self)
extern "c" fn ffi_WidgetBase_set_rect(self : WidgetBase, i : Int, v : Float) -> Unit = "mb_WidgetBase_set_rect"
///|
/// Reads element `i` of array field `rect` (length 4) of `BuiWidgetBase`; out-of-range `i`
/// returns zero.
///
/// X, y, w, h of the outer shape.
pub fn WidgetBase::get_rect(self : WidgetBase, i : Int) -> Float {
  ffi_WidgetBase_get_rect(self, i)
}
///|
///|
/// Sets element `i` of array field `rect` (length 4) of `BuiWidgetBase`; out-of-range `i` is
/// ignored.
///
/// X, y, w, h of the outer shape.
pub fn WidgetBase::set_rect(self : WidgetBase, i : Int, v : Float) -> Unit {
  ffi_WidgetBase_set_rect(self, i, v)
}

///|
#borrow(self)
extern "c" fn ffi_WidgetBase_get_rad(self : WidgetBase) -> Float = "mb_WidgetBase_get_rad"
///|
#borrow(self)
extern "c" fn ffi_WidgetBase_set_rad(self : WidgetBase, v : Float) -> Unit = "mb_WidgetBase_set_rad"
///|
/// Returns the value of field `rad` of `BuiWidgetBase`.
///
/// Outer / inner corner radius.
pub fn WidgetBase::get_rad(self : WidgetBase) -> Float {
  ffi_WidgetBase_get_rad(self)
}
///|
///|
/// Sets field `rad` of `BuiWidgetBase` to `v`.
///
/// Outer / inner corner radius.
pub fn WidgetBase::set_rad(self : WidgetBase, v : Float) -> Unit {
  ffi_WidgetBase_set_rad(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_WidgetBase_get_radi(self : WidgetBase) -> Float = "mb_WidgetBase_get_radi"
///|
#borrow(self)
extern "c" fn ffi_WidgetBase_set_radi(self : WidgetBase, v : Float) -> Unit = "mb_WidgetBase_set_radi"
///|
/// Returns the value of field `radi` of `BuiWidgetBase`.
///
/// Outer / inner corner radius.
pub fn WidgetBase::get_radi(self : WidgetBase) -> Float {
  ffi_WidgetBase_get_radi(self)
}
///|
///|
/// Sets field `radi` of `BuiWidgetBase` to `v`.
///
/// Outer / inner corner radius.
pub fn WidgetBase::set_radi(self : WidgetBase, v : Float) -> Unit {
  ffi_WidgetBase_set_radi(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_WidgetBase_get_corners(self : WidgetBase) -> Int = "mb_WidgetBase_get_corners"
///|
#borrow(self)
extern "c" fn ffi_WidgetBase_set_corners(self : WidgetBase, v : Int) -> Unit = "mb_WidgetBase_set_corners"
///|
/// Returns the value of field `corners` of `BuiWidgetBase`.
///
/// BUI_CORNER_* mask.
pub fn WidgetBase::get_corners(self : WidgetBase) -> Int {
  ffi_WidgetBase_get_corners(self)
}
///|
///|
/// Sets field `corners` of `BuiWidgetBase` to `v`.
///
/// BUI_CORNER_* mask.
pub fn WidgetBase::set_corners(self : WidgetBase, v : Int) -> Unit {
  ffi_WidgetBase_set_corners(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_WidgetBase_get_inner1(self : WidgetBase, i : Int) -> Float = "mb_WidgetBase_get_inner1"
///|
#borrow(self)
extern "c" fn ffi_WidgetBase_set_inner1(self : WidgetBase, i : Int, v : Float) -> Unit = "mb_WidgetBase_set_inner1"
///|
/// Reads element `i` of array field `inner1` (length 4) of `BuiWidgetBase`; out-of-range `i`
/// returns zero.
///
/// Shade start: top (or left when shade_horizontal).
pub fn WidgetBase::get_inner1(self : WidgetBase, i : Int) -> Float {
  ffi_WidgetBase_get_inner1(self, i)
}
///|
///|
/// Sets element `i` of array field `inner1` (length 4) of `BuiWidgetBase`; out-of-range `i` is
/// ignored.
///
/// Shade start: top (or left when shade_horizontal).
pub fn WidgetBase::set_inner1(self : WidgetBase, i : Int, v : Float) -> Unit {
  ffi_WidgetBase_set_inner1(self, i, v)
}

///|
#borrow(self)
extern "c" fn ffi_WidgetBase_get_inner2(self : WidgetBase, i : Int) -> Float = "mb_WidgetBase_get_inner2"
///|
#borrow(self)
extern "c" fn ffi_WidgetBase_set_inner2(self : WidgetBase, i : Int, v : Float) -> Unit = "mb_WidgetBase_set_inner2"
///|
/// Reads element `i` of array field `inner2` (length 4) of `BuiWidgetBase`; out-of-range `i`
/// returns zero.
///
/// Shade end: bottom (or right).
pub fn WidgetBase::get_inner2(self : WidgetBase, i : Int) -> Float {
  ffi_WidgetBase_get_inner2(self, i)
}
///|
///|
/// Sets element `i` of array field `inner2` (length 4) of `BuiWidgetBase`; out-of-range `i` is
/// ignored.
///
/// Shade end: bottom (or right).
pub fn WidgetBase::set_inner2(self : WidgetBase, i : Int, v : Float) -> Unit {
  ffi_WidgetBase_set_inner2(self, i, v)
}

///|
#borrow(self)
extern "c" fn ffi_WidgetBase_get_outline(self : WidgetBase, i : Int) -> Float = "mb_WidgetBase_get_outline"
///|
#borrow(self)
extern "c" fn ffi_WidgetBase_set_outline(self : WidgetBase, i : Int, v : Float) -> Unit = "mb_WidgetBase_set_outline"
///|
/// Reads element `i` of array field `outline` (length 4) of `BuiWidgetBase`; out-of-range `i`
/// returns zero.
pub fn WidgetBase::get_outline(self : WidgetBase, i : Int) -> Float {
  ffi_WidgetBase_get_outline(self, i)
}
///|
///|
/// Sets element `i` of array field `outline` (length 4) of `BuiWidgetBase`; out-of-range `i` is
/// ignored.
pub fn WidgetBase::set_outline(self : WidgetBase, i : Int, v : Float) -> Unit {
  ffi_WidgetBase_set_outline(self, i, v)
}

///|
#borrow(self)
extern "c" fn ffi_WidgetBase_get_emboss(self : WidgetBase, i : Int) -> Float = "mb_WidgetBase_get_emboss"
///|
#borrow(self)
extern "c" fn ffi_WidgetBase_set_emboss(self : WidgetBase, i : Int, v : Float) -> Unit = "mb_WidgetBase_set_emboss"
///|
/// Reads element `i` of array field `emboss` (length 4) of `BuiWidgetBase`; out-of-range `i`
/// returns zero.
pub fn WidgetBase::get_emboss(self : WidgetBase, i : Int) -> Float {
  ffi_WidgetBase_get_emboss(self, i)
}
///|
///|
/// Sets element `i` of array field `emboss` (length 4) of `BuiWidgetBase`; out-of-range `i` is
/// ignored.
pub fn WidgetBase::set_emboss(self : WidgetBase, i : Int, v : Float) -> Unit {
  ffi_WidgetBase_set_emboss(self, i, v)
}

///|
#borrow(self)
extern "c" fn ffi_WidgetBase_get_shade_horizontal(self : WidgetBase) -> Int = "mb_WidgetBase_get_shade_horizontal"
///|
#borrow(self)
extern "c" fn ffi_WidgetBase_set_shade_horizontal(self : WidgetBase, v : Int) -> Unit = "mb_WidgetBase_set_shade_horizontal"
///|
/// Returns the value of field `shade_horizontal` of `BuiWidgetBase`.
///
/// Blender's shade_dir == 0.
pub fn WidgetBase::get_shade_horizontal(self : WidgetBase) -> Int {
  ffi_WidgetBase_get_shade_horizontal(self)
}
///|
///|
/// Sets field `shade_horizontal` of `BuiWidgetBase` to `v`.
///
/// Blender's shade_dir == 0.
pub fn WidgetBase::set_shade_horizontal(self : WidgetBase, v : Int) -> Unit {
  ffi_WidgetBase_set_shade_horizontal(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_WidgetBase_get_alpha_checker(self : WidgetBase) -> Int = "mb_WidgetBase_get_alpha_checker"
///|
#borrow(self)
extern "c" fn ffi_WidgetBase_set_alpha_checker(self : WidgetBase, v : Int) -> Unit = "mb_WidgetBase_set_alpha_checker"
///|
/// Returns the value of field `alpha_checker` of `BuiWidgetBase`.
///
/// Checkerboard under the inner color.
pub fn WidgetBase::get_alpha_checker(self : WidgetBase) -> Int {
  ffi_WidgetBase_get_alpha_checker(self)
}
///|
///|
/// Sets field `alpha_checker` of `BuiWidgetBase` to `v`.
///
/// Checkerboard under the inner color.
pub fn WidgetBase::set_alpha_checker(self : WidgetBase, v : Int) -> Unit {
  ffi_WidgetBase_set_alpha_checker(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_WidgetBase_get_pixelsize(self : WidgetBase) -> Float = "mb_WidgetBase_get_pixelsize"
///|
#borrow(self)
extern "c" fn ffi_WidgetBase_set_pixelsize(self : WidgetBase, v : Float) -> Unit = "mb_WidgetBase_set_pixelsize"
///|
/// Returns the value of field `pixelsize` of `BuiWidgetBase`.
///
/// U.pixelsize.
pub fn WidgetBase::get_pixelsize(self : WidgetBase) -> Float {
  ffi_WidgetBase_get_pixelsize(self)
}
///|
///|
/// Sets field `pixelsize` of `BuiWidgetBase` to `v`.
///
/// U.pixelsize.
pub fn WidgetBase::set_pixelsize(self : WidgetBase, v : Float) -> Unit {
  ffi_WidgetBase_set_pixelsize(self, v)
}

///|
/// An image: premultiplied 0xAARRGGBB (rows top-down, stride w: the layout of the frame itself
/// and of the GPU atlas, so drawing needs no conversion) or a video frame in NV12
/// (BUI_PIXMAP_NV12_*: `px` points at w * h bytes of luma, then w * h / 2 of interleaved Cb Cr
/// at half resolution; w and h even; limited range; opaque). `key` names the pixels for the GPU
/// renderers: nonzero and unique per content (the kit's BKImBuf keys); 0 hashes the pixels at
/// each draw (small, short-lived images). `stream` nonzero marks successive frames of one
/// stream (a video): GPU renderers keep one texture for it and update it in place when `key`
/// changes; BUI_image_forget(stream) frees it.
///
/// C value struct `BuiPixmap` exposed as the GC-managed box `Pixmap`. Scalar and fixed-array
/// fields are read and written through `get_*`/`set_*` accessors; `new()` allocates a
/// zero-initialized box whose memory is reclaimed by the MoonBit GC (there is no manual `free`
/// for these boxes).
///
/// C fields without generated `get_`/`set_` accessors: `px` (raw pointer).
///
/// Where fields are strings, callbacks or C pointers, use the dedicated `*Ops`/manual helpers
/// or string setters documented on `Pixmap` and related functions (see `Pixmap` methods in
/// `pkg.generated.mbti`).
#external
pub type Pixmap

///|
extern "c" fn ffi_Pixmap_new() -> Pixmap = "mb_Pixmap_new"

///|
/// Allocates a zero-initialized `Pixmap` box wrapping C `BuiPixmap`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
pub fn Pixmap::new() -> Pixmap {
  ffi_Pixmap_new()
}

///|
#borrow(self)
extern "c" fn ffi_Pixmap_get_w(self : Pixmap) -> Int = "mb_Pixmap_get_w"
///|
#borrow(self)
extern "c" fn ffi_Pixmap_set_w(self : Pixmap, v : Int) -> Unit = "mb_Pixmap_set_w"
///|
/// Returns the value of field `w` of `BuiPixmap`.
pub fn Pixmap::get_w(self : Pixmap) -> Int {
  ffi_Pixmap_get_w(self)
}
///|
///|
/// Sets field `w` of `BuiPixmap` to `v`.
pub fn Pixmap::set_w(self : Pixmap, v : Int) -> Unit {
  ffi_Pixmap_set_w(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Pixmap_get_h(self : Pixmap) -> Int = "mb_Pixmap_get_h"
///|
#borrow(self)
extern "c" fn ffi_Pixmap_set_h(self : Pixmap, v : Int) -> Unit = "mb_Pixmap_set_h"
///|
/// Returns the value of field `h` of `BuiPixmap`.
pub fn Pixmap::get_h(self : Pixmap) -> Int {
  ffi_Pixmap_get_h(self)
}
///|
///|
/// Sets field `h` of `BuiPixmap` to `v`.
pub fn Pixmap::set_h(self : Pixmap, v : Int) -> Unit {
  ffi_Pixmap_set_h(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Pixmap_get_key(self : Pixmap) -> UInt64 = "mb_Pixmap_get_key"
///|
#borrow(self)
extern "c" fn ffi_Pixmap_set_key(self : Pixmap, v : UInt64) -> Unit = "mb_Pixmap_set_key"
///|
/// Returns the value of field `key` of `BuiPixmap`.
///
/// C field type: `uint64_t`.
pub fn Pixmap::get_key(self : Pixmap) -> UInt64 {
  ffi_Pixmap_get_key(self)
}
///|
///|
/// Sets field `key` of `BuiPixmap` to `v`.
///
/// C field type: `uint64_t`.
pub fn Pixmap::set_key(self : Pixmap, v : UInt64) -> Unit {
  ffi_Pixmap_set_key(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Pixmap_get_format(self : Pixmap) -> Int = "mb_Pixmap_get_format"
///|
#borrow(self)
extern "c" fn ffi_Pixmap_set_format(self : Pixmap, v : Int) -> Unit = "mb_Pixmap_set_format"
///|
/// Returns the value of field `format` of `BuiPixmap`.
///
/// BUI_PIXMAP_*.
pub fn Pixmap::get_format(self : Pixmap) -> Int {
  ffi_Pixmap_get_format(self)
}
///|
///|
/// Sets field `format` of `BuiPixmap` to `v`.
///
/// BUI_PIXMAP_*.
pub fn Pixmap::set_format(self : Pixmap, v : Int) -> Unit {
  ffi_Pixmap_set_format(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_Pixmap_get_stream(self : Pixmap) -> UInt64 = "mb_Pixmap_get_stream"
///|
#borrow(self)
extern "c" fn ffi_Pixmap_set_stream(self : Pixmap, v : UInt64) -> Unit = "mb_Pixmap_set_stream"
///|
/// Returns the value of field `stream` of `BuiPixmap`.
///
/// 0: a still image.
///
/// C field type: `uint64_t`.
pub fn Pixmap::get_stream(self : Pixmap) -> UInt64 {
  ffi_Pixmap_get_stream(self)
}
///|
///|
/// Sets field `stream` of `BuiPixmap` to `v`.
///
/// 0: a still image.
///
/// C field type: `uint64_t`.
pub fn Pixmap::set_stream(self : Pixmap, v : UInt64) -> Unit {
  ffi_Pixmap_set_stream(self, v)
}

///|
/// One mesh vertex: the memory layout of Dear ImGui's ImDrawVert. `col` is 0xAABBGGRR (bytes R,
/// G, B, A in memory: IM_COL32), straight alpha.
///
/// C value struct `BuiMeshVertex` exposed as the GC-managed box `MeshVertex`. Scalar and
/// fixed-array fields are read and written through `get_*`/`set_*` accessors; `new()` allocates
/// a zero-initialized box whose memory is reclaimed by the MoonBit GC (there is no manual
/// `free` for these boxes).
#external
pub type MeshVertex

///|
extern "c" fn ffi_MeshVertex_new() -> MeshVertex = "mb_MeshVertex_new"

///|
/// Allocates a zero-initialized `MeshVertex` box wrapping C `BuiMeshVertex`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
pub fn MeshVertex::new() -> MeshVertex {
  ffi_MeshVertex_new()
}

///|
#borrow(self)
extern "c" fn ffi_MeshVertex_get_x(self : MeshVertex) -> Float = "mb_MeshVertex_get_x"
///|
#borrow(self)
extern "c" fn ffi_MeshVertex_set_x(self : MeshVertex, v : Float) -> Unit = "mb_MeshVertex_set_x"
///|
/// Returns the value of field `x` of `BuiMeshVertex`.
///
/// Position in pixels (before the mesh offset).
pub fn MeshVertex::get_x(self : MeshVertex) -> Float {
  ffi_MeshVertex_get_x(self)
}
///|
///|
/// Sets field `x` of `BuiMeshVertex` to `v`.
///
/// Position in pixels (before the mesh offset).
pub fn MeshVertex::set_x(self : MeshVertex, v : Float) -> Unit {
  ffi_MeshVertex_set_x(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_MeshVertex_get_y(self : MeshVertex) -> Float = "mb_MeshVertex_get_y"
///|
#borrow(self)
extern "c" fn ffi_MeshVertex_set_y(self : MeshVertex, v : Float) -> Unit = "mb_MeshVertex_set_y"
///|
/// Returns the value of field `y` of `BuiMeshVertex`.
///
/// Position in pixels (before the mesh offset).
pub fn MeshVertex::get_y(self : MeshVertex) -> Float {
  ffi_MeshVertex_get_y(self)
}
///|
///|
/// Sets field `y` of `BuiMeshVertex` to `v`.
///
/// Position in pixels (before the mesh offset).
pub fn MeshVertex::set_y(self : MeshVertex, v : Float) -> Unit {
  ffi_MeshVertex_set_y(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_MeshVertex_get_u(self : MeshVertex) -> Float = "mb_MeshVertex_get_u"
///|
#borrow(self)
extern "c" fn ffi_MeshVertex_set_u(self : MeshVertex, v : Float) -> Unit = "mb_MeshVertex_set_u"
///|
/// Returns the value of field `u` of `BuiMeshVertex`.
///
/// Texture coordinates, 0..1 over the texture.
pub fn MeshVertex::get_u(self : MeshVertex) -> Float {
  ffi_MeshVertex_get_u(self)
}
///|
///|
/// Sets field `u` of `BuiMeshVertex` to `v`.
///
/// Texture coordinates, 0..1 over the texture.
pub fn MeshVertex::set_u(self : MeshVertex, v : Float) -> Unit {
  ffi_MeshVertex_set_u(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_MeshVertex_get_v(self : MeshVertex) -> Float = "mb_MeshVertex_get_v"
///|
#borrow(self)
extern "c" fn ffi_MeshVertex_set_v(self : MeshVertex, v : Float) -> Unit = "mb_MeshVertex_set_v"
///|
/// Returns the value of field `v` of `BuiMeshVertex`.
///
/// Texture coordinates, 0..1 over the texture.
pub fn MeshVertex::get_v(self : MeshVertex) -> Float {
  ffi_MeshVertex_get_v(self)
}
///|
///|
/// Sets field `v` of `BuiMeshVertex` to `v`.
///
/// Texture coordinates, 0..1 over the texture.
pub fn MeshVertex::set_v(self : MeshVertex, v : Float) -> Unit {
  ffi_MeshVertex_set_v(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_MeshVertex_get_col(self : MeshVertex) -> Int = "mb_MeshVertex_get_col"
///|
#borrow(self)
extern "c" fn ffi_MeshVertex_set_col(self : MeshVertex, v : Int) -> Unit = "mb_MeshVertex_set_col"
///|
/// Returns the value of field `col` of `BuiMeshVertex`.
///
/// C field type: `uint32_t`.
pub fn MeshVertex::get_col(self : MeshVertex) -> Int {
  ffi_MeshVertex_get_col(self)
}
///|
///|
/// Sets field `col` of `BuiMeshVertex` to `v`.
///
/// C field type: `uint32_t`.
pub fn MeshVertex::set_col(self : MeshVertex, v : Int) -> Unit {
  ffi_MeshVertex_set_col(self, v)
}

///|
/// GPU rendering (Direct3D 11 on Windows, OpenGL 3.3 on Linux). A raster in GPU mode records
/// its primitives as instances and draws them on the GPU at present; it keeps the same API,
/// clip and damage semantics. attach() creates the device on a worker thread (frames keep using
/// the software raster meanwhile) unless `wait`; poll() switches over once it is ready and
/// returns 1 when the renderer changed, so the caller must redraw the whole frame. A NULL
/// window renders offscreen (BUI_raster_pixels reads the frame back). `window_handle` is an
/// HWND on Windows; on X11 it points to a BuiGpuX11Window (copied during the call).
///
/// C value struct `BuiGpuX11Window` exposed as the GC-managed box `GpuX11Window`. Scalar and
/// fixed-array fields are read and written through `get_*`/`set_*` accessors; `new()` allocates
/// a zero-initialized box whose memory is reclaimed by the MoonBit GC (there is no manual
/// `free` for these boxes).
///
/// C fields without generated `get_`/`set_` accessors: `display` (raw pointer).
///
/// Where fields are strings, callbacks or C pointers, use the dedicated `*Ops`/manual helpers
/// or string setters documented on `GpuX11Window` and related functions (see `GpuX11Window`
/// methods in `pkg.generated.mbti`).
#external
pub type GpuX11Window

///|
extern "c" fn ffi_GpuX11Window_new() -> GpuX11Window = "mb_GpuX11Window_new"

///|
/// Allocates a zero-initialized `GpuX11Window` box wrapping C `BuiGpuX11Window`.
///
/// The box memory is managed and freed by the MoonBit GC (no manual free function). Scalar and
/// array fields start at `0` and nested struct fields are zeroed structs; string, pointer and
/// callback fields start `NULL`.
pub fn GpuX11Window::new() -> GpuX11Window {
  ffi_GpuX11Window_new()
}

///|
#borrow(self)
extern "c" fn ffi_GpuX11Window_get_window(self : GpuX11Window) -> Int = "mb_GpuX11Window_get_window"
///|
#borrow(self)
extern "c" fn ffi_GpuX11Window_set_window(self : GpuX11Window, v : Int) -> Unit = "mb_GpuX11Window_set_window"
///|
/// Returns the value of field `window` of `BuiGpuX11Window`.
///
/// Window.
///
/// C field type: `long`.
pub fn GpuX11Window::get_window(self : GpuX11Window) -> Int {
  ffi_GpuX11Window_get_window(self)
}
///|
///|
/// Sets field `window` of `BuiGpuX11Window` to `v`.
///
/// Window.
///
/// C field type: `long`.
pub fn GpuX11Window::set_window(self : GpuX11Window, v : Int) -> Unit {
  ffi_GpuX11Window_set_window(self, v)
}

///|
#borrow(self)
extern "c" fn ffi_GpuX11Window_get_visual(self : GpuX11Window) -> Int = "mb_GpuX11Window_get_visual"
///|
#borrow(self)
extern "c" fn ffi_GpuX11Window_set_visual(self : GpuX11Window, v : Int) -> Unit = "mb_GpuX11Window_set_visual"
///|
/// Returns the value of field `visual` of `BuiGpuX11Window`.
///
/// Its VisualID (0: the default visual).
///
/// C field type: `long`.
pub fn GpuX11Window::get_visual(self : GpuX11Window) -> Int {
  ffi_GpuX11Window_get_visual(self)
}
///|
///|
/// Sets field `visual` of `BuiGpuX11Window` to `v`.
///
/// Its VisualID (0: the default visual).
///
/// C field type: `long`.
pub fn GpuX11Window::set_visual(self : GpuX11Window, v : Int) -> Unit {
  ffi_GpuX11Window_set_visual(self, v)
}

