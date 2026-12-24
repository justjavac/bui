///|
/// Opaque boxed value struct wrapping the C `BKHost` struct.
#external
pub type Host

///|
extern "c" fn ffi_Host_new() -> Host = "mb_Host_new"

///|
/// Allocates a zero-initialised `BKHost` handle.
pub fn Host::new() -> Host {
  ffi_Host_new()
}

///|
/// Opaque boxed value struct wrapping the C `BKRowIcon` struct.
#external
pub type RowIcon

///|
extern "c" fn ffi_RowIcon_new() -> RowIcon = "mb_RowIcon_new"

///|
/// Allocates a zero-initialised `BKRowIcon` handle.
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
pub fn RowIcon::get_part(self : RowIcon) -> Int {
  ffi_RowIcon_get_part(self)
}
///|
/// Sets field `part` of `BKRowIcon` to `v`.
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
pub fn RowIcon::get_icon(self : RowIcon) -> Int {
  ffi_RowIcon_get_icon(self)
}
///|
/// Sets field `icon` of `BKRowIcon` to `v`.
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
pub fn RowIcon::get_cx(self : RowIcon) -> Float {
  ffi_RowIcon_get_cx(self)
}
///|
/// Sets field `cx` of `BKRowIcon` to `v`.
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
pub fn RowIcon::get_cy(self : RowIcon) -> Float {
  ffi_RowIcon_get_cy(self)
}
///|
/// Sets field `cy` of `BKRowIcon` to `v`.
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
pub fn RowIcon::get_size(self : RowIcon) -> Float {
  ffi_RowIcon_get_size(self)
}
///|
/// Sets field `size` of `BKRowIcon` to `v`.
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
pub fn RowIcon::get_selected(self : RowIcon) -> Int {
  ffi_RowIcon_get_selected(self)
}
///|
/// Sets field `selected` of `BKRowIcon` to `v`.
pub fn RowIcon::set_selected(self : RowIcon, v : Int) -> Unit {
  ffi_RowIcon_set_selected(self, v)
}

///|
/// Opaque boxed value struct wrapping the C `BKMenuSpec` struct.
#external
pub type MenuSpec

///|
extern "c" fn ffi_MenuSpec_new() -> MenuSpec = "mb_MenuSpec_new"

///|
/// Allocates a zero-initialised `BKMenuSpec` handle.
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
pub fn MenuSpec::get_checked(self : MenuSpec) -> Int {
  ffi_MenuSpec_get_checked(self)
}
///|
/// Sets field `checked` of `BKMenuSpec` to `v`.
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
/// Sets field `nsub` of `BKMenuSpec` to `v`.
pub fn MenuSpec::set_nsub(self : MenuSpec, v : Int) -> Unit {
  ffi_MenuSpec_set_nsub(self, v)
}

///|
/// Opaque boxed value struct wrapping the C `BKImageInfo` struct.
#external
pub type ImageInfo

///|
extern "c" fn ffi_ImageInfo_new() -> ImageInfo = "mb_ImageInfo_new"

///|
/// Allocates a zero-initialised `BKImageInfo` handle.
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
pub fn ImageInfo::get_format(self : ImageInfo) -> Int {
  ffi_ImageInfo_get_format(self)
}
///|
/// Sets field `format` of `BKImageInfo` to `v`.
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
pub fn ImageInfo::get_flags(self : ImageInfo) -> Int {
  ffi_ImageInfo_get_flags(self)
}
///|
/// Sets field `flags` of `BKImageInfo` to `v`.
pub fn ImageInfo::set_flags(self : ImageInfo, v : Int) -> Unit {
  ffi_ImageInfo_set_flags(self, v)
}

///|
/// Opaque boxed value struct wrapping the C `BKImageStats` struct.
#external
pub type ImageStats

///|
extern "c" fn ffi_ImageStats_new() -> ImageStats = "mb_ImageStats_new"

///|
/// Allocates a zero-initialised `BKImageStats` handle.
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
pub fn ImageStats::get_bytes(self : ImageStats) -> UInt64 {
  ffi_ImageStats_get_bytes(self)
}
///|
/// Sets field `bytes` of `BKImageStats` to `v`.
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
pub fn ImageStats::get_budget(self : ImageStats) -> UInt64 {
  ffi_ImageStats_get_budget(self)
}
///|
/// Sets field `budget` of `BKImageStats` to `v`.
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
pub fn ImageStats::get_entries(self : ImageStats) -> Int {
  ffi_ImageStats_get_entries(self)
}
///|
/// Sets field `entries` of `BKImageStats` to `v`.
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
pub fn ImageStats::get_pending(self : ImageStats) -> Int {
  ffi_ImageStats_get_pending(self)
}
///|
/// Sets field `pending` of `BKImageStats` to `v`.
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
pub fn ImageStats::get_decoded(self : ImageStats) -> Int {
  ffi_ImageStats_get_decoded(self)
}
///|
/// Sets field `decoded` of `BKImageStats` to `v`.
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
pub fn ImageStats::get_failed(self : ImageStats) -> Int {
  ffi_ImageStats_get_failed(self)
}
///|
/// Sets field `failed` of `BKImageStats` to `v`.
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
pub fn ImageStats::get_cancelled(self : ImageStats) -> Int {
  ffi_ImageStats_get_cancelled(self)
}
///|
/// Sets field `cancelled` of `BKImageStats` to `v`.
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
pub fn ImageStats::get_evicted(self : ImageStats) -> Int {
  ffi_ImageStats_get_evicted(self)
}
///|
/// Sets field `evicted` of `BKImageStats` to `v`.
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
pub fn ImageStats::get_decode_ms(self : ImageStats) -> Double {
  ffi_ImageStats_get_decode_ms(self)
}
///|
/// Sets field `decode_ms` of `BKImageStats` to `v`.
pub fn ImageStats::set_decode_ms(self : ImageStats, v : Double) -> Unit {
  ffi_ImageStats_set_decode_ms(self, v)
}

///|
/// Opaque boxed value struct wrapping the C `BKCanvasItem` struct.
#external
pub type CanvasItem

///|
extern "c" fn ffi_CanvasItem_new() -> CanvasItem = "mb_CanvasItem_new"

///|
/// Allocates a zero-initialised `BKCanvasItem` handle.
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
/// Reads element `i` of array field `fill` (length 4) of `BKCanvasItem`; out-of-range `i` returns zero.
pub fn CanvasItem::get_fill(self : CanvasItem, i : Int) -> Float {
  ffi_CanvasItem_get_fill(self, i)
}
///|
/// Sets element `i` of array field `fill` (length 4) of `BKCanvasItem`; out-of-range `i` is ignored.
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
/// Reads element `i` of array field `outline` (length 4) of `BKCanvasItem`; out-of-range `i` returns zero.
pub fn CanvasItem::get_outline(self : CanvasItem, i : Int) -> Float {
  ffi_CanvasItem_get_outline(self, i)
}
///|
/// Sets element `i` of array field `outline` (length 4) of `BKCanvasItem`; out-of-range `i` is ignored.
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
pub fn CanvasItem::get_width(self : CanvasItem) -> Float {
  ffi_CanvasItem_get_width(self)
}
///|
/// Sets field `width` of `BKCanvasItem` to `v`.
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
pub fn CanvasItem::get_radius(self : CanvasItem) -> Float {
  ffi_CanvasItem_get_radius(self)
}
///|
/// Sets field `radius` of `BKCanvasItem` to `v`.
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
pub fn CanvasItem::get_size(self : CanvasItem) -> Float {
  ffi_CanvasItem_get_size(self)
}
///|
/// Sets field `size` of `BKCanvasItem` to `v`.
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
pub fn CanvasItem::get_start(self : CanvasItem) -> Float {
  ffi_CanvasItem_get_start(self)
}
///|
/// Sets field `start` of `BKCanvasItem` to `v`.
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
pub fn CanvasItem::get_extent(self : CanvasItem) -> Float {
  ffi_CanvasItem_get_extent(self)
}
///|
/// Sets field `extent` of `BKCanvasItem` to `v`.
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
pub fn CanvasItem::get_anchor(self : CanvasItem) -> Int {
  ffi_CanvasItem_get_anchor(self)
}
///|
/// Sets field `anchor` of `BKCanvasItem` to `v`.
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
pub fn CanvasItem::get_text_flags(self : CanvasItem) -> Int {
  ffi_CanvasItem_get_text_flags(self)
}
///|
/// Sets field `text_flags` of `BKCanvasItem` to `v`.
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
pub fn CanvasItem::get_clip_on(self : CanvasItem) -> Int {
  ffi_CanvasItem_get_clip_on(self)
}
///|
/// Sets field `clip_on` of `BKCanvasItem` to `v`.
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
/// Reads element `i` of array field `clip` (length 4) of `BKCanvasItem`; out-of-range `i` returns zero.
pub fn CanvasItem::get_clip(self : CanvasItem, i : Int) -> Float {
  ffi_CanvasItem_get_clip(self, i)
}
///|
/// Sets element `i` of array field `clip` (length 4) of `BKCanvasItem`; out-of-range `i` is ignored.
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
pub fn CanvasItem::get_fit(self : CanvasItem) -> Int {
  ffi_CanvasItem_get_fit(self)
}
///|
/// Sets field `fit` of `BKCanvasItem` to `v`.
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
pub fn CanvasItem::get_frame(self : CanvasItem) -> Int {
  ffi_CanvasItem_get_frame(self)
}
///|
/// Sets field `frame` of `BKCanvasItem` to `v`.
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
pub fn CanvasItem::get_no_hit(self : CanvasItem) -> Int {
  ffi_CanvasItem_get_no_hit(self)
}
///|
/// Sets field `no_hit` of `BKCanvasItem` to `v`.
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
/// Reads element `i` of array field `effect_inputs` (length 8) of `BKCanvasItem`; out-of-range `i` returns zero.
pub fn CanvasItem::get_effect_inputs(self : CanvasItem, i : Int) -> Int {
  ffi_CanvasItem_get_effect_inputs(self, i)
}
///|
/// Sets element `i` of array field `effect_inputs` (length 8) of `BKCanvasItem`; out-of-range `i` is ignored.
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
/// Sets field `effect_target` of `BKCanvasItem` to `v`.
pub fn CanvasItem::set_effect_target(self : CanvasItem, v : Int) -> Unit {
  ffi_CanvasItem_set_effect_target(self, v)
}

///|
/// Opaque boxed value struct wrapping the C `BKCustomEvent` struct.
#external
pub type CustomEvent

///|
extern "c" fn ffi_CustomEvent_new() -> CustomEvent = "mb_CustomEvent_new"

///|
/// Allocates a zero-initialised `BKCustomEvent` handle.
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
pub fn CustomEvent::get_type(self : CustomEvent) -> Int {
  ffi_CustomEvent_get_type(self)
}
///|
/// Sets field `type` of `BKCustomEvent` to `v`.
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
pub fn CustomEvent::get_x(self : CustomEvent) -> Float {
  ffi_CustomEvent_get_x(self)
}
///|
/// Sets field `x` of `BKCustomEvent` to `v`.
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
pub fn CustomEvent::get_y(self : CustomEvent) -> Float {
  ffi_CustomEvent_get_y(self)
}
///|
/// Sets field `y` of `BKCustomEvent` to `v`.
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
pub fn CustomEvent::get_button(self : CustomEvent) -> Int {
  ffi_CustomEvent_get_button(self)
}
///|
/// Sets field `button` of `BKCustomEvent` to `v`.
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
pub fn CustomEvent::get_mods(self : CustomEvent) -> Int {
  ffi_CustomEvent_get_mods(self)
}
///|
/// Sets field `mods` of `BKCustomEvent` to `v`.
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
pub fn CustomEvent::get_clicks(self : CustomEvent) -> Int {
  ffi_CustomEvent_get_clicks(self)
}
///|
/// Sets field `clicks` of `BKCustomEvent` to `v`.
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
pub fn CustomEvent::get_wheel_x(self : CustomEvent) -> Float {
  ffi_CustomEvent_get_wheel_x(self)
}
///|
/// Sets field `wheel_x` of `BKCustomEvent` to `v`.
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
pub fn CustomEvent::get_wheel_y(self : CustomEvent) -> Float {
  ffi_CustomEvent_get_wheel_y(self)
}
///|
/// Sets field `wheel_y` of `BKCustomEvent` to `v`.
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
pub fn CustomEvent::get_touch_id(self : CustomEvent) -> Int {
  ffi_CustomEvent_get_touch_id(self)
}
///|
/// Sets field `touch_id` of `BKCustomEvent` to `v`.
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
pub fn CustomEvent::get_touch_phase(self : CustomEvent) -> Int {
  ffi_CustomEvent_get_touch_phase(self)
}
///|
/// Sets field `touch_phase` of `BKCustomEvent` to `v`.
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
pub fn CustomEvent::get_magnify(self : CustomEvent) -> Float {
  ffi_CustomEvent_get_magnify(self)
}
///|
/// Sets field `magnify` of `BKCustomEvent` to `v`.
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
pub fn CustomEvent::get_rotate(self : CustomEvent) -> Float {
  ffi_CustomEvent_get_rotate(self)
}
///|
/// Sets field `rotate` of `BKCustomEvent` to `v`.
pub fn CustomEvent::set_rotate(self : CustomEvent, v : Float) -> Unit {
  ffi_CustomEvent_set_rotate(self, v)
}

///|
/// Opaque boxed value struct wrapping the C `BKCustomClass` struct.
#external
pub type CustomClass

///|
extern "c" fn ffi_CustomClass_new() -> CustomClass = "mb_CustomClass_new"

///|
/// Allocates a zero-initialised `BKCustomClass` handle.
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
pub fn CustomClass::get_natural_w(self : CustomClass) -> Int {
  ffi_CustomClass_get_natural_w(self)
}
///|
/// Sets field `natural_w` of `BKCustomClass` to `v`.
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
pub fn CustomClass::get_natural_h(self : CustomClass) -> Int {
  ffi_CustomClass_get_natural_h(self)
}
///|
/// Sets field `natural_h` of `BKCustomClass` to `v`.
pub fn CustomClass::set_natural_h(self : CustomClass, v : Int) -> Unit {
  ffi_CustomClass_set_natural_h(self, v)
}

///|
/// Opaque boxed value struct wrapping the C `BKTextSpan` struct.
#external
pub type TextSpan

///|
extern "c" fn ffi_TextSpan_new() -> TextSpan = "mb_TextSpan_new"

///|
/// Allocates a zero-initialised `BKTextSpan` handle.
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
pub fn TextSpan::get_start(self : TextSpan) -> Int {
  ffi_TextSpan_get_start(self)
}
///|
/// Sets field `start` of `BKTextSpan` to `v`.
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
pub fn TextSpan::get_end(self : TextSpan) -> Int {
  ffi_TextSpan_get_end(self)
}
///|
/// Sets field `end` of `BKTextSpan` to `v`.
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
/// Reads element `i` of array field `fg` (length 4) of `BKTextSpan`; out-of-range `i` returns zero.
pub fn TextSpan::get_fg(self : TextSpan, i : Int) -> Float {
  ffi_TextSpan_get_fg(self, i)
}
///|
/// Sets element `i` of array field `fg` (length 4) of `BKTextSpan`; out-of-range `i` is ignored.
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
/// Reads element `i` of array field `bg` (length 4) of `BKTextSpan`; out-of-range `i` returns zero.
pub fn TextSpan::get_bg(self : TextSpan, i : Int) -> Float {
  ffi_TextSpan_get_bg(self, i)
}
///|
/// Sets element `i` of array field `bg` (length 4) of `BKTextSpan`; out-of-range `i` is ignored.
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
/// Sets field `has_bg` of `BKTextSpan` to `v`.
pub fn TextSpan::set_has_bg(self : TextSpan, v : Int) -> Unit {
  ffi_TextSpan_set_has_bg(self, v)
}

///|
/// Opaque boxed value struct wrapping the C `BKImeEvent` struct.
#external
pub type ImeEvent

///|
extern "c" fn ffi_ImeEvent_new() -> ImeEvent = "mb_ImeEvent_new"

///|
/// Allocates a zero-initialised `BKImeEvent` handle.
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
pub fn ImeEvent::get_cursor_pos(self : ImeEvent) -> Int {
  ffi_ImeEvent_get_cursor_pos(self)
}
///|
/// Sets field `cursor_pos` of `BKImeEvent` to `v`.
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
pub fn ImeEvent::get_sel_start(self : ImeEvent) -> Int {
  ffi_ImeEvent_get_sel_start(self)
}
///|
/// Sets field `sel_start` of `BKImeEvent` to `v`.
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
pub fn ImeEvent::get_sel_end(self : ImeEvent) -> Int {
  ffi_ImeEvent_get_sel_end(self)
}
///|
/// Sets field `sel_end` of `BKImeEvent` to `v`.
pub fn ImeEvent::set_sel_end(self : ImeEvent, v : Int) -> Unit {
  ffi_ImeEvent_set_sel_end(self, v)
}

///|
/// Opaque boxed value struct wrapping the C `BKImeState` struct.
#external
pub type ImeState

///|
extern "c" fn ffi_ImeState_new() -> ImeState = "mb_ImeState_new"

///|
/// Allocates a zero-initialised `BKImeState` handle.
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
pub fn ImeState::get_enabled(self : ImeState) -> Int {
  ffi_ImeState_get_enabled(self)
}
///|
/// Sets field `enabled` of `BKImeState` to `v`.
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
pub fn ImeState::get_restart(self : ImeState) -> Int {
  ffi_ImeState_get_restart(self)
}
///|
/// Sets field `restart` of `BKImeState` to `v`.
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
pub fn ImeState::get_x(self : ImeState) -> Int {
  ffi_ImeState_get_x(self)
}
///|
/// Sets field `x` of `BKImeState` to `v`.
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
pub fn ImeState::get_y(self : ImeState) -> Int {
  ffi_ImeState_get_y(self)
}
///|
/// Sets field `y` of `BKImeState` to `v`.
pub fn ImeState::set_y(self : ImeState, v : Int) -> Unit {
  ffi_ImeState_set_y(self, v)
}

///|
/// Opaque boxed value struct wrapping the C `BKA11yNode` struct.
#external
pub type A11yNode

///|
extern "c" fn ffi_A11yNode_new() -> A11yNode = "mb_A11yNode_new"

///|
/// Allocates a zero-initialised `BKA11yNode` handle.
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
pub fn A11yNode::get_id(self : A11yNode) -> UInt64 {
  ffi_A11yNode_get_id(self)
}
///|
/// Sets field `id` of `BKA11yNode` to `v`.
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
pub fn A11yNode::get_parent(self : A11yNode) -> Int {
  ffi_A11yNode_get_parent(self)
}
///|
/// Sets field `parent` of `BKA11yNode` to `v`.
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
pub fn A11yNode::get_role(self : A11yNode) -> Int {
  ffi_A11yNode_get_role(self)
}
///|
/// Sets field `role` of `BKA11yNode` to `v`.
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
pub fn A11yNode::get_level(self : A11yNode) -> Int {
  ffi_A11yNode_get_level(self)
}
///|
/// Sets field `level` of `BKA11yNode` to `v`.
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
pub fn A11yNode::get_flags(self : A11yNode) -> Int {
  ffi_A11yNode_get_flags(self)
}
///|
/// Sets field `flags` of `BKA11yNode` to `v`.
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
pub fn A11yNode::get_x(self : A11yNode) -> Float {
  ffi_A11yNode_get_x(self)
}
///|
/// Sets field `x` of `BKA11yNode` to `v`.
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
pub fn A11yNode::get_y(self : A11yNode) -> Float {
  ffi_A11yNode_get_y(self)
}
///|
/// Sets field `y` of `BKA11yNode` to `v`.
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
pub fn A11yNode::get_w(self : A11yNode) -> Float {
  ffi_A11yNode_get_w(self)
}
///|
/// Sets field `w` of `BKA11yNode` to `v`.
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
pub fn A11yNode::get_h(self : A11yNode) -> Float {
  ffi_A11yNode_get_h(self)
}
///|
/// Sets field `h` of `BKA11yNode` to `v`.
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
pub fn A11yNode::get_num(self : A11yNode) -> Double {
  ffi_A11yNode_get_num(self)
}
///|
/// Sets field `num` of `BKA11yNode` to `v`.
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
pub fn A11yNode::get_min(self : A11yNode) -> Double {
  ffi_A11yNode_get_min(self)
}
///|
/// Sets field `min` of `BKA11yNode` to `v`.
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
pub fn A11yNode::get_max(self : A11yNode) -> Double {
  ffi_A11yNode_get_max(self)
}
///|
/// Sets field `max` of `BKA11yNode` to `v`.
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
pub fn A11yNode::get_step(self : A11yNode) -> Double {
  ffi_A11yNode_get_step(self)
}
///|
/// Sets field `step` of `BKA11yNode` to `v`.
pub fn A11yNode::set_step(self : A11yNode, v : Double) -> Unit {
  ffi_A11yNode_set_step(self, v)
}

///|
/// Opaque boxed value struct wrapping the C `BKA11yRequest` struct.
#external
pub type A11yRequest

///|
extern "c" fn ffi_A11yRequest_new() -> A11yRequest = "mb_A11yRequest_new"

///|
/// Allocates a zero-initialised `BKA11yRequest` handle.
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
pub fn A11yRequest::get_id(self : A11yRequest) -> UInt64 {
  ffi_A11yRequest_get_id(self)
}
///|
/// Sets field `id` of `BKA11yRequest` to `v`.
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
pub fn A11yRequest::get_action(self : A11yRequest) -> Int {
  ffi_A11yRequest_get_action(self)
}
///|
/// Sets field `action` of `BKA11yRequest` to `v`.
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
/// Sets field `num` of `BKA11yRequest` to `v`.
pub fn A11yRequest::set_num(self : A11yRequest, v : Double) -> Unit {
  ffi_A11yRequest_set_num(self, v)
}

///|
/// Opaque boxed value struct wrapping the C `BKWindowCallbacks` struct.
#external
pub type WindowCallbacks

///|
extern "c" fn ffi_WindowCallbacks_new() -> WindowCallbacks = "mb_WindowCallbacks_new"

///|
/// Allocates a zero-initialised `BKWindowCallbacks` handle.
pub fn WindowCallbacks::new() -> WindowCallbacks {
  ffi_WindowCallbacks_new()
}

///|
/// Opaque boxed value struct wrapping the C `BKShellCallbacks` struct.
#external
pub type ShellCallbacks

///|
extern "c" fn ffi_ShellCallbacks_new() -> ShellCallbacks = "mb_ShellCallbacks_new"

///|
/// Allocates a zero-initialised `BKShellCallbacks` handle.
pub fn ShellCallbacks::new() -> ShellCallbacks {
  ffi_ShellCallbacks_new()
}

///|
/// Opaque boxed value struct wrapping the C `BKWidgetDraw` struct.
#external
pub type WidgetDraw

///|
extern "c" fn ffi_WidgetDraw_new() -> WidgetDraw = "mb_WidgetDraw_new"

///|
/// Allocates a zero-initialised `BKWidgetDraw` handle.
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
pub fn WidgetDraw::get_align(self : WidgetDraw) -> Int {
  ffi_WidgetDraw_get_align(self)
}
///|
/// Sets field `align` of `BKWidgetDraw` to `v`.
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
/// Reads element `i` of array field `rect` (length 4) of `BKWidgetDraw`; out-of-range `i` returns zero.
pub fn WidgetDraw::get_rect(self : WidgetDraw, i : Int) -> Float {
  ffi_WidgetDraw_get_rect(self, i)
}
///|
/// Sets element `i` of array field `rect` (length 4) of `BKWidgetDraw`; out-of-range `i` is ignored.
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
/// Reads element `i` of array field `clip` (length 4) of `BKWidgetDraw`; out-of-range `i` returns zero.
pub fn WidgetDraw::get_clip(self : WidgetDraw, i : Int) -> Float {
  ffi_WidgetDraw_get_clip(self, i)
}
///|
/// Sets element `i` of array field `clip` (length 4) of `BKWidgetDraw`; out-of-range `i` is ignored.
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
/// Reads element `i` of array field `text_rect` (length 4) of `BKWidgetDraw`; out-of-range `i` returns zero.
pub fn WidgetDraw::get_text_rect(self : WidgetDraw, i : Int) -> Float {
  ffi_WidgetDraw_get_text_rect(self, i)
}
///|
/// Sets element `i` of array field `text_rect` (length 4) of `BKWidgetDraw`; out-of-range `i` is ignored.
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
/// Reads element `i` of array field `color` (length 4) of `BKWidgetDraw`; out-of-range `i` returns zero.
pub fn WidgetDraw::get_color(self : WidgetDraw, i : Int) -> Float {
  ffi_WidgetDraw_get_color(self, i)
}
///|
/// Sets element `i` of array field `color` (length 4) of `BKWidgetDraw`; out-of-range `i` is ignored.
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
/// Reads element `i` of array field `aux` (length 4) of `BKWidgetDraw`; out-of-range `i` returns zero.
pub fn WidgetDraw::get_aux(self : WidgetDraw, i : Int) -> Float {
  ffi_WidgetDraw_get_aux(self, i)
}
///|
/// Sets element `i` of array field `aux` (length 4) of `BKWidgetDraw`; out-of-range `i` is ignored.
pub fn WidgetDraw::set_aux(self : WidgetDraw, i : Int, v : Float) -> Unit {
  ffi_WidgetDraw_set_aux(self, i, v)
}

///|
/// Opaque boxed value struct wrapping the C `BKEase` struct.
#external
pub type Ease

///|
extern "c" fn ffi_Ease_new() -> Ease = "mb_Ease_new"

///|
/// Allocates a zero-initialised `BKEase` handle.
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
pub fn Ease::get_kind(self : Ease) -> Int {
  ffi_Ease_get_kind(self)
}
///|
/// Sets field `kind` of `BKEase` to `v`.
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
pub fn Ease::get_mode(self : Ease) -> Int {
  ffi_Ease_get_mode(self)
}
///|
/// Sets field `mode` of `BKEase` to `v`.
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
pub fn Ease::get_table(self : Ease) -> Int {
  ffi_Ease_get_table(self)
}
///|
/// Sets field `table` of `BKEase` to `v`.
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
/// Sets element `i` of array field `p` (length 4) of `BKEase`; out-of-range `i` is ignored.
pub fn Ease::set_p(self : Ease, i : Int, v : Float) -> Unit {
  ffi_Ease_set_p(self, i, v)
}

///|
/// Opaque boxed value struct wrapping the C `BKSpring` struct.
#external
pub type Spring

///|
extern "c" fn ffi_Spring_new() -> Spring = "mb_Spring_new"

///|
/// Allocates a zero-initialised `BKSpring` handle.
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
pub fn Spring::get_stiffness(self : Spring) -> Float {
  ffi_Spring_get_stiffness(self)
}
///|
/// Sets field `stiffness` of `BKSpring` to `v`.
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
pub fn Spring::get_damping(self : Spring) -> Float {
  ffi_Spring_get_damping(self)
}
///|
/// Sets field `damping` of `BKSpring` to `v`.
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
pub fn Spring::get_mass(self : Spring) -> Float {
  ffi_Spring_get_mass(self)
}
///|
/// Sets field `mass` of `BKSpring` to `v`.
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
pub fn Spring::get_velocity(self : Spring) -> Float {
  ffi_Spring_get_velocity(self)
}
///|
/// Sets field `velocity` of `BKSpring` to `v`.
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
pub fn Spring::get_rest_delta(self : Spring) -> Float {
  ffi_Spring_get_rest_delta(self)
}
///|
/// Sets field `rest_delta` of `BKSpring` to `v`.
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
pub fn Spring::get_rest_speed(self : Spring) -> Float {
  ffi_Spring_get_rest_speed(self)
}
///|
/// Sets field `rest_speed` of `BKSpring` to `v`.
pub fn Spring::set_rest_speed(self : Spring, v : Float) -> Unit {
  ffi_Spring_set_rest_speed(self, v)
}

///|
/// Opaque boxed value struct wrapping the C `BKInertia` struct.
#external
pub type Inertia

///|
extern "c" fn ffi_Inertia_new() -> Inertia = "mb_Inertia_new"

///|
/// Allocates a zero-initialised `BKInertia` handle.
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
pub fn Inertia::get_velocity(self : Inertia) -> Float {
  ffi_Inertia_get_velocity(self)
}
///|
/// Sets field `velocity` of `BKInertia` to `v`.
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
pub fn Inertia::get_power(self : Inertia) -> Float {
  ffi_Inertia_get_power(self)
}
///|
/// Sets field `power` of `BKInertia` to `v`.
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
pub fn Inertia::get_time_constant(self : Inertia) -> Float {
  ffi_Inertia_get_time_constant(self)
}
///|
/// Sets field `time_constant` of `BKInertia` to `v`.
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
pub fn Inertia::get_min(self : Inertia) -> Float {
  ffi_Inertia_get_min(self)
}
///|
/// Sets field `min` of `BKInertia` to `v`.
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
pub fn Inertia::get_max(self : Inertia) -> Float {
  ffi_Inertia_get_max(self)
}
///|
/// Sets field `max` of `BKInertia` to `v`.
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
pub fn Inertia::get_bounce_stiffness(self : Inertia) -> Float {
  ffi_Inertia_get_bounce_stiffness(self)
}
///|
/// Sets field `bounce_stiffness` of `BKInertia` to `v`.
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
pub fn Inertia::get_bounce_damping(self : Inertia) -> Float {
  ffi_Inertia_get_bounce_damping(self)
}
///|
/// Sets field `bounce_damping` of `BKInertia` to `v`.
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
pub fn Inertia::get_rest_delta(self : Inertia) -> Float {
  ffi_Inertia_get_rest_delta(self)
}
///|
/// Sets field `rest_delta` of `BKInertia` to `v`.
pub fn Inertia::set_rest_delta(self : Inertia, v : Float) -> Unit {
  ffi_Inertia_set_rest_delta(self, v)
}

///|
/// Opaque boxed value struct wrapping the C `BKAnimClass` struct.
#external
pub type AnimClass

///|
extern "c" fn ffi_AnimClass_new() -> AnimClass = "mb_AnimClass_new"

///|
/// Allocates a zero-initialised `BKAnimClass` handle.
pub fn AnimClass::new() -> AnimClass {
  ffi_AnimClass_new()
}

///|
/// Opaque boxed value struct wrapping the C `BKTrack` struct.
#external
pub type Track

///|
extern "c" fn ffi_Track_new() -> Track = "mb_Track_new"

///|
/// Allocates a zero-initialised `BKTrack` handle.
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
pub fn Track::get_prop(self : Track) -> Int {
  ffi_Track_get_prop(self)
}
///|
/// Sets field `prop` of `BKTrack` to `v`.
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
pub fn Track::get_n(self : Track) -> Int {
  ffi_Track_get_n(self)
}
///|
/// Sets field `n` of `BKTrack` to `v`.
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
pub fn Track::get_nkeys(self : Track) -> Int {
  ffi_Track_get_nkeys(self)
}
///|
/// Sets field `nkeys` of `BKTrack` to `v`.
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
pub fn Track::get_unit(self : Track) -> Int {
  ffi_Track_get_unit(self)
}
///|
/// Sets field `unit` of `BKTrack` to `v`.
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
pub fn Track::get_from(self : Track) -> Int {
  ffi_Track_get_from(self)
}
///|
/// Sets field `from` of `BKTrack` to `v`.
pub fn Track::set_from(self : Track, v : Int) -> Unit {
  ffi_Track_set_from(self, v)
}

///|
/// Opaque boxed value struct wrapping the C `BKMotionVars` struct.
#external
pub type MotionVars

///|
extern "c" fn ffi_MotionVars_new() -> MotionVars = "mb_MotionVars_new"

///|
/// Allocates a zero-initialised `BKMotionVars` handle.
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
pub fn MotionVars::get_duration(self : MotionVars) -> Double {
  ffi_MotionVars_get_duration(self)
}
///|
/// Sets field `duration` of `BKMotionVars` to `v`.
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
pub fn MotionVars::get_delay(self : MotionVars) -> Double {
  ffi_MotionVars_get_delay(self)
}
///|
/// Sets field `delay` of `BKMotionVars` to `v`.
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
pub fn MotionVars::get_repeat(self : MotionVars) -> Int {
  ffi_MotionVars_get_repeat(self)
}
///|
/// Sets field `repeat` of `BKMotionVars` to `v`.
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
pub fn MotionVars::get_time_scale(self : MotionVars) -> Double {
  ffi_MotionVars_get_time_scale(self)
}
///|
/// Sets field `time_scale` of `BKMotionVars` to `v`.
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
pub fn MotionVars::get_paused(self : MotionVars) -> Int {
  ffi_MotionVars_get_paused(self)
}
///|
/// Sets field `paused` of `BKMotionVars` to `v`.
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
/// Returns a copy of nested struct field `ease` of `BKMotionVars`.
pub fn MotionVars::get_ease(self : MotionVars) -> Ease {
  ffi_MotionVars_get_ease(self)
}
///|
/// Copies `sub` into nested struct field `ease` of `BKMotionVars`.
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
pub fn MotionVars::get_kind(self : MotionVars) -> Int {
  ffi_MotionVars_get_kind(self)
}
///|
/// Sets field `kind` of `BKMotionVars` to `v`.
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
/// Returns a copy of nested struct field `spring` of `BKMotionVars`.
pub fn MotionVars::get_spring(self : MotionVars) -> Spring {
  ffi_MotionVars_get_spring(self)
}
///|
/// Copies `sub` into nested struct field `spring` of `BKMotionVars`.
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
/// Returns a copy of nested struct field `inertia` of `BKMotionVars`.
pub fn MotionVars::get_inertia(self : MotionVars) -> Inertia {
  ffi_MotionVars_get_inertia(self)
}
///|
/// Copies `sub` into nested struct field `inertia` of `BKMotionVars`.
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
pub fn MotionVars::get_overwrite(self : MotionVars) -> Int {
  ffi_MotionVars_get_overwrite(self)
}
///|
/// Sets field `overwrite` of `BKMotionVars` to `v`.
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
pub fn MotionVars::get_immediate(self : MotionVars) -> Int {
  ffi_MotionVars_get_immediate(self)
}
///|
/// Sets field `immediate` of `BKMotionVars` to `v`.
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
/// Sets field `events` of `BKMotionVars` to `v`.
pub fn MotionVars::set_events(self : MotionVars, v : Int) -> Unit {
  ffi_MotionVars_set_events(self, v)
}

///|
/// Opaque boxed value struct wrapping the C `BKStagger` struct.
#external
pub type Stagger

///|
extern "c" fn ffi_Stagger_new() -> Stagger = "mb_Stagger_new"

///|
/// Allocates a zero-initialised `BKStagger` handle.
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
/// Returns a copy of nested struct field `ease` of `BKStagger`.
pub fn Stagger::get_ease(self : Stagger) -> Ease {
  ffi_Stagger_get_ease(self)
}
///|
/// Copies `sub` into nested struct field `ease` of `BKStagger`.
pub fn Stagger::set_ease(self : Stagger, v : Ease) -> Unit {
  ffi_Stagger_set_ease(self, v)
}

///|
/// Opaque boxed value struct wrapping the C `BuiWidgetBase` struct.
#external
pub type WidgetBase

///|
extern "c" fn ffi_WidgetBase_new() -> WidgetBase = "mb_WidgetBase_new"

///|
/// Allocates a zero-initialised `BuiWidgetBase` handle.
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
/// Reads element `i` of array field `rect` (length 4) of `BuiWidgetBase`; out-of-range `i` returns zero.
pub fn WidgetBase::get_rect(self : WidgetBase, i : Int) -> Float {
  ffi_WidgetBase_get_rect(self, i)
}
///|
/// Sets element `i` of array field `rect` (length 4) of `BuiWidgetBase`; out-of-range `i` is ignored.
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
pub fn WidgetBase::get_rad(self : WidgetBase) -> Float {
  ffi_WidgetBase_get_rad(self)
}
///|
/// Sets field `rad` of `BuiWidgetBase` to `v`.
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
pub fn WidgetBase::get_radi(self : WidgetBase) -> Float {
  ffi_WidgetBase_get_radi(self)
}
///|
/// Sets field `radi` of `BuiWidgetBase` to `v`.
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
pub fn WidgetBase::get_corners(self : WidgetBase) -> Int {
  ffi_WidgetBase_get_corners(self)
}
///|
/// Sets field `corners` of `BuiWidgetBase` to `v`.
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
/// Reads element `i` of array field `inner1` (length 4) of `BuiWidgetBase`; out-of-range `i` returns zero.
pub fn WidgetBase::get_inner1(self : WidgetBase, i : Int) -> Float {
  ffi_WidgetBase_get_inner1(self, i)
}
///|
/// Sets element `i` of array field `inner1` (length 4) of `BuiWidgetBase`; out-of-range `i` is ignored.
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
/// Reads element `i` of array field `inner2` (length 4) of `BuiWidgetBase`; out-of-range `i` returns zero.
pub fn WidgetBase::get_inner2(self : WidgetBase, i : Int) -> Float {
  ffi_WidgetBase_get_inner2(self, i)
}
///|
/// Sets element `i` of array field `inner2` (length 4) of `BuiWidgetBase`; out-of-range `i` is ignored.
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
/// Reads element `i` of array field `outline` (length 4) of `BuiWidgetBase`; out-of-range `i` returns zero.
pub fn WidgetBase::get_outline(self : WidgetBase, i : Int) -> Float {
  ffi_WidgetBase_get_outline(self, i)
}
///|
/// Sets element `i` of array field `outline` (length 4) of `BuiWidgetBase`; out-of-range `i` is ignored.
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
/// Reads element `i` of array field `emboss` (length 4) of `BuiWidgetBase`; out-of-range `i` returns zero.
pub fn WidgetBase::get_emboss(self : WidgetBase, i : Int) -> Float {
  ffi_WidgetBase_get_emboss(self, i)
}
///|
/// Sets element `i` of array field `emboss` (length 4) of `BuiWidgetBase`; out-of-range `i` is ignored.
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
pub fn WidgetBase::get_shade_horizontal(self : WidgetBase) -> Int {
  ffi_WidgetBase_get_shade_horizontal(self)
}
///|
/// Sets field `shade_horizontal` of `BuiWidgetBase` to `v`.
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
pub fn WidgetBase::get_alpha_checker(self : WidgetBase) -> Int {
  ffi_WidgetBase_get_alpha_checker(self)
}
///|
/// Sets field `alpha_checker` of `BuiWidgetBase` to `v`.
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
pub fn WidgetBase::get_pixelsize(self : WidgetBase) -> Float {
  ffi_WidgetBase_get_pixelsize(self)
}
///|
/// Sets field `pixelsize` of `BuiWidgetBase` to `v`.
pub fn WidgetBase::set_pixelsize(self : WidgetBase, v : Float) -> Unit {
  ffi_WidgetBase_set_pixelsize(self, v)
}

///|
/// Opaque boxed value struct wrapping the C `BuiPixmap` struct.
#external
pub type Pixmap

///|
extern "c" fn ffi_Pixmap_new() -> Pixmap = "mb_Pixmap_new"

///|
/// Allocates a zero-initialised `BuiPixmap` handle.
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
pub fn Pixmap::get_key(self : Pixmap) -> UInt64 {
  ffi_Pixmap_get_key(self)
}
///|
/// Sets field `key` of `BuiPixmap` to `v`.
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
pub fn Pixmap::get_format(self : Pixmap) -> Int {
  ffi_Pixmap_get_format(self)
}
///|
/// Sets field `format` of `BuiPixmap` to `v`.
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
pub fn Pixmap::get_stream(self : Pixmap) -> UInt64 {
  ffi_Pixmap_get_stream(self)
}
///|
/// Sets field `stream` of `BuiPixmap` to `v`.
pub fn Pixmap::set_stream(self : Pixmap, v : UInt64) -> Unit {
  ffi_Pixmap_set_stream(self, v)
}

///|
/// Opaque boxed value struct wrapping the C `BuiMeshVertex` struct.
#external
pub type MeshVertex

///|
extern "c" fn ffi_MeshVertex_new() -> MeshVertex = "mb_MeshVertex_new"

///|
/// Allocates a zero-initialised `BuiMeshVertex` handle.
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
pub fn MeshVertex::get_x(self : MeshVertex) -> Float {
  ffi_MeshVertex_get_x(self)
}
///|
/// Sets field `x` of `BuiMeshVertex` to `v`.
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
pub fn MeshVertex::get_y(self : MeshVertex) -> Float {
  ffi_MeshVertex_get_y(self)
}
///|
/// Sets field `y` of `BuiMeshVertex` to `v`.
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
pub fn MeshVertex::get_u(self : MeshVertex) -> Float {
  ffi_MeshVertex_get_u(self)
}
///|
/// Sets field `u` of `BuiMeshVertex` to `v`.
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
pub fn MeshVertex::get_v(self : MeshVertex) -> Float {
  ffi_MeshVertex_get_v(self)
}
///|
/// Sets field `v` of `BuiMeshVertex` to `v`.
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
pub fn MeshVertex::get_col(self : MeshVertex) -> Int {
  ffi_MeshVertex_get_col(self)
}
///|
/// Sets field `col` of `BuiMeshVertex` to `v`.
pub fn MeshVertex::set_col(self : MeshVertex, v : Int) -> Unit {
  ffi_MeshVertex_set_col(self, v)
}

///|
/// Opaque boxed value struct wrapping the C `BuiGpuX11Window` struct.
#external
pub type GpuX11Window

///|
extern "c" fn ffi_GpuX11Window_new() -> GpuX11Window = "mb_GpuX11Window_new"

///|
/// Allocates a zero-initialised `BuiGpuX11Window` handle.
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
pub fn GpuX11Window::get_window(self : GpuX11Window) -> Int {
  ffi_GpuX11Window_get_window(self)
}
///|
/// Sets field `window` of `BuiGpuX11Window` to `v`.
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
pub fn GpuX11Window::get_visual(self : GpuX11Window) -> Int {
  ffi_GpuX11Window_get_visual(self)
}
///|
/// Sets field `visual` of `BuiGpuX11Window` to `v`.
pub fn GpuX11Window::set_visual(self : GpuX11Window, v : Int) -> Unit {
  ffi_GpuX11Window_set_visual(self, v)
}

