// Hand-written runtime helpers for the @bui bindings.

///|
/// Opaque wrapper around a C `const char *` pointer used inside this package's
/// FFI declarations to represent C string pointers, which may be NULL.
///
/// Downstream users normally never handle `CStr` values directly: the public
/// 1:1 C wrapper functions already convert C string results into MoonBit
/// `String?` (`None` when the C pointer is NULL, otherwise a freshly allocated
/// MoonBit `String` copied from its UTF-8 bytes) or `String` (where NULL maps to
/// `""`) on your behalf. The helper `cstr_to_opt` is private to package
/// `justjavac/bui` (declared without `pub`) and **cannot** be called from
/// external packages. If you are given a raw C string address as a `UInt64`
/// (such as a string `ref` pointer in a callback), use the public
/// `cstr_from_raw` function while the C string is alive to copy it into a
/// `String`.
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
/// Returns the number of bytes in `b` (identical to `b.length()`, computed in
/// O(1)). `Bytes` is a raw byte buffer, so this is always a byte count — unlike
/// `String.length()`, which counts UTF-16 code units in MoonBit. Never negative.
pub fn bytes_len(b : Bytes) -> Int {
  b.length()
}

///|
/// Blocks the calling thread until the text engine's background font-index
/// thread has finished building the system font index (or builds the index
/// synchronously on this thread if no background build was started).
///
/// The font index is warmed on a background OS thread started on the first
/// text engine initialization/use (`BUI_text_native`, text measurement/draw,
/// rendering text). Short-lived processes (unit tests, headless renderers,
/// CLI screenshot tools) that exit while that worker is still reading and
/// writing font-index/static cache memory can crash inside C runtime exit
/// handlers. Call `text_sync()` on the main thread after your text/render work
/// is finished and before `main` returns or calls process exit. Long-running
/// GUI apps that exit via normal window shutdown rarely need it, and calling
/// it after any other lookup has already waited is cheap.
///
/// Implementation details (verified in `gpu/intern/gpu_fonts.c` and
/// `gpu/intern/gpu_raster.c`): calls public C API `BUI_text_vmetrics` through
/// `text_vmetrics("__bui_sync__", 0, ...)`. `"__bui_sync__"` is not a CSS generic
/// family keyword, so font lookup reaches `face_lookup` -> `gpu_font_named` ->
/// `index_ready()`, which uses a process-wide run-once guard (`InitOnceExecuteOnce`
/// on Windows, `pthread_once` + `pthread_join`/`WaitForSingleObject` elsewhere)
/// to wait for the warm thread once and close/join it. Later calls reuse the
/// completed run-once result and do not block on a thread again. The vertical
/// metrics result (`Int` 0/1 — the synthetic family name normally matches no
/// installed font, so `0`) and out-parameter floats are discarded; no global
/// sink, host, or style state is changed.
pub fn text_sync() -> Unit {
  let a : FixedArray[Float] = [0.0]
  let d : FixedArray[Float] = [0.0]
  let g : FixedArray[Float] = [0.0]
  let _ = text_vmetrics("__bui_sync__", 0, a, d, g)
}

///|
extern "c" fn cstr_raw_to_string_ffi(raw : UInt64) -> String = "mbx_cstr_raw_to_string"

///|
/// Copies a NUL-terminated UTF-8 C string at raw memory address `raw` into a
/// freshly allocated MoonBit `String` (UTF-8 bytes decoded to UTF-16 in C).
///
/// `raw == 0UL` (a NULL pointer address) returns `""` immediately without
/// touching memory. For nonzero `raw`, reads bytes up to (not including) the
/// first NUL byte and never frees or modifies the C string; the returned
/// `String` is an independent MoonBit value that remains valid even if the C
/// buffer is freed immediately afterwards.
///
/// Safety contract: `raw` must be either `0UL` or the address of a readable,
/// NUL-terminated C string that is alive for the duration of this call. Never
/// pass arbitrary integer tokens or handle addresses (`node_addr` results,
/// handle box addresses, `ref_addr` values that are item pointers, etc.) — doing
/// so dereferences arbitrary memory and can crash or decode garbage. Typical
/// valid uses are string `ref_addr` values in `HostOps.emit` (`BK_EV_KEY`,
/// `BK_EV_KEYRELEASE`) read **during** the callback, or an address obtained
/// from `cstr_alloc` that you have not freed yet. If you also own the C buffer
/// (e.g. allocated with `cstr_alloc`) and want to release it after copying,
/// call `cstr_free(raw)` yourself after `cstr_from_raw(raw)`.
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
/// Allocates a NUL-terminated UTF-8 C string copy of `s` with C `malloc` and
/// returns its raw address as a `UInt64` (the address lives outside the
/// MoonBit heap, so GC movement of MoonBit objects never affects it).
///
/// `""` produces a valid non-NULL C string containing only a NUL terminator
/// (unless allocation fails). If an embedded NUL exists in `s`, C string
/// consumers reading up to NUL only see bytes before the first NUL. Returns
/// `0UL` on `malloc` failure (NULL address).
///
/// Ownership and lifetime (not tracked by GC — no finalizer):
/// - Exactly one owner must eventually free the buffer. If you pass the address
///   to a C API/callback that explicitly **takes ownership** of a `malloc`'d
///   string and later calls C `free()`, never call `cstr_free` on it afterwards
///   (double free).
/// - If C merely borrows the string for a bounded duration, keep the allocation
///   alive until C is finished and then call `cstr_free(p)` yourself exactly
///   once. Until freed, you can read a copy of it back into MoonBit with
///   `cstr_from_raw(p)` (which does not free it).
///
/// Note for `HostOps.clipboard_get`: you do **not** need `cstr_alloc` there —
/// `HostOps.clipboard_get` returns `String?` and its trampoline already calls
/// this allocator on `Some(s)` and hands that owned pointer to kit, which
/// `free()`s it. `cstr_alloc` is for manual C string pointer interop through
/// raw `UInt64` addresses (such as custom C shim signatures taking an owned
/// `char *` or caller-managed string buffer).
pub fn cstr_alloc(s : String) -> UInt64 {
  cstr_alloc_raw_ffi(s)
}

///|
extern "c" fn mbx_cstr_free_ffi(p : UInt64) -> Unit = "mbx_cstr_free"

///|
/// Frees a `malloc`'d pointer previously returned by `cstr_alloc` (calls C
/// `free()` on the address). Passing `p == 0UL` is a safe no-op (guarded before
/// calling `free`).
///
/// Never pass:
/// - a borrowed C string pointer (string literals, kit-owned strings,
///   `BKCustomEvent.text`/`keysym` pointers from events, pointers from C getters);
/// - a pointer already freed by an earlier `cstr_free`, or ownership of which
///   was already transferred to a C API that frees it (double free / heap
///   corruption);
/// - any MoonBit object/handle box address or non-`malloc` pointer.
///
/// After `cstr_free(p)` the address is dangling: do not read it with
/// `cstr_from_raw` or free it again. Copies previously made with `cstr_from_raw`
/// are unaffected and remain valid MoonBit strings.
pub fn cstr_free(p : UInt64) -> Unit {
  mbx_cstr_free_ffi(p)
}
