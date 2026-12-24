// Hand-written runtime helpers for the @bui bindings.

///|
/// An opaque `const char *` coming from C. It may be NULL; use `cstr_to_opt`
/// (or the generated wrappers, which do it for you) before turning it into a
/// MoonBit `String`.
#external
pub type CStr

///|
#borrow(p)
extern "c" fn cstr_is_null_ffi(p : CStr) -> Bool = "mb_cstr_is_null"

///|
#borrow(p)
extern "c" fn cstr_to_string_ffi(p : CStr) -> String = "mb_cstr_to_string"

///|
fn cstr_to_opt(p : CStr) -> String? {
  if cstr_is_null_ffi(p) {
    None
  } else {
    Some(cstr_to_string_ffi(p))
  }
}

///|
/// Number of bytes in a `Bytes` value (its length).
pub fn bytes_len(b : Bytes) -> Int {
  b.length()
}

///|
/// Blocks until the kit's background font-index thread has finished.
///
/// The kit starts that thread on the first text call (`BUI_text_native`,
/// `BUI_text_measure`, `BK_render` of a window with text, ...). A process
/// that exits before the thread finishes can crash inside the C runtime's
/// exit handlers, because the thread is still reading and writing the font
/// index cache. Short-lived programs (tests, headless renderers) should call
/// this before returning; long-running applications never need it.
///
/// It is implemented with public C API only: a lookup of a family name that
/// is not a generic keyword waits for the index (see `face_lookup` in the
/// kit).
pub fn text_sync() -> Unit {
  let a : FixedArray[Float] = [0.0]
  let d : FixedArray[Float] = [0.0]
  let g : FixedArray[Float] = [0.0]
  let _ = text_vmetrics("__bui_sync__", 0, a, d, g)
}

///|
extern "c" fn cstr_raw_to_string_ffi(raw : UInt64) -> String = "mbx_cstr_raw_to_string"

///|
/// Decodes a `const char *` passed as an integer address (callback `ref`
/// fields) into a MoonBit `String` by copying its bytes; address 0 yields `""`.
/// Only pass an address that is either 0 or a valid NUL-terminated C string
/// (never an opaque handle/token address). The C string is not freed.
pub fn cstr_from_raw(raw : UInt64) -> String {
  if raw == 0UL {
    ""
  } else {
    cstr_raw_to_string_ffi(raw)
  }
}

///|
#borrow(s)
extern "c" fn cstr_alloc_raw_ffi(s : String) -> UInt64 = "mbx_cstr_alloc"

///|
/// Allocates a NUL-terminated UTF-8 copy of `s` with malloc and returns its
/// address (for passing MoonBit strings to C callbacks that take ownership).
///
/// The pointer is a raw `UInt64` address, not tracked by the MoonBit GC. Only
/// pass it to C APIs that take ownership and later call `free()` on it (such as
/// a `HostOps.clipboard_get` return value or a `ref` string handed to event
/// decoding); otherwise release it with `cstr_free` once C is done borrowing it.
/// Use `cstr_from_raw` to copy a C string back into a MoonBit `String` without
/// freeing it.
pub fn cstr_alloc(s : String) -> UInt64 {
  cstr_alloc_raw_ffi(s)
}

///|
extern "c" fn mbx_cstr_free_ffi(p : UInt64) -> Unit = "mbx_cstr_free"

///|
/// Frees a `malloc`'d pointer returned by `cstr_alloc` (`0` is a no-op).
/// Never free a pointer not allocated by `cstr_alloc` or already freed/owned
/// by a C API (double free).
pub fn cstr_free(p : UInt64) -> Unit {
  mbx_cstr_free_ffi(p)
}
