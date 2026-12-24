/* Hand-written wrappers for callbacks, struct arrays and out-parameter shapes
 * that the generator (wrapper_gen.c) does not cover.
 *
 * Callback model: C shims forward to global trampoline function pointers,
 * which are capture-less MoonBit `FuncRef` values registered once from
 * `src/manual_*.mbt` the first time a callback is installed. Every callback
 * carries a `uint64_t token` (the address of the MoonBit handle box, or a
 * small counter) in its `data`/`user` slot; the MoonBit trampoline looks the
 * handler closures up in a registry and drops calls for unknown tokens.
 */
#include "bui_common.h"
#include <stdio.h>
#include <errno.h>
#include <sys/stat.h>
#ifdef _WIN32
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <direct.h>
#else
#include <time.h>
#include <sys/types.h>
#endif

/* ---- wrap raw C pointers into borrowed MoonBit handles -------------------- */

MOONBIT_FFI_EXPORT void *mbx_node_borrow_raw(uint64_t raw) {
  return mb_node_box((BKNode *)(uintptr_t)raw, 0);
}
MOONBIT_FFI_EXPORT void *mbx_context_borrow_raw(uint64_t raw) {
  return mb_context_box((BKContext *)(uintptr_t)raw, 0);
}
MOONBIT_FFI_EXPORT void *mbx_window_borrow_raw(uint64_t raw) {
  return mb_window_box((BKWindow *)(uintptr_t)raw, 0);
}
MOONBIT_FFI_EXPORT void *mbx_raster_borrow_raw(uint64_t raw) {
  return mb_raster_box((BuiRaster *)(uintptr_t)raw, 0);
}
MOONBIT_FFI_EXPORT void *mbx_video_borrow_raw(uint64_t raw) {
  return mb_video_box((BKVideo *)(uintptr_t)raw, 0);
}
MOONBIT_FFI_EXPORT void *mbx_tray_borrow_raw(uint64_t raw) {
  return mb_tray_box((BKTray *)(uintptr_t)raw, 0);
}
MOONBIT_FFI_EXPORT void *mbx_treeitem_borrow_raw(uint64_t raw) {
  return mb_treeitem_box((BKTreeItem *)(uintptr_t)raw, 0);
}
MOONBIT_FFI_EXPORT void *mbx_identity_box(uint64_t raw) {
  return (void *)(uintptr_t)raw;
}

/* Raw C pointer behind a MoonBit Node handle (identity key for registries). */
MOONBIT_FFI_EXPORT uint64_t mbx_node_ptr_addr(void *h) {
  return (uint64_t)(uintptr_t)mb_node_ptr(h);
}

/* Raw C pointer behind a MoonBit Video handle (opaque registry key). */
MOONBIT_FFI_EXPORT uint64_t mbx_video_ptr_addr(void *h) {
  return (uint64_t)(uintptr_t)mb_video_ptr(h);
}

/* Kit class-name guard for C functions that cast `n->ext` without checking `cls`. */
static int mbx_node_is_kind(BKNode *n, const char *kind) {
  if (!n) return 0;
  const char *t = BK_node_type(n);
  return t && strcmp(t, kind) == 0;
}

/* Copies a BKCustomEvent / BKRowIcon (borrowed C structs passed to callbacks)
 * into the boxed MoonBit handle the generated getters expect. */
MOONBIT_FFI_EXPORT void *mbx_custom_event_from_raw(uint64_t raw) {
  if (!raw) return NULL;
  return mb_CustomEvent_val((const BKCustomEvent *)(uintptr_t)raw);
}

MOONBIT_FFI_EXPORT moonbit_string_t mbx_custom_event_text(void *h) {
  const BKCustomEvent *e = mb_CustomEvent_ptr(h);
  return mb_cstr_to_string_nullable(e ? e->text : NULL);
}

MOONBIT_FFI_EXPORT moonbit_string_t mbx_custom_event_keysym(void *h) {
  const BKCustomEvent *e = mb_CustomEvent_ptr(h);
  return mb_cstr_to_string_nullable(e ? e->keysym : NULL);
}

MOONBIT_FFI_EXPORT void *mbx_row_icon_from_raw(uint64_t raw) {
  if (!raw) return NULL;
  return mb_RowIcon_val((const BKRowIcon *)(uintptr_t)raw);
}

/* Allocates a NUL-terminated UTF-8 copy (malloc) for host clipboard_get. */
MOONBIT_FFI_EXPORT uint64_t mbx_cstr_alloc(moonbit_string_t s) {
  return (uint64_t)(uintptr_t)mb_str_dup(s);
}

MOONBIT_FFI_EXPORT moonbit_string_t mbx_cstr_raw_to_string(uint64_t raw) {
  return mb_cstr_to_string_nullable((const char *)(uintptr_t)raw);
}

/* Copies a BKA11yRequest (the `ref` of BK_EV_A11Y_ACTION) into a boxed handle. */
MOONBIT_FFI_EXPORT void *mbx_a11y_request_copy(uint64_t raw);

static void *mbx_a11y_node_copy(const BKA11yNode *src);
MOONBIT_FFI_EXPORT void *mbx_a11y_request_copy(uint64_t raw);

/* ---- trampoline function pointers (registered from MoonBit) --------------- */

static void (*g_host_request)(uint64_t);
static void (*g_host_set_cursor)(uint64_t, int32_t);
static void (*g_host_warp)(uint64_t, int32_t, int32_t);
static uint64_t (*g_host_clipboard_get)(uint64_t);
static void (*g_host_clipboard_set)(uint64_t, uint64_t);
static void (*g_host_schedule)(uint64_t, int32_t, int32_t);
static void (*g_host_emit)(uint64_t, uint64_t, int32_t, uint64_t, double, double);

static void (*g_window_on_timer)(uint64_t, uint64_t, int32_t);
static int32_t (*g_window_on_close)(uint64_t, uint64_t);
static void (*g_window_on_frame)(uint64_t, uint64_t);
static void (*g_window_on_focus)(uint64_t, uint64_t, int32_t);
static int32_t (*g_window_hit_test)(uint64_t, uint64_t, int32_t, int32_t);
static int32_t (*g_window_stop_check)(void);
static int32_t (*g_window_wake_init)(void);

static int32_t (*g_custom_event)(uint64_t, uint64_t, uint64_t);
static void (*g_custom_frame)(uint64_t, uint64_t);
static void (*g_custom_draw)(uint64_t, uint64_t, uint64_t, int32_t, int32_t, int32_t, int32_t);
static void (*g_custom_free)(uint64_t, uint64_t);

static void (*g_shell_emit)(uint64_t, uint64_t, int32_t, uint64_t, double, double);
static void (*g_row_icon)(uint64_t, uint64_t);
static void (*g_video_listener)(uint64_t, int32_t, uint64_t);
static void (*g_image_notify)(uint64_t);

MOONBIT_FFI_EXPORT void mb_register_host_request(void (*f)(uint64_t)) { g_host_request = f; }
MOONBIT_FFI_EXPORT void mb_register_host_set_cursor(void (*f)(uint64_t, int32_t)) { g_host_set_cursor = f; }
MOONBIT_FFI_EXPORT void mb_register_host_warp(void (*f)(uint64_t, int32_t, int32_t)) { g_host_warp = f; }
MOONBIT_FFI_EXPORT void mb_register_host_clipboard_get(uint64_t (*f)(uint64_t)) { g_host_clipboard_get = f; }
MOONBIT_FFI_EXPORT void mb_register_host_clipboard_set(void (*f)(uint64_t, uint64_t)) { g_host_clipboard_set = f; }
MOONBIT_FFI_EXPORT void mb_register_host_schedule(void (*f)(uint64_t, int32_t, int32_t)) { g_host_schedule = f; }
MOONBIT_FFI_EXPORT void mb_register_host_emit(void (*f)(uint64_t, uint64_t, int32_t, uint64_t, double, double)) { g_host_emit = f; }
MOONBIT_FFI_EXPORT void mb_register_window_on_timer(void (*f)(uint64_t, uint64_t, int32_t)) { g_window_on_timer = f; }
MOONBIT_FFI_EXPORT void mb_register_window_on_close(int32_t (*f)(uint64_t, uint64_t)) { g_window_on_close = f; }
MOONBIT_FFI_EXPORT void mb_register_window_on_frame(void (*f)(uint64_t, uint64_t)) { g_window_on_frame = f; }
MOONBIT_FFI_EXPORT void mb_register_window_on_focus(void (*f)(uint64_t, uint64_t, int32_t)) { g_window_on_focus = f; }
MOONBIT_FFI_EXPORT void mb_register_window_hit_test(int32_t (*f)(uint64_t, uint64_t, int32_t, int32_t)) { g_window_hit_test = f; }
MOONBIT_FFI_EXPORT void mb_register_window_stop_check(int32_t (*f)(void)) { g_window_stop_check = f; }
MOONBIT_FFI_EXPORT void mb_register_window_wake_init(int32_t (*f)(void)) { g_window_wake_init = f; }
MOONBIT_FFI_EXPORT void mb_register_custom_event(int32_t (*f)(uint64_t, uint64_t, uint64_t)) { g_custom_event = f; }
MOONBIT_FFI_EXPORT void mb_register_custom_frame(void (*f)(uint64_t, uint64_t)) { g_custom_frame = f; }
MOONBIT_FFI_EXPORT void mb_register_custom_draw(void (*f)(uint64_t, uint64_t, uint64_t, int32_t, int32_t, int32_t, int32_t)) { g_custom_draw = f; }
MOONBIT_FFI_EXPORT void mb_register_custom_free(void (*f)(uint64_t, uint64_t)) { g_custom_free = f; }
MOONBIT_FFI_EXPORT void mb_register_shell_emit(void (*f)(uint64_t, uint64_t, int32_t, uint64_t, double, double)) { g_shell_emit = f; }
MOONBIT_FFI_EXPORT void mb_register_row_icon(void (*f)(uint64_t, uint64_t)) { g_row_icon = f; }
MOONBIT_FFI_EXPORT void mb_register_video_listener(void (*f)(uint64_t, int32_t, uint64_t)) { g_video_listener = f; }
MOONBIT_FFI_EXPORT void mb_register_image_notify(void (*f)(uint64_t)) { g_image_notify = f; }

/* ---- C shims -------------------------------------------------------------- */

static void shim_host_request(void *d) { if (g_host_request) g_host_request((uint64_t)(uintptr_t)d); }
static void shim_host_set_cursor(void *d, int cursor) { if (g_host_set_cursor) g_host_set_cursor((uint64_t)(uintptr_t)d, cursor); }
static void shim_host_warp(void *d, int x, int y) { if (g_host_warp) g_host_warp((uint64_t)(uintptr_t)d, x, y); }
static char *shim_host_clipboard_get(void *d) {
  if (!g_host_clipboard_get) return NULL;
  return (char *)(uintptr_t)g_host_clipboard_get((uint64_t)(uintptr_t)d);
}
static void shim_host_clipboard_set(void *d, const char *text) {
  if (g_host_clipboard_set) g_host_clipboard_set((uint64_t)(uintptr_t)d, (uint64_t)(uintptr_t)text);
}
static void shim_host_schedule(void *d, int ms, int timer) { if (g_host_schedule) g_host_schedule((uint64_t)(uintptr_t)d, ms, timer); }
static void shim_host_emit(void *d, BKNode *node, int kind, void *ref, double a, double b) {
  if (g_host_emit) g_host_emit((uint64_t)(uintptr_t)d, (uint64_t)(uintptr_t)node, kind, (uint64_t)(uintptr_t)ref, a, b);
}

static void shim_window_on_timer(void *d, BKWindow *w, int id) { if (g_window_on_timer) g_window_on_timer((uint64_t)(uintptr_t)d, (uint64_t)(uintptr_t)w, id); }
static int shim_window_on_close(void *d, BKWindow *w) {
  if (!g_window_on_close) return 1;
  return g_window_on_close((uint64_t)(uintptr_t)d, (uint64_t)(uintptr_t)w);
}
static void shim_window_on_frame(void *d, BKWindow *w) { if (g_window_on_frame) g_window_on_frame((uint64_t)(uintptr_t)d, (uint64_t)(uintptr_t)w); }
static void shim_window_on_focus(void *d, BKWindow *w, int active) { if (g_window_on_focus) g_window_on_focus((uint64_t)(uintptr_t)d, (uint64_t)(uintptr_t)w, active); }
static int shim_window_hit_test(void *d, BKWindow *w, int x, int y) {
  if (!g_window_hit_test) return 0;
  return g_window_hit_test((uint64_t)(uintptr_t)d, (uint64_t)(uintptr_t)w, x, y);
}
static int shim_window_stop_check(void) { return g_window_stop_check ? g_window_stop_check() : 0; }
static int shim_window_wake_init(void) { return g_window_wake_init ? g_window_wake_init() : 0; }
/* BK_window_wake_init takes a `void (*)(void)` callback; adapt the int-returning
   registered trampoline to avoid incompatible-pointer-type errors on GCC. */
static void shim_window_wake_cb(void) {
  if (g_window_wake_init) (void)g_window_wake_init();
}

static int shim_custom_event(void *d, BKNode *node, const BKCustomEvent *e) {
  if (!g_custom_event) return 0;
  void *ev = mbx_custom_event_from_raw((uint64_t)(uintptr_t)e);
  if (!ev) return 0;
  return g_custom_event((uint64_t)(uintptr_t)d, (uint64_t)(uintptr_t)node, (uint64_t)(uintptr_t)ev);
}
static void shim_custom_frame(void *d, BKNode *node) { if (g_custom_frame) g_custom_frame((uint64_t)(uintptr_t)d, (uint64_t)(uintptr_t)node); }
static void shim_custom_draw(void *d, BKNode *node, BuiRaster *r, const int *rect) {
  if (g_custom_draw) {
    g_custom_draw((uint64_t)(uintptr_t)d, (uint64_t)(uintptr_t)node, (uint64_t)(uintptr_t)r,
                  rect ? rect[0] : 0, rect ? rect[1] : 0, rect ? rect[2] : 0, rect ? rect[3] : 0);
  }
}
static void shim_custom_free(void *d, BKNode *node) { if (g_custom_free) g_custom_free((uint64_t)(uintptr_t)d, (uint64_t)(uintptr_t)node); }

static void shim_shell_emit(void *d, BKTray *tray, int kind, void *ref, double a, double b) {
  if (g_shell_emit) g_shell_emit((uint64_t)(uintptr_t)d, (uint64_t)(uintptr_t)tray, kind, (uint64_t)(uintptr_t)ref, a, b);
}
static void shim_row_icon(void *user, const BKRowIcon *mark) {
  if (!g_row_icon) return;
  void *box = mbx_row_icon_from_raw((uint64_t)(uintptr_t)mark);
  if (!box) return;
  g_row_icon((uint64_t)(uintptr_t)user, (uint64_t)(uintptr_t)box);
}
static void shim_video_listener(BKVideo *v, int state, void *data) {
  if (g_video_listener) g_video_listener((uint64_t)(uintptr_t)v, state, (uint64_t)(uintptr_t)data);
}
static void shim_image_notify(void *data) { if (g_image_notify) g_image_notify((uint64_t)(uintptr_t)data); }

/* ---- BK_context_set_host -------------------------------------------------- */

MOONBIT_FFI_EXPORT void mbx_context_set_host(void *h_ctx, uint64_t token) {
  BKContext *ctx = mb_context_ptr(h_ctx);
  if (!ctx) return;
  BKHost h;
  memset(&h, 0, sizeof(h));
  if (token != 0) {
    h.data = (void *)(uintptr_t)token;
    h.request = shim_host_request;
    h.set_cursor = shim_host_set_cursor;
    h.warp = shim_host_warp;
    h.clipboard_get = shim_host_clipboard_get;
    h.clipboard_set = shim_host_clipboard_set;
    h.schedule = shim_host_schedule;
    h.emit = shim_host_emit;
  }
  BK_context_set_host(ctx, &h);
}

/* ---- BK_window_set_callbacks ---------------------------------------------- */

MOONBIT_FFI_EXPORT void mbx_window_set_callbacks(void *h_win, uint64_t token) {
  BKWindow *win = mb_window_ptr(h_win);
  if (!win) return;
  BKWindowCallbacks cb;
  memset(&cb, 0, sizeof(cb));
  if (token != 0) {
    cb.data = (void *)(uintptr_t)token;
    cb.on_timer = shim_window_on_timer;
    cb.on_close = shim_window_on_close;
    cb.on_frame = shim_window_on_frame;
    cb.on_focus = shim_window_on_focus;
    cb.hit_test = shim_window_hit_test;
  }
  BK_window_set_callbacks(win, &cb);
}

MOONBIT_FFI_EXPORT void mbx_window_set_stop_check(uint64_t on) {
  BK_window_set_stop_check(on ? shim_window_stop_check : NULL);
}

MOONBIT_FFI_EXPORT int32_t mbx_window_wake_init(uint64_t on) {
  return (int32_t)BK_window_wake_init(on ? shim_window_wake_cb : NULL);
}

/* ---- BK_custom_set -------------------------------------------------------- */

MOONBIT_FFI_EXPORT int32_t mbx_custom_set(void *h_node, uint64_t token, int32_t natural_w, int32_t natural_h) {
  BKNode *node = mb_node_ptr(h_node);
  if (!node) return 0;
  BKCustomClass cls;
  memset(&cls, 0, sizeof(cls));
  void *data = NULL;
  if (token != 0) {
    data = (void *)(uintptr_t)token;
    cls.event = shim_custom_event;
    cls.frame = shim_custom_frame;
    cls.draw = shim_custom_draw;
    cls.free = shim_custom_free;
    cls.natural_w = natural_w;
    cls.natural_h = natural_h;
  }
  return (int32_t)BK_custom_set(node, &cls, data);
}

/* ---- BK_tree_set_row_icon ------------------------------------------------- */

MOONBIT_FFI_EXPORT void mbx_tree_set_row_icon(void *h_tree, uint64_t token) {
  BKNode *tree = mb_node_ptr(h_tree);
  if (!mbx_node_is_kind(tree, "tree")) return;
  if (token == 0) {
    BK_tree_set_row_icon(tree, NULL, NULL);
  } else {
    BK_tree_set_row_icon(tree, shim_row_icon, (void *)(uintptr_t)token);
  }
}

/* ---- BK_video_set_listener ------------------------------------------------ */

MOONBIT_FFI_EXPORT void mbx_video_set_listener(void *h_video, uint64_t token) {
  BKVideo *v = mb_video_ptr(h_video);
  if (!v) return;
  if (token == 0) {
    BK_video_set_listener(v, NULL, NULL);
  } else {
    BK_video_set_listener(v, shim_video_listener, (void *)(uintptr_t)token);
  }
}

/* ---- BK_image_set_notify -------------------------------------------------- */

MOONBIT_FFI_EXPORT void mbx_image_set_notify(uint64_t token) {
  if (token == 0) {
    BK_image_set_notify(NULL, NULL);
  } else {
    BK_image_set_notify(shim_image_notify, (void *)(uintptr_t)token);
  }
}

/* ---- BK_shell_set_callbacks ----------------------------------------------- */

MOONBIT_FFI_EXPORT void mbx_shell_set_callbacks(uint64_t token) {
  if (token == 0) {
    BK_shell_set_callbacks(NULL);
    return;
  }
  BKShellCallbacks cb;
  memset(&cb, 0, sizeof(cb));
  cb.data = (void *)(uintptr_t)token;
  cb.emit = shim_shell_emit;
  BK_shell_set_callbacks(&cb);
}

/* ---- nullable handle parameters ------------------------------------------- */

MOONBIT_FFI_EXPORT void mbx_context_set_header(void *h_ctx, uint64_t header_box) {
  BKContext *ctx = mb_context_ptr(h_ctx);
  if (!ctx) return;
  void *h_header = (void *)(uintptr_t)header_box;
  BK_context_set_header(ctx, h_header ? mb_node_ptr(h_header) : NULL);
}

MOONBIT_FFI_EXPORT void mbx_focus_node(void *h_ctx, uint64_t node_box) {
  BKContext *ctx = mb_context_ptr(h_ctx);
  if (!ctx) return;
  void *h_node = (void *)(uintptr_t)node_box;
  BK_focus_node(ctx, h_node ? mb_node_ptr(h_node) : NULL);
}

MOONBIT_FFI_EXPORT void mbx_tree_select(void *h_tree, uint64_t item_box) {
  BKNode *tree = mb_node_ptr(h_tree);
  if (!mbx_node_is_kind(tree, "tree")) return;
  void *h_item = (void *)(uintptr_t)item_box;
  BK_tree_select(tree, h_item ? (BKTreeItem *)mb_treeitem_ptr(h_item) : NULL);
}

/* ---- BK_clipboard_get (malloc'd UTF-8) ------------------------------------ */

MOONBIT_FFI_EXPORT moonbit_string_t mbx_clipboard_get(void *h_ctx, int32_t *out_ok) {
  if (out_ok) *out_ok = 0;
  BKContext *ctx = mb_context_ptr(h_ctx);
  if (!ctx) return mb_utf8_to_utf16("", 0);
  char *s = BK_clipboard_get(ctx);
  if (!s) return mb_utf8_to_utf16("", 0);
  moonbit_string_t out = mb_cstr_to_string_nullable(s);
  free(s);
  if (out_ok) *out_ok = 1;
  return out;
}

/* ---- pixels (copied into out buffers) ------------------------------------- */

MOONBIT_FFI_EXPORT int32_t mbx_raster_pixels_copy(void *h, moonbit_bytes_t out, int32_t cap) {
  BuiRaster *r = mb_raster_ptr(h);
  if (!r) return 0;
  int w = BUI_raster_width(r), hh = BUI_raster_height(r);
  if (w <= 0 || hh <= 0) return 0;
  int64_t need = (int64_t)w * (int64_t)hh * 4;
  const uint32_t *px = BUI_raster_pixels(r);
  if (!px || (int64_t)cap < need) return 0;
  memcpy(out, px, (size_t)need);
  return (int32_t)need;
}

MOONBIT_FFI_EXPORT int32_t mbx_imbuf_pixels_copy(void *h, int32_t frame, moonbit_bytes_t out, int32_t cap) {
  BKImBuf *ib = mb_imbuf_ptr(h);
  if (!ib) return 0;
  int w = 0, hh = 0;
  if (!BK_imbuf_size(ib, &w, &hh)) return 0;
  int64_t need = (int64_t)w * (int64_t)hh * 4;
  const uint32_t *px = BK_imbuf_pixels(ib, frame);
  if (!px || (int64_t)cap < need) return 0;
  memcpy(out, px, (size_t)need);
  return (int32_t)need;
}

/* BUI_raster_damage: flattened rects {x,y,w,h} into out (capacity in rects) */
MOONBIT_FFI_EXPORT int32_t mbx_raster_damage_copy(void *h, int32_t *out, int32_t cap_rects) {
  BuiRaster *r = mb_raster_ptr(h);
  if (!r) return 0;
  const int(*rects)[4] = NULL;
  int n = BUI_raster_damage(r, &rects);
  if (n <= 0 || !rects) return 0;
  if (n > cap_rects) n = cap_rects;
  for (int i = 0; i < n; i++) {
    for (int k = 0; k < 4; k++) out[i * 4 + k] = rects[i][k];
  }
  return n;
}

/* ---- text helpers --------------------------------------------------------- */

MOONBIT_FFI_EXPORT moonbit_string_t mbx_text_font_dir(int32_t i, int32_t *out_ok) {
  char buf[4096];
  buf[0] = 0;
  int n = BUI_text_font_dir(i, buf, (int)sizeof(buf));
  if (out_ok) *out_ok = n > 0 ? 1 : 0;
  return mb_cstr_to_string_nullable(n > 0 ? buf : NULL);
}

MOONBIT_FFI_EXPORT int32_t mbx_text_default_font_copy(moonbit_bytes_t out, int32_t cap) {
  int len = 0;
  const void *data = BUI_text_default_font(&len);
  if (!data || len <= 0 || len > cap) return 0;
  memcpy(out, data, (size_t)len);
  return len;
}

MOONBIT_FFI_EXPORT int32_t mbx_text_default_font_len(void) {
  int len = 0;
  (void)BUI_text_default_font(&len);
  return len;
}

MOONBIT_FFI_EXPORT int32_t mbx_text_run_mask_info(void *h_run, int32_t *dims) {
  BuiTextRun *run = (BuiTextRun *)mb_textrun_ptr(h_run);
  if (!run) return 0;
  int w = 0, hh = 0, ox = 0, ascent = 0;
  const uint8_t *m = BUI_text_run_mask(run, &w, &hh, &ox, &ascent);
  if (dims) {
    dims[0] = w;
    dims[1] = hh;
    dims[2] = ox;
    dims[3] = ascent;
  }
  return m ? 1 : 0;
}

MOONBIT_FFI_EXPORT int32_t mbx_text_run_mask_copy(void *h_run, moonbit_bytes_t out, int32_t cap) {
  BuiTextRun *run = (BuiTextRun *)mb_textrun_ptr(h_run);
  if (!run) return 0;
  int w = 0, hh = 0, ox = 0, ascent = 0;
  const uint8_t *m = BUI_text_run_mask(run, &w, &hh, &ox, &ascent);
  if (!m || w <= 0 || hh <= 0) return 0;
  int64_t need = (int64_t)w * (int64_t)hh;
  if ((int64_t)cap < need) return 0;
  memcpy(out, m, (size_t)need);
  return (int32_t)need;
}

/* ---- handle arrays -------------------------------------------------------- */

MOONBIT_FFI_EXPORT void mbx_link_fields(void **handles) {
  int32_t n = handles ? (int32_t)Moonbit_array_length(handles) : 0;
  if (n <= 0) return;
  BKNode **arr = (BKNode **)malloc(sizeof(BKNode *) * (size_t)n);
  if (!arr) return;
  for (int32_t i = 0; i < n; i++) arr[i] = mb_node_ptr(handles[i]);
  BK_link_fields((BKNode *const *)arr, (int)n);
  free(arr);
}

MOONBIT_FFI_EXPORT void mbx_tree_set_roots(void *h_tree, void **handles) {
  BKNode *tree = mb_node_ptr(h_tree);
  if (!mbx_node_is_kind(tree, "tree")) return;
  int32_t n = handles ? (int32_t)Moonbit_array_length(handles) : 0;
  BKTreeItem **arr = NULL;
  if (n > 0) {
    arr = (BKTreeItem **)malloc(sizeof(BKTreeItem *) * (size_t)n);
    if (!arr) return;
    for (int32_t i = 0; i < n; i++) arr[i] = (BKTreeItem *)mb_treeitem_ptr(handles[i]);
  }
  BK_tree_set_roots(tree, (BKTreeItem *const *)arr, (int)n);
  free(arr);
}

/* ---- BK_a11y_set_subtree / BK_a11y_tree ----------------------------------- */

MOONBIT_FFI_EXPORT int32_t mbx_a11y_set_subtree(void *h_node, void **handles) {
  BKNode *node = mb_node_ptr(h_node);
  int32_t n = handles ? (int32_t)Moonbit_array_length(handles) : 0;
  if (!node || n < 0) return 0;
  if (n > 0 && !handles) return 0;
  BKA11yNode *arr = NULL;
  if (n > 0) {
    arr = (BKA11yNode *)malloc(sizeof(BKA11yNode) * (size_t)n);
    if (!arr) return 0;
    for (int32_t i = 0; i < n; i++) {
      BKA11yNode *src = mb_A11yNode_ptr(handles[i]);
      if (src) {
        arr[i] = *src;
      } else {
        memset(&arr[i], 0, sizeof(arr[i]));
      }
    }
  }
  int r = BK_a11y_set_subtree(node, arr, (int)n);
  free(arr);
  return (int32_t)r;
}

/* Returns number of nodes; fills out_nodes (boxes) and out_focus */
MOONBIT_FFI_EXPORT int32_t mbx_a11y_tree(void *h_ctx, moonbit_string_t title, void **out_nodes,
                                         int32_t cap, uint64_t *out_focus) {
  BKContext *ctx = mb_context_ptr(h_ctx);
  if (!ctx) return -1;
  char *ctitle = mb_str_dup(title);
  const BKA11yNode *nodes = NULL;
  uint64_t focus = 0;
  int n = BK_a11y_tree(ctx, ctitle, &nodes, &focus);
  free(ctitle);
  if (n < 0) return -1;
  int32_t count = n > cap ? cap : n;
  for (int32_t i = 0; i < count; i++) {
    out_nodes[i] = mbx_a11y_node_copy(&nodes[i]);
  }
  if (out_focus) *out_focus = focus;
  return n;
}

/* ---- file dialog ---------------------------------------------------------- */

MOONBIT_FFI_EXPORT int32_t mbx_file_dialog_count(moonbit_string_t title, int32_t mode,
                                                 moonbit_string_t dir, moonbit_string_t file,
                                                 moonbit_string_t *filters, int32_t nfilters,
                                                 int32_t multiple, void **r_paths) {
  char *ctitle = mb_str_dup(title);
  char *cdir = mb_str_dup(dir);
  char *cfile = mb_str_dup(file);
  char **cfilters = mb_cstrs_dup(filters, nfilters);
  char **paths = NULL;
  int n = BK_file_dialog(ctitle, (int)mode, cdir, cfile, (const char *const *)cfilters, (int)nfilters,
                         (int)multiple, &paths);
  free(ctitle);
  free(cdir);
  free(cfile);
  mb_cstrs_free(cfilters, nfilters);
  if (n <= 0 || !paths) {
    if (paths) BK_file_dialog_free(paths);
    *r_paths = NULL;
    return 0;
  }
  *r_paths = (void *)paths;
  return n;
}

MOONBIT_FFI_EXPORT moonbit_string_t mbx_path_to_string(void **paths, int32_t i) {
  if (!paths) return mb_utf8_to_utf16("", 0);
  return mb_cstr_to_string_nullable(((char **)paths)[i]);
}

MOONBIT_FFI_EXPORT void mbx_file_dialog_free_paths(void **paths) {
  if (paths) BK_file_dialog_free((char **)paths);
}

/* ---- raster painting helpers (pixels passed as MoonBit Bytes) -------------- */

/* BUI_raster_image with the pixels in a MoonBit Bytes buffer (premultiplied
 * 0xAARRGGBB, rows top-down, stride width). use_src selects a source rect. */
/* Source byte length needed for a full `iw` x `ih` pixel buffer in `format`
 * (0 when dimensions are invalid or so large products could overflow). */
static int64_t mbx_pixmap_byte_size(int32_t iw, int32_t ih, int32_t format) {
  if (iw <= 0 || ih <= 0 || iw > 100000000 || ih > 100000000) return 0;
  int64_t area = (int64_t)iw * (int64_t)ih;
  if (format == BUI_PIXMAP_NV12_BT601 || format == BUI_PIXMAP_NV12_BT709) {
    return (area * 3 + 1) / 2;
  }
  return area * 4;
}

MOONBIT_FFI_EXPORT void mbx_raster_image_pixels(void *h, float x, float y, float w, float hh,
                                                moonbit_bytes_t px, int32_t iw, int32_t ih,
                                                int32_t format, int32_t use_src, float sx,
                                                float sy, float sw, float sh, uint64_t key,
                                                uint64_t stream, float alpha, int32_t flags) {
  BuiRaster *r = mb_raster_ptr(h);
  int64_t need_bytes = mbx_pixmap_byte_size(iw, ih, format);
  if (!r || !px || need_bytes <= 0 || (int64_t)Moonbit_array_length(px) < need_bytes) return;
  BuiPixmap img;
  memset(&img, 0, sizeof(img));
  img.px = (const uint32_t *)(const void *)px;
  img.w = iw;
  img.h = ih;
  img.key = key;
  img.format = format;
  img.stream = stream;
  float src[4] = {sx, sy, sw, sh};
  BUI_raster_image(r, x, y, w, hh, &img, use_src ? src : NULL, alpha, flags);
}

/* BUI_raster_mesh with vertices split into a float array (x, y, u, v per
 * vertex) and a colour array (0xAABBGGRR per vertex), indices as uint32. */
MOONBIT_FFI_EXPORT void mbx_raster_mesh_arrays(void *h, float *xyuv, int32_t n_vtx,
                                               int32_t *cols, uint32_t *idx, int32_t n_idx,
                                               int32_t flags, int32_t tex, int32_t use_clip,
                                               float cx0, float cy0, float cx1, float cy1,
                                               float ox, float oy) {
  BuiRaster *r = mb_raster_ptr(h);
  if (!r || !xyuv || !cols || !idx || n_vtx <= 0 || n_idx <= 0) return;
  if ((int64_t)n_vtx * 4 > (int64_t)Moonbit_array_length(xyuv) ||
      (int64_t)n_vtx > (int64_t)Moonbit_array_length(cols) ||
      (int64_t)n_idx > (int64_t)Moonbit_array_length(idx)) {
    return;
  }
  BuiMeshVertex *v = (BuiMeshVertex *)malloc(sizeof(BuiMeshVertex) * (size_t)n_vtx);
  if (!v) return;
  for (int i = 0; i < n_vtx; i++) {
    v[i].x = xyuv[i * 4 + 0];
    v[i].y = xyuv[i * 4 + 1];
    v[i].u = xyuv[i * 4 + 2];
    v[i].v = xyuv[i * 4 + 3];
    v[i].col = (uint32_t)cols[i];
  }
  float clip[4] = {cx0, cy0, cx1, cy1};
  BUI_raster_mesh(r, v, (int)n_vtx, (const void *)idx, (int)n_idx, (int)(flags | BUI_MESH_INDEX32),
                  (int)tex, use_clip ? clip : NULL, ox, oy);
  free(v);
}

/* BUI_pixmap_read over pixels given as MoonBit Bytes (rows y0 .. y0+rows-1). */
MOONBIT_FFI_EXPORT int32_t mbx_pixmap_read_rgba(moonbit_bytes_t px, int32_t iw, int32_t ih,
                                                int32_t format, int32_t y0, int32_t rows,
                                                moonbit_bytes_t out, int32_t cap) {
  int64_t need_src = mbx_pixmap_byte_size(iw, ih, format);
  if (!px || !out || need_src <= 0 || rows <= 0 || y0 < 0 || (int64_t)y0 + (int64_t)rows > ih) return 0;
  int64_t need = (int64_t)iw * (int64_t)rows * 4;
  if ((int64_t)Moonbit_array_length(px) < need_src) return 0;
  if ((int64_t)cap < need || (int64_t)Moonbit_array_length(out) < need) return 0;
  BuiPixmap img;
  memset(&img, 0, sizeof(img));
  img.px = (const uint32_t *)(const void *)px;
  img.w = iw;
  img.h = ih;
  img.format = format;
  BUI_pixmap_read(&img, (int)y0, (int)rows, (uint32_t *)(void *)out);
  return (int32_t)need;
}

/* BUI_raster_widget where `have` bits say which colour arrays are present
 * (1 inner_top, 2 inner_bottom, 4 outline, 8 emboss); absent ones are NULL. */
MOONBIT_FFI_EXPORT void mbx_raster_widget_opts(void *h, float x, float y, float w, float hh,
                                               float radius, int32_t corners, int32_t have,
                                               float *inner_top, float *inner_bottom,
                                               float *outline, float outline_width,
                                               float *emboss) {
  BuiRaster *r = mb_raster_ptr(h);
  if (!r) return;
  if ((have & 1) && (!inner_top || Moonbit_array_length(inner_top) < 4)) return;
  if ((have & 2) && (!inner_bottom || Moonbit_array_length(inner_bottom) < 4)) return;
  if ((have & 4) && (!outline || Moonbit_array_length(outline) < 4)) return;
  if ((have & 8) && (!emboss || Moonbit_array_length(emboss) < 4)) return;
  BUI_raster_widget(r, x, y, w, hh, radius, (int)corners, (have & 1) ? inner_top : NULL,
                    (have & 2) ? inner_bottom : NULL, (have & 4) ? outline : NULL, outline_width,
                    (have & 8) ? emboss : NULL);
}

/* ---- canvas items (pointer fields filled from MoonBit values) -------------- */

/* Canvas item `family` strings are borrowed by the kit for as long as the item
 * lives, so they are interned here (font family names are few and short). */
static char **g_interned = NULL;
static int g_ninterned = 0, g_capinterned = 0;
static const char *intern_cstr(const char *s) {
  if (!s || !*s) return NULL;
  for (int i = 0; i < g_ninterned; i++) {
    if (strcmp(g_interned[i], s) == 0) return g_interned[i];
  }
  if (g_ninterned == g_capinterned) {
    int cap = g_capinterned ? g_capinterned * 2 : 16;
    char **grown = (char **)realloc(g_interned, sizeof(char *) * (size_t)cap);
    if (!grown) return NULL;
    g_interned = grown;
    g_capinterned = cap;
  }
  char *copy = strdup(s);
  if (!copy) return NULL;
  g_interned[g_ninterned++] = copy;
  return copy;
}

MOONBIT_FFI_EXPORT void mbx_canvas_apply(void *h_canvas, int32_t mode, int32_t index,
                                         void *h_item, float *coords, int32_t ncoords,
                                         int32_t has_text, moonbit_string_t text,
                                         int32_t has_rgba, moonbit_bytes_t rgba, int32_t iw,
                                         int32_t ih, int32_t has_family,
                                         moonbit_string_t family, int32_t use_imbuf,
                                         uint64_t raw_imbuf, int32_t use_src, moonbit_string_t src,
                                         int32_t use_video, uint64_t raw_video, int32_t *eff_in,
                                         int32_t n_eff_in, float *eff_floats,
                                         int32_t n_eff_floats) {
  BKNode *canvas = mb_node_ptr(h_canvas);
  BKCanvasItem *tmpl = mb_CanvasItem_ptr(h_item);
  if (!canvas || !tmpl || !mbx_node_is_kind(canvas, "canvas")) return;
  if (ncoords < 0 || (coords && ncoords > Moonbit_array_length(coords))) return;
  if (n_eff_in < 0 || (eff_in && n_eff_in > Moonbit_array_length(eff_in))) return;
  if (n_eff_floats < 0 || (eff_floats && n_eff_floats > Moonbit_array_length(eff_floats))) return;
  if (has_rgba) {
    int64_t px_need = (iw > 0 && ih > 0 && iw <= 100000000 && ih <= 100000000)
                        ? (int64_t)iw * (int64_t)ih * 4 : 0;
    if (!rgba || px_need <= 0 || (int64_t)Moonbit_array_length(rgba) < px_need) return;
  }
  BKCanvasItem it = *tmpl;
  it.coords = (const float *)coords;
  it.ncoords = (int)ncoords;
  char *ctext = has_text ? mb_str_dup(text) : NULL;
  it.text = has_text ? ctext : NULL;
  it.rgba = has_rgba ? (const unsigned char *)(const void *)rgba : NULL;
  it.iw = has_rgba ? (int)iw : 0;
  it.ih = has_rgba ? (int)ih : 0;
  char *cfamily = has_family ? mb_str_dup(family) : NULL;
  it.family = has_family ? intern_cstr(cfamily) : NULL;
  it.imbuf = (use_imbuf && raw_imbuf) ? mb_imbuf_ptr((void *)(uintptr_t)raw_imbuf) : NULL;
  char *csrc = use_src ? mb_str_dup(src) : NULL;
  it.src = use_src ? csrc : NULL;
  it.video = (use_video && raw_video) ? mb_video_ptr((void *)(uintptr_t)raw_video) : NULL;
  memset(it.effect_inputs, 0, sizeof(it.effect_inputs));
  if (n_eff_in > 0 && eff_in) {
    int n = n_eff_in > BUI_EFFECT_MAX_INPUTS ? BUI_EFFECT_MAX_INPUTS : (int)n_eff_in;
    for (int i = 0; i < n; i++) it.effect_inputs[i] = eff_in[i];
  }
  int n_fl = n_eff_floats > BUI_EFFECT_MAX_FLOATS ? BUI_EFFECT_MAX_FLOATS : (int)n_eff_floats;
  it.effect_floats = (n_fl > 0) ? (const float *)eff_floats : NULL;
  it.n_effect_floats = n_fl > 0 ? n_fl : 0;
  if (mode == 0) {
    BK_canvas_set_item(canvas, &it);
  } else if (mode == 1) {
    BK_canvas_add_item(canvas, &it);
  } else {
    BK_canvas_put_item(canvas, (int)index, &it);
  }
  free(ctext);
  free(cfamily);
  free(csrc);
}

/* ---- menu specs (flat arrays: text/icon/shortcut/checked/enabled/ref, with
 * submenu slices given by sub/nsub indices into the same arrays) ------------ */

static BKMenuSpec *build_menu_specs(moonbit_string_t *texts, int32_t *icons,
                                    moonbit_string_t *shortcuts, int32_t *checked,
                                    int32_t *enabled, uint64_t *refs, int32_t *sub,
                                    int32_t *nsub, int32_t n, int32_t *r_n, char ***r_texts,
                                    char ***r_short) {
  *r_n = 0;
  *r_texts = NULL;
  *r_short = NULL;
  if (n <= 0) return NULL;
  BKMenuSpec *specs = (BKMenuSpec *)calloc((size_t)n, sizeof(BKMenuSpec));
  char **ctexts = mb_cstrs_dup(texts, n);
  char **cshort = shortcuts ? mb_cstrs_dup(shortcuts, n) : NULL;
  if (!specs || !ctexts) {
    free(specs);
    mb_cstrs_free(ctexts, n);
    mb_cstrs_free(cshort, n);
    return NULL;
  }
  for (int i = 0; i < n; i++) {
    BKMenuSpec *s = &specs[i];
    s->text = (ctexts[i] && ctexts[i][0]) ? ctexts[i] : NULL;
    s->icon = icons ? (int)icons[i] : 0;
    s->shortcut = (cshort && cshort[i] && cshort[i][0]) ? cshort[i] : NULL;
    s->checked = checked ? (int)checked[i] : -1;
    s->enabled = enabled ? (int)enabled[i] : 1;
    s->ref = refs ? (void *)(uintptr_t)refs[i] : NULL;
  }
  for (int i = 0; i < n; i++) {
    int start = sub ? (int)sub[i] : 0;
    int cnt = nsub ? (int)nsub[i] : 0;
    if (cnt > 0 && start >= 0 && start + cnt <= n) {
      specs[i].sub = &specs[start];
      specs[i].nsub = cnt;
    }
  }
  *r_n = n;
  *r_texts = ctexts;
  *r_short = cshort;
  return specs;
}

static void free_menu_specs(BKMenuSpec *specs, char **texts, char **shortcuts, int32_t n) {
  free(specs);
  mb_cstrs_free(texts, n);
  mb_cstrs_free(shortcuts, n);
}

MOONBIT_FFI_EXPORT void mbx_open_menu(void *h_ctx, void *h_owner, moonbit_string_t *texts,
                                      int32_t *icons, moonbit_string_t *shortcuts, int32_t *checked,
                                      int32_t *enabled, uint64_t *refs, int32_t *sub,
                                      int32_t *nsub, int32_t n, int32_t n_top,
                                      moonbit_string_t title, int32_t at_x, int32_t at_y) {
  BKContext *ctx = mb_context_ptr(h_ctx);
  BKNode *owner = h_owner ? mb_node_ptr(h_owner) : NULL;
  if (!ctx) return;
  int32_t nn = 0;
  char **ctexts = NULL, **cshort = NULL;
  BKMenuSpec *specs = build_menu_specs(texts, icons, shortcuts, checked, enabled, refs, sub, nsub,
                                       n, &nn, &ctexts, &cshort);
  char *ctitle = title ? mb_str_dup(title) : NULL;
  BK_open_menu(ctx, owner, specs, (int)(n_top > 0 && n_top <= nn ? n_top : nn),
               ctitle && ctitle[0] ? ctitle : NULL, (int)at_x, (int)at_y);
  free(ctitle);
  free_menu_specs(specs, ctexts, cshort, nn);
}

MOONBIT_FFI_EXPORT void mbx_open_pie(void *h_ctx, moonbit_string_t *texts, int32_t *icons,
                                     moonbit_string_t *shortcuts, int32_t *checked,
                                     int32_t *enabled, uint64_t *refs, int32_t *sub,
                                     int32_t *nsub, int32_t n, int32_t n_top,
                                     moonbit_string_t title, int32_t at_x, int32_t at_y) {
  BKContext *ctx = mb_context_ptr(h_ctx);
  if (!ctx) return;
  int32_t nn = 0;
  char **ctexts = NULL, **cshort = NULL;
  BKMenuSpec *specs = build_menu_specs(texts, icons, shortcuts, checked, enabled, refs, sub, nsub,
                                       n, &nn, &ctexts, &cshort);
  char *ctitle = title ? mb_str_dup(title) : NULL;
  BK_open_pie(ctx, specs, (int)(n_top > 0 && n_top <= nn ? n_top : nn),
              ctitle && ctitle[0] ? ctitle : NULL, (int)at_x, (int)at_y);
  free(ctitle);
  free_menu_specs(specs, ctexts, cshort, nn);
}

MOONBIT_FFI_EXPORT void mbx_menubutton_set_items(void *h_button, moonbit_string_t *texts,
                                                 int32_t *icons, moonbit_string_t *shortcuts,
                                                 int32_t *checked, int32_t *enabled,
                                                 uint64_t *refs, int32_t *sub, int32_t *nsub,
                                                 int32_t n, int32_t n_top) {
  BKNode *button = mb_node_ptr(h_button);
  if (!button) return;
  int32_t nn = 0;
  char **ctexts = NULL, **cshort = NULL;
  BKMenuSpec *specs = build_menu_specs(texts, icons, shortcuts, checked, enabled, refs, sub, nsub,
                                       n, &nn, &ctexts, &cshort);
  BK_menubutton_set_items(button, specs, (int)(n_top > 0 && n_top <= nn ? n_top : nn));
  free_menu_specs(specs, ctexts, cshort, nn);
}

MOONBIT_FFI_EXPORT int32_t mbx_tray_set_menu(void *h_tray, moonbit_string_t *texts, int32_t *icons,
                                             moonbit_string_t *shortcuts, int32_t *checked,
                                             int32_t *enabled, uint64_t *refs, int32_t *sub,
                                             int32_t *nsub, int32_t n, int32_t n_top) {
  BKTray *tray = mb_tray_ptr(h_tray);
  if (!tray) return 0;
  int32_t nn = 0;
  char **ctexts = NULL, **cshort = NULL;
  BKMenuSpec *specs = build_menu_specs(texts, icons, shortcuts, checked, enabled, refs, sub, nsub,
                                       n, &nn, &ctexts, &cshort);
  int r = BK_tray_set_menu(tray, specs, (int)(n_top > 0 && n_top <= nn ? n_top : nn));
  free_menu_specs(specs, ctexts, cshort, nn);
  return (int32_t)r;
}


/* ---- host reference records -------------------------------------------------
 * Every owned BKNode is boxed through mbx_node_box_owned and gets a control
 * record as its borrowed ref (`bref`). `BK_node_free` releases that ref for
 * the node and for every descendant it frees, so the record hook can clear the
 * MoonBit boxes of all freed nodes: freeing an ancestor then never leaves an
 * owned child box behind whose finalizer would free the same pointer again.
 *
 * Every owned BKTreeItem gets a control record as its `ref`. Tree items use
 * `ref` for host reference counting (parents, roots and the selected item
 * retain/release it), so the record also owns the C item: the item is freed
 * when its last hold (the box, a parent, a tree) is released. */

typedef struct MbRefRec {
  struct MbRefRec *next;
  void *ptr;    /* kind 1: the MbBox; kind 2: the BKTreeItem */
  int32_t kind; /* 1 = node box, 2 = tree item */
  int32_t count;
} MbRefRec;

#define MB_REF_BUCKETS 1024
static MbRefRec *g_ref_buckets[MB_REF_BUCKETS];
static int g_ref_hooks = 0;

static void mbx_ref_retain(void *ref) {
  if (!ref) return;
  size_t h = ((uintptr_t)ref >> 4) % MB_REF_BUCKETS;
  for (MbRefRec *r = g_ref_buckets[h]; r; r = r->next) {
    if ((void *)r == ref) {
      r->count++;
      return;
    }
  }
}

static void mbx_ref_release(void *ref) {
  if (!ref) return;
  size_t h = ((uintptr_t)ref >> 4) % MB_REF_BUCKETS;
  MbRefRec **pp = &g_ref_buckets[h];
  MbRefRec *r = *pp;
  while (r && (void *)r != ref) {
    pp = &r->next;
    r = r->next;
  }
  if (!r) return; /* not ours: a raw token or a foreign host pointer */
  r->count--;
  if (r->count > 0) return;
  *pp = r->next;
  int32_t kind = r->kind;
  void *ptr = r->ptr;
  free(r);
  if (kind == 1) {
    MbBox *b = (MbBox *)ptr;
    if (b) {
      b->ptr = NULL;
      b->owned = 0;
    }
  } else {
    BKTreeItem *it = (BKTreeItem *)ptr;
    if (it) {
      if (BK_tree_item_ref(it) == (void *)ref) BK_tree_item_set_ref(it, NULL);
      BK_tree_item_free(it);
    }
  }
}

static void mbx_ref_ensure(void) {
  if (!g_ref_hooks) {
    g_ref_hooks = 1;
    BK_set_ref_hooks(mbx_ref_retain, mbx_ref_release);
  }
}

static MbRefRec *mbx_ref_insert(void *ptr, int32_t kind, int32_t count) {
  MbRefRec *r = (MbRefRec *)calloc(1, sizeof(MbRefRec));
  if (!r) return NULL;
  r->ptr = ptr;
  r->kind = kind;
  r->count = count;
  size_t h = ((uintptr_t)r >> 4) % MB_REF_BUCKETS;
  r->next = g_ref_buckets[h];
  g_ref_buckets[h] = r;
  return r;
}

static void *mbx_node_box_owned(BKNode *p) {
  if (!p) return NULL;
  mbx_ref_ensure();
  void *box = mb_node_box(p, 1);
  if (!box) return NULL;
  /* starts at zero: BK_node_set_borrowed_ref retains it to one */
  MbRefRec *r = mbx_ref_insert(box, 1, 0);
  if (r) BK_node_set_borrowed_ref(p, r);
  return box;
}

static void *mbx_treeitem_box_owned(BKTreeItem *p) {
  if (!p) return NULL;
  mbx_ref_ensure();
  void *box = mb_treeitem_box(p, 1);
  if (!box) return NULL;
  /* one hold for the box itself; parents and trees add and drop their own */
  MbRefRec *r = mbx_ref_insert(p, 2, 1);
  if (r) BK_tree_item_set_ref(p, r);
  return box;
}

static void mbx_treeitem_drop_box(BKTreeItem *p) {
  if (!p) return;
  void *ref = BK_tree_item_ref(p);
  if (ref) {
    size_t h = ((uintptr_t)ref >> 4) % MB_REF_BUCKETS;
    for (MbRefRec *r = g_ref_buckets[h]; r; r = r->next) {
      if ((void *)r == ref) {
        mbx_ref_release(ref);
        return;
      }
    }
  }
  BK_tree_item_free(p);
}


/* ---- struct fields without generated accessors -----------------------------
 * `RowIcon.color`, `A11yNode.name/description/value/widget`, `A11yRequest.text`
 * and `WidgetDraw.text/text2` are string/pointer fields; the generated struct
 * boxes only cover the numeric fields. The helpers below fill the gap. */

MOONBIT_FFI_EXPORT void mbx_row_icon_color(void *h, float *out) {
  BKRowIcon *p = mb_RowIcon_ptr(h);
  if (!p || !out) return;
  for (int i = 0; i < 4; i++) out[i] = (float)p->color[i] / 255.0f;
}

MOONBIT_FFI_EXPORT void *mbx_row_icon_item(void *h) {
  BKRowIcon *p = mb_RowIcon_ptr(h);
  if (!p || !p->item) return NULL;
  return mb_treeitem_box((BKTreeItem *)p->item, 0);
}

/* Text spans: a contiguous BKTextSpan array built from parallel arrays. */
MOONBIT_FFI_EXPORT void mbx_textarea_set_spans(void *h_node, int32_t *starts, int32_t *ends,
                                               float *fg, float *bg, int32_t *has_fg,
                                               int32_t *has_bg, int32_t n) {
  BKNode *node = mb_node_ptr(h_node);
  if (!node || n <= 0) return;
  BKTextSpan *spans = (BKTextSpan *)calloc((size_t)n, sizeof(BKTextSpan));
  if (!spans) return;
  for (int32_t i = 0; i < n; i++) {
    spans[i].start = (int)starts[i];
    spans[i].end = (int)ends[i];
    spans[i].has_fg = has_fg ? (int)has_fg[i] : 0;
    spans[i].has_bg = has_bg ? (int)has_bg[i] : 0;
    for (int k = 0; k < 4; k++) {
      spans[i].fg[k] = fg ? fg[i * 4 + k] : 0.0f;
      spans[i].bg[k] = bg ? bg[i * 4 + k] : 0.0f;
    }
  }
  BK_textarea_set_spans(node, spans, (int)n);
  free(spans);
}

/* Copies a UTF-8 C string (NULL stays NULL). */
static char *mbx_cstr_copy(const char *s) {
  if (!s) return NULL;
  size_t n = strlen(s) + 1;
  char *d = (char *)malloc(n);
  if (d) memcpy(d, s, n);
  return d;
}

/* An A11yNode box whose strings are owned: freed when the box is collected. */
static void mbx_a11y_node_owned_finalize(void *self) {
  MbA11yNode *b = (MbA11yNode *)self;
  if (!b) return;
  free((void *)b->v.name);
  free((void *)b->v.description);
  free((void *)b->v.value);
  b->v.name = NULL;
  b->v.description = NULL;
  b->v.value = NULL;
}

static void *mbx_a11y_node_copy(const BKA11yNode *src) {
  MbA11yNode *b =
      (MbA11yNode *)moonbit_make_external_object(mbx_a11y_node_owned_finalize, sizeof(MbA11yNode));
  b->magic = MB_MAGIC_A11yNode;
  b->v = *src;
  b->v.name = mbx_cstr_copy(src->name);
  b->v.description = mbx_cstr_copy(src->description);
  b->v.value = mbx_cstr_copy(src->value);
  return b;
}

/* A11yRequest boxes from events may point into C memory that goes away: copy. */
static void mbx_a11y_request_owned_finalize(void *self) {
  MbA11yRequest *b = (MbA11yRequest *)self;
  if (!b) return;
  free((void *)b->v.text);
  b->v.text = NULL;
}

MOONBIT_FFI_EXPORT void *mbx_a11y_request_copy(uint64_t raw) {
  if (!raw) return NULL;
  const BKA11yRequest *src = (const BKA11yRequest *)(uintptr_t)raw;
  MbA11yRequest *b = (MbA11yRequest *)moonbit_make_external_object(mbx_a11y_request_owned_finalize,
                                                                   sizeof(MbA11yRequest));
  b->magic = MB_MAGIC_A11yRequest;
  b->v = *src;
  b->v.text = mbx_cstr_copy(src->text);
  return b;
}

/* For A11yNode/A11yRequest boxes whose slots are always NULL or owned copies
 * (`mbx_a11y_*_owned_*` boxes), where replacing frees our own prior copy. */
static void mbx_set_cstr_field(const char **slot, moonbit_string_t s) {
  char *d = mb_str_dup(s);
  free((void *)*slot);
  *slot = d;
}

/* For shallow struct boxes (`mb_<S>_val`) that may hold borrowed C pointers or
 * string literals in `slot`: never free the prior pointer. */
static void mbx_set_cstr_field_keep_old(const char **slot, moonbit_string_t s) {
  if (!slot) return;
  *slot = mb_str_dup(s);
}

static moonbit_string_t mbx_get_cstr_field(const char *s) {
  if (!s) return mb_utf8_to_utf16("", 0);
  return mb_utf8_to_utf16(s, (int32_t)strlen(s));
}

MOONBIT_FFI_EXPORT void mbx_a11y_node_set_name(void *h, moonbit_string_t s) {
  BKA11yNode *p = mb_A11yNode_ptr(h);
  if (p) mbx_set_cstr_field(&p->name, s);
}
MOONBIT_FFI_EXPORT moonbit_string_t mbx_a11y_node_get_name(void *h) {
  BKA11yNode *p = mb_A11yNode_ptr(h);
  return mbx_get_cstr_field(p ? p->name : NULL);
}
MOONBIT_FFI_EXPORT void mbx_a11y_node_set_description(void *h, moonbit_string_t s) {
  BKA11yNode *p = mb_A11yNode_ptr(h);
  if (p) mbx_set_cstr_field(&p->description, s);
}
MOONBIT_FFI_EXPORT moonbit_string_t mbx_a11y_node_get_description(void *h) {
  BKA11yNode *p = mb_A11yNode_ptr(h);
  return mbx_get_cstr_field(p ? p->description : NULL);
}
MOONBIT_FFI_EXPORT void mbx_a11y_node_set_value(void *h, moonbit_string_t s) {
  BKA11yNode *p = mb_A11yNode_ptr(h);
  if (p) mbx_set_cstr_field(&p->value, s);
}
MOONBIT_FFI_EXPORT moonbit_string_t mbx_a11y_node_get_value(void *h) {
  BKA11yNode *p = mb_A11yNode_ptr(h);
  return mbx_get_cstr_field(p ? p->value : NULL);
}
MOONBIT_FFI_EXPORT void mbx_a11y_node_set_widget(void *h, void *h_node) {
  BKA11yNode *p = mb_A11yNode_ptr(h);
  if (p) p->widget = mb_node_ptr(h_node);
}
MOONBIT_FFI_EXPORT void *mbx_a11y_node_get_widget(void *h) {
  BKA11yNode *p = mb_A11yNode_ptr(h);
  if (!p || !p->widget) return NULL;
  return mb_node_box(p->widget, 0);
}

MOONBIT_FFI_EXPORT void *mbx_a11y_node_owned_new(void) {
  MbA11yNode *b = (MbA11yNode *)moonbit_make_external_object(mbx_a11y_node_owned_finalize, sizeof(MbA11yNode));
  if (!b) return NULL;
  b->magic = MB_MAGIC_A11yNode;
  memset(&b->v, 0, sizeof(b->v));
  return b;
}

MOONBIT_FFI_EXPORT void *mbx_a11y_request_owned_new(void) {
  MbA11yRequest *b = (MbA11yRequest *)moonbit_make_external_object(mbx_a11y_request_owned_finalize, sizeof(MbA11yRequest));
  if (!b) return NULL;
  b->magic = MB_MAGIC_A11yRequest;
  memset(&b->v, 0, sizeof(b->v));
  return b;
}

MOONBIT_FFI_EXPORT void mbx_a11y_request_set_text(void *h, moonbit_string_t s) {
  BKA11yRequest *p = mb_A11yRequest_ptr(h);
  if (p) mbx_set_cstr_field(&p->text, s);
}
MOONBIT_FFI_EXPORT moonbit_string_t mbx_a11y_request_get_text(void *h) {
  BKA11yRequest *p = mb_A11yRequest_ptr(h);
  return mbx_get_cstr_field(p ? p->text : NULL);
}

MOONBIT_FFI_EXPORT void mbx_widget_draw_set_text(void *h, moonbit_string_t s) {
  BKWidgetDraw *p = mb_WidgetDraw_ptr(h);
  if (p) mbx_set_cstr_field_keep_old(&p->text, s);
}
MOONBIT_FFI_EXPORT moonbit_string_t mbx_widget_draw_get_text(void *h) {
  BKWidgetDraw *p = mb_WidgetDraw_ptr(h);
  return mbx_get_cstr_field(p ? p->text : NULL);
}
MOONBIT_FFI_EXPORT void mbx_widget_draw_set_text2(void *h, moonbit_string_t s) {
  BKWidgetDraw *p = mb_WidgetDraw_ptr(h);
  if (p) mbx_set_cstr_field_keep_old(&p->text2, s);
}
MOONBIT_FFI_EXPORT moonbit_string_t mbx_widget_draw_get_text2(void *h) {
  BKWidgetDraw *p = mb_WidgetDraw_ptr(h);
  return mbx_get_cstr_field(p ? p->text2 : NULL);
}

/* Stack copy with caller-provided UTF-8 strings, freed deterministically on return. */
MOONBIT_FFI_EXPORT void mbx_draw_widget_strings(void *h_raster, void *h_wd,
                                                moonbit_string_t text, moonbit_string_t text2) {
  BuiRaster *r = mb_raster_ptr(h_raster);
  BKWidgetDraw *p = mb_WidgetDraw_ptr(h_wd);
  if (!r || !p) return;
  BKWidgetDraw tmp = *p;
  char *t1 = mb_str_dup(text);
  char *t2 = mb_str_dup(text2);
  tmp.text = t1;
  tmp.text2 = t2;
  BK_draw_widget(r, &tmp);
  free(t1);
  free(t2);
}

/* ---- ImeEvent string fields ------------------------------------------------ */

MOONBIT_FFI_EXPORT void mbx_ime_event_set_result(void *h, moonbit_string_t s) {
  BKImeEvent *p = mb_ImeEvent_ptr(h);
  if (p) mbx_set_cstr_field_keep_old(&p->result, s);
}
MOONBIT_FFI_EXPORT moonbit_string_t mbx_ime_event_get_result(void *h) {
  BKImeEvent *p = mb_ImeEvent_ptr(h);
  return mbx_get_cstr_field(p ? p->result : NULL);
}
MOONBIT_FFI_EXPORT void mbx_ime_event_set_composite(void *h, moonbit_string_t s) {
  BKImeEvent *p = mb_ImeEvent_ptr(h);
  if (p) mbx_set_cstr_field_keep_old(&p->composite, s);
}

MOONBIT_FFI_EXPORT int32_t mbx_ime_event_strings(void *h_ctx, int32_t type_, void *h_ev,
                                                 moonbit_string_t result, moonbit_string_t composite) {
  BKContext *ctx = mb_context_ptr(h_ctx);
  BKImeEvent *p = mb_ImeEvent_ptr(h_ev);
  if (!ctx || !p) return 0;
  BKImeEvent tmp = *p;
  char *res = mb_str_dup(result);
  char *comp = mb_str_dup(composite);
  tmp.result = res;
  tmp.composite = comp;
  int rc = BK_ime_event(ctx, (int)type_, &tmp);
  free(res);
  free(comp);
  return (int32_t)rc;
}
MOONBIT_FFI_EXPORT moonbit_string_t mbx_ime_event_get_composite(void *h) {
  BKImeEvent *p = mb_ImeEvent_ptr(h);
  return mbx_get_cstr_field(p ? p->composite : NULL);
}

/* BUI_texture_create with a nullable RGBA pointer (NULL = transparent). */
MOONBIT_FFI_EXPORT int32_t mbx_texture_create(int32_t w, int32_t h, moonbit_bytes_t rgba,
                                              int32_t has_rgba, int32_t pitch) {
  if (w <= 0 || h <= 0 || w > 100000000 || h > 100000000) return 0;
  if (has_rgba && rgba) {
    int64_t p = pitch > 0 ? (int64_t)pitch : (int64_t)w * 4;
    if (p < (int64_t)w * 4 || p > 0x7fffffffLL) return 0;
    int64_t need = (int64_t)(h - 1) * p + (int64_t)w * 4;
    if ((int64_t)Moonbit_array_length(rgba) < need) return 0;
  }
  return (int32_t)BUI_texture_create((int)w, (int)h,
                                     (has_rgba && rgba) ? (const void *)rgba : NULL, (int)pitch);
}

/* Non-owning raster view: BUI_raster_view into malloc'd view storage wrapped in a
 * box whose finalizer frees ONLY that storage (never the shared source pixels). */
static void mbx_raster_view_finalize(void *self) {
  MbBox *b = (MbBox *)self;
  if (b && b->ptr) {
    free(b->ptr);
    b->ptr = NULL;
  }
  if (b) b->owned = 0;
}

MOONBIT_FFI_EXPORT void *mbx_raster_view_create(void *h_src, int32_t x0, int32_t y0,
                                               int32_t x1, int32_t y1) {
  BuiRaster *src = mb_raster_ptr(h_src);
  if (!src) return NULL;
  BuiRaster *mem = (BuiRaster *)calloc(1, BUI_raster_view_size());
  if (!mem) return NULL;
  BUI_raster_view(src, mem, (int)x0, (int)y0, (int)x1, (int)y1);
  MbBox *b = (MbBox *)moonbit_make_external_object(mbx_raster_view_finalize, sizeof(MbBox));
  if (!b) {
    free(mem);
    return NULL;
  }
  b->magic = MB_MAGIC_Raster;
  b->ptr = mem;
  b->owned = 0;
  return b;
}

MOONBIT_FFI_EXPORT void mbx_cstr_free(uint64_t p) {
  if (p) free((void *)(uintptr_t)p);
}

/* ---- animation callbacks (BK_anim_set_clock / set_wake, BKMotionFn) -------- */

static void (*g_motion_on)(uint64_t, uint64_t, int32_t);
static void (*g_motion_free)(uint64_t);
static double (*g_anim_clock)(void);
static void (*g_anim_wake)(void);

MOONBIT_FFI_EXPORT void mb_register_motion_on(void (*f)(uint64_t, uint64_t, int32_t)) { g_motion_on = f; }
MOONBIT_FFI_EXPORT void mb_register_motion_free(void (*f)(uint64_t)) { g_motion_free = f; }
MOONBIT_FFI_EXPORT void mb_register_anim_clock(double (*f)(void)) { g_anim_clock = f; }
MOONBIT_FFI_EXPORT void mb_register_anim_wake(void (*f)(void)) { g_anim_wake = f; }

static void shim_motion_on(BKMotion *m, int event, void *data) {
  if (!g_motion_on || !m) return;
  /* Pass the raw BKMotion*; the MoonBit trampoline boxes it once via
     mbx_motion_borrow_raw. Passing a pre-boxed MbBox* double-boxed it and made
     callback Motion handles wrap an MbBox* as a BKMotion*. */
  g_motion_on((uint64_t)(uintptr_t)data, (uint64_t)(uintptr_t)m, event);
}

/* Retains one extra C reference and returns a SEPARATE owned Motion box holding
 * that reference, so releasing either box never disturbs the other. */
MOONBIT_FFI_EXPORT void *mbx_motion_retain_new_box(void *h_motion) {
  BKMotion *m = mb_motion_ptr(h_motion);
  if (!m) return NULL;
  BK_motion_retain(m);
  return mb_motion_box(m, 1);
}
static void shim_motion_free(void *data) {
  if (g_motion_free) g_motion_free((uint64_t)(uintptr_t)data);
}
static double shim_anim_clock(void) { return g_anim_clock ? g_anim_clock() : 0.0; }
static void shim_anim_wake(void *data) { (void)data; if (g_anim_wake) g_anim_wake(); }

MOONBIT_FFI_EXPORT void *mbx_motion_borrow_raw(uint64_t raw) {
  return mb_motion_box((BKMotion *)(uintptr_t)raw, 0);
}

MOONBIT_FFI_EXPORT void mbx_anim_set_clock(uint64_t token) {
  BK_anim_set_clock(token ? shim_anim_clock : NULL);
}
MOONBIT_FFI_EXPORT void mbx_anim_set_wake(uint64_t token) {
  BK_anim_set_wake(token ? shim_anim_wake : NULL, NULL);
}

/* BKMotion * BK_tween(const BKAnimClass *cls, void *obj, const BKTrack *tracks, int ntracks,
 *                     const BKMotionVars *vars) for a kit node, with the track data passed as
 * flat arrays (values, times; optional segment eases and per-key current/rel flags). */
/* Per-track presence bits in `track_flags` (when non-NULL): bit 1 eases, bit 2 current,
 * bit 4 rel. Tracks without the bit keep `t->eases`/`current`/`rel` NULL so BK_tween
 * applies its exact defaults, and flat cursors advance only for present tracks. */
MOONBIT_FFI_EXPORT void *mbx_tween_node_ex(void *h_node, void **track_handles, float *values,
                                           float *times, void **ease_handles, int32_t *current,
                                           int32_t *rel, int32_t has_eases, int32_t has_current,
                                           int32_t has_rel, void *h_vars, uint64_t token,
                                           int32_t *track_flags) {
  int32_t n_track_flags = track_flags ? (int32_t)Moonbit_array_length(track_flags) : 0;
  BKNode *node = mb_node_ptr(h_node);
  BKMotionVars *vars = mb_MotionVars_ptr(h_vars);
  if (!node || !vars || !track_handles) {
    if (token) shim_motion_free((void *)(uintptr_t)token);
    return NULL;
  }
  int32_t n_tracks = (int32_t)Moonbit_array_length(track_handles);
  int32_t n_values = values ? (int32_t)Moonbit_array_length(values) : 0;
  int32_t n_times = times ? (int32_t)Moonbit_array_length(times) : 0;
  int32_t n_eases = ease_handles ? (int32_t)Moonbit_array_length(ease_handles) : 0;
  int32_t n_current = current ? (int32_t)Moonbit_array_length(current) : 0;
  int32_t n_rel = rel ? (int32_t)Moonbit_array_length(rel) : 0;
  if (n_tracks <= 0 || n_tracks > 256 || n_values <= 0 || n_times <= 0) {
    if (token) shim_motion_free((void *)(uintptr_t)token);
    return NULL;
  }
  if (track_flags && (n_track_flags < n_tracks)) {
    if (token) shim_motion_free((void *)(uintptr_t)token);
    return NULL;
  }
  BKTrack *tracks = (BKTrack *)calloc((size_t)n_tracks, sizeof(BKTrack));
  BKEase *ease_buf = n_eases > 0 ? (BKEase *)calloc((size_t)n_eases, sizeof(BKEase)) : NULL;
  uint8_t *cur_buf = (has_current && n_current > 0) ? (uint8_t *)calloc((size_t)n_current, 1) : NULL;
  int8_t *rel_buf = (has_rel && n_rel > 0) ? (int8_t *)calloc((size_t)n_rel, 1) : NULL;
  if (!tracks || (n_eases > 0 && !ease_buf) || (has_current && n_current > 0 && !cur_buf) ||
      (has_rel && n_rel > 0 && !rel_buf)) {
    free(tracks);
    free(ease_buf);
    free(cur_buf);
    free(rel_buf);
    if (token) shim_motion_free((void *)(uintptr_t)token);
    return NULL;
  }
  int32_t vpos = 0, tpos = 0, epos = 0, cpos = 0, rpos = 0;
  int ok = 1;
  for (int32_t i = 0; i < n_tracks && ok; i++) {
    BKTrack *src = mb_Track_ptr(track_handles[i]);
    if (!src || src->n < 1 || src->n > 4 || src->nkeys < 1) {
      ok = 0;
      break;
    }
    BKTrack *t = &tracks[i];
    *t = *src;
    int32_t nv = src->nkeys * src->n;
    if (vpos + nv > n_values || tpos + src->nkeys > n_times) {
      ok = 0;
      break;
    }
    t->values = values + vpos;
    vpos += nv;
    t->times = times + tpos;
    tpos += src->nkeys;
    t->current = NULL;
    t->rel = NULL;
    t->eases = NULL;
    int32_t tf = track_flags ? track_flags[i] : 7;
    if (has_current && cur_buf && (tf & 2) && cpos + src->nkeys <= n_current) {
      for (int32_t k = 0; k < src->nkeys; k++) cur_buf[cpos + k] = current[cpos + k] ? 1 : 0;
      t->current = cur_buf + cpos;
      cpos += src->nkeys;
    }
    if (has_rel && rel_buf && (tf & 4) && rpos + src->nkeys <= n_rel) {
      for (int32_t k = 0; k < src->nkeys; k++) rel_buf[rpos + k] = (int8_t)rel[rpos + k];
      t->rel = rel_buf + rpos;
      rpos += src->nkeys;
    }
    if (has_eases && src->nkeys > 1 && (tf & 1)) {
      int32_t segs = src->nkeys - 1;
      if (epos + segs > n_eases) {
        ok = 0;
        break;
      }
      for (int32_t k = 0; k < segs; k++) {
        const BKEase *e = mb_Ease_ptr(ease_handles[epos + k]);
        if (e) {
          ease_buf[epos + k] = *e;
        } else {
          memset(&ease_buf[epos + k], 0, sizeof(BKEase));
        }
      }
      t->eases = ease_buf + epos;
      epos += segs;
    }
  }
  void *result = NULL;
  if (ok) {
    vars->on = token ? shim_motion_on : NULL;
    vars->data = (void *)(uintptr_t)token;
    vars->free_data = token ? shim_motion_free : NULL;
    BKMotion *m = BK_tween(&BK_anim_node, node, tracks, (int)n_tracks, vars);
    if (m) result = mb_motion_box(m, 1);
    /* on failure BK_tween already called vars->free_data(token) */
  } else if (token) {
    shim_motion_free((void *)(uintptr_t)token);
  }
  free(tracks);
  free(ease_buf);
  free(cur_buf);
  free(rel_buf);
  return result;
}

/* Legacy signature: every track is assumed to supply the selected arrays. */
MOONBIT_FFI_EXPORT void *mbx_tween_node(void *h_node, void **track_handles, float *values,
                                        float *times, void **ease_handles, int32_t *current,
                                        int32_t *rel, int32_t has_eases, int32_t has_current,
                                        int32_t has_rel, void *h_vars, uint64_t token) {
  return mbx_tween_node_ex(h_node, track_handles, values, times, ease_handles, current, rel,
                           has_eases, has_current, has_rel, h_vars, token, NULL);
}

MOONBIT_FFI_EXPORT void *mbx_timeline(void *h_vars, uint64_t token) {
  BKMotionVars *vars = mb_MotionVars_ptr(h_vars);
  if (!vars) return NULL;
  vars->on = token ? shim_motion_on : NULL;
  vars->data = (void *)(uintptr_t)token;
  vars->free_data = token ? shim_motion_free : NULL;
  BKMotion *m = BK_timeline(vars);
  return m ? mb_motion_box(m, 1) : NULL;
}

MOONBIT_FFI_EXPORT double mbx_timeline_call(void *h_tl, uint64_t token, moonbit_string_t position) {
  BKMotion *tl = mb_motion_ptr(h_tl);
  if (!tl) {
    if (token) shim_motion_free((void *)(uintptr_t)token);
    return 0.0;
  }
  char *cpos = mb_str_dup(position);
  double r = BK_timeline_call(tl, shim_motion_on, (void *)(uintptr_t)token, shim_motion_free,
                              cpos ? cpos : "");
  free(cpos);
  return r;
}

/* ---- Stagger string fields ------------------------------------------------- */

MOONBIT_FFI_EXPORT void mbx_stagger_set_from(void *h, moonbit_string_t s) {
  BKStagger *p = mb_Stagger_ptr(h);
  if (p) mbx_set_cstr_field_keep_old(&p->from, s);
}
MOONBIT_FFI_EXPORT moonbit_string_t mbx_stagger_get_from(void *h) {
  BKStagger *p = mb_Stagger_ptr(h);
  return mbx_get_cstr_field(p ? p->from : NULL);
}
MOONBIT_FFI_EXPORT void mbx_stagger_set_axis(void *h, moonbit_string_t s) {
  BKStagger *p = mb_Stagger_ptr(h);
  if (p) mbx_set_cstr_field_keep_old(&p->axis, s);
}
MOONBIT_FFI_EXPORT moonbit_string_t mbx_stagger_get_axis(void *h) {
  BKStagger *p = mb_Stagger_ptr(h);
  return mbx_get_cstr_field(p ? p->axis : NULL);
}

MOONBIT_FFI_EXPORT int32_t mbx_stagger_strings(void *h_st, moonbit_string_t from,
                                               moonbit_string_t axis, int32_t count, double *out) {
  BKStagger *p = mb_Stagger_ptr(h_st);
  if (!p || !out || count < 0 || count > Moonbit_array_length(out)) return 0;
  if (count == 0) return 1;
  BKStagger tmp = *p;
  char *cf = mb_str_dup(from);
  char *ca = mb_str_dup(axis);
  tmp.from = cf;
  tmp.axis = ca;
  BK_stagger(&tmp, (int)count, out);
  free(cf);
  free(ca);
  return 1;
}

/* Monotonic wall clock in milliseconds for window-loop pacing and timers. */
MOONBIT_FFI_EXPORT int32_t mb_ui_monotonic_ms(void) {
#ifdef _WIN32
  return (int32_t)(GetTickCount64() & 0x7fffffffULL);
#else
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (int32_t)(((int64_t)ts.tv_sec * 1000 + ts.tv_nsec / 1000000) & 0x7fffffffLL);
#endif
}

/* Writes `len` bytes to UTF-8 `path`; returns 0 on success. Lives in the root
 * package stub so `@ui` CLI capture helpers need no `native-stub` of their own. */
MOONBIT_FFI_EXPORT int32_t mb_ui_write_file(moonbit_string_t path, moonbit_bytes_t data, int32_t len) {
  if (!path || len < 0 || (data == NULL && len > 0)) return -1;
  if (data != NULL && len > Moonbit_array_length(data)) return -1;
  char *p = mb_str_dup(path);
  if (!p) return -1;
  FILE *f = fopen(p, "wb");
  free(p);
  if (!f) return -1;
  size_t w = len > 0 ? fwrite(data, 1, (size_t)len, f) : 0;
  int c = fclose(f);
  return (w == (size_t)len && c == 0) ? 0 : -1;
}

/* Creates UTF-8 `path` and missing parents; returns 0 when it exists afterwards. */
MOONBIT_FFI_EXPORT int32_t mb_ui_mkdirs(moonbit_string_t path) {
  if (!path) return -1;
  char *p = mb_str_dup(path);
  if (!p) return -1;
  size_t n = strlen(p);
  if (n == 0) {
    free(p);
    return -1;
  }
  int last = 0;
  for (size_t i = 1; i <= n; i++) {
    char c = p[i];
    if (c == '/' || c == '\\' || c == 0) {
      char saved = p[i];
      p[i] = 0;
      int skip = (i == 2 && p[1] == ':');
      if (!skip && p[0] != 0) {
#ifdef _WIN32
        last = _mkdir(p);
#else
        last = mkdir(p, 0755);
#endif
        if (last != 0 && errno == EEXIST) last = 0;
      }
      p[i] = saved;
    }
  }
  struct stat st;
  int ok = (stat(p, &st) == 0);
  free(p);
  return ok ? 0 : (last == 0 ? 0 : -1);
}

/* Copies `BUI_raster_pixels` directly into a preallocated MoonBit `Bytes` buffer.
 * When `set_alpha` is nonzero, overwrites byte 3 of every pixel with 0xff so an
 * opaque target reports opaque premultiplied pixels without a MoonBit pass. */
MOONBIT_FFI_EXPORT int32_t mb_ui_raster_pixels_copy(void *h, moonbit_bytes_t out, int32_t cap, int32_t set_alpha) {
  BuiRaster *r = mb_raster_ptr(h);
  if (!r || !out) return 0;
  int w = BUI_raster_width(r), hh = BUI_raster_height(r);
  if (w <= 0 || hh <= 0) return 0;
  int64_t need = (int64_t)w * (int64_t)hh * 4;
  const uint32_t *px = BUI_raster_pixels(r);
  if (!px || need > 2147483647LL || (int64_t)cap < need) return 0;
  memcpy(out, px, (size_t)need);
  if (set_alpha) {
    for (int32_t i = 3; i < need; i += 4) out[i] = 0xff;
  }
  return (int32_t)need;
}
