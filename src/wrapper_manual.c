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
#ifndef _WIN32
/* clock_gettime / CLOCK_MONOTONIC, nanosleep and FD_CLOEXEC under strict -std=. */
#define _POSIX_C_SOURCE 200809L
#endif
#include "bui_common.h"
#include "kit_intern.h"
#include "GPU_backend_sink.h"
#include <math.h>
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
#include <fcntl.h>
#include <poll.h>
#include <pthread.h>
#include <time.h>
#include <sys/types.h>
#include <unistd.h>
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

MOONBIT_FFI_EXPORT int32_t mbx_context_set_host(void *h_ctx, uint64_t token) {
  BKContext *ctx = mb_context_ptr(h_ctx);
  if (!ctx) return 0;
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
  return 1;
}

/* ---- BK_window_set_callbacks ---------------------------------------------- */

MOONBIT_FFI_EXPORT int32_t mbx_window_set_callbacks(void *h_win, uint64_t token) {
  BKWindow *win = mb_window_ptr(h_win);
  if (!win) return 0;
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
  return 1;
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

/* Header-safe node free: detaches any attached context header in the subtree
 * that BK_node_free will free directly, before BK_node_free runs. */
typedef struct {
  BKContext *ctx;
  BKNode *hdr;
} MbCtxHdrPair;

void mbx_node_free_raw(BKNode *p) {
  if (!p) return;
  size_t stack_cap = 64, stack_len = 0;
  BKNode **stack = (BKNode **)malloc(stack_cap * sizeof(BKNode *));
  size_t pair_cap = 16, pair_len = 0;
  MbCtxHdrPair *pairs = (MbCtxHdrPair *)malloc(pair_cap * sizeof(MbCtxHdrPair));
  if (stack) stack[stack_len++] = p;
  while (stack && stack_len > 0) {
    BKNode *n = stack[--stack_len];
    BKContext *nctx = n->ctx_root;
    if (nctx && nctx->header == n && pairs) {
      if (pair_len == pair_cap) {
        size_t ncap = pair_cap * 2;
        MbCtxHdrPair *np = (MbCtxHdrPair *)realloc(pairs, ncap * sizeof(MbCtxHdrPair));
        if (np) {
          pairs = np;
          pair_cap = ncap;
        }
      }
      if (pair_len < pair_cap) {
        pairs[pair_len].ctx = nctx;
        pairs[pair_len].hdr = n;
        pair_len++;
      }
    }
    int nkids = BK_node_child_count(n);
    for (int i = 0; i < nkids; i++) {
      BKNode *c = BK_node_child(n, i);
      if (!c || BK_node_ref(c) != NULL) continue;
      if (stack_len == stack_cap) {
        size_t ncap = stack_cap * 2;
        BKNode **ns = (BKNode **)realloc(stack, ncap * sizeof(BKNode *));
        if (!ns) continue;
        stack = ns;
        stack_cap = ncap;
      }
      stack[stack_len++] = c;
    }
  }
  free(stack);
  if (pairs) {
    for (size_t i = 0; i < pair_len; i++) {
      bk_forget(pairs[i].ctx, pairs[i].hdr);
      BK_context_set_header(pairs[i].ctx, NULL);
    }
    free(pairs);
  }
  if (p->ctx_root && p->ctx_root->root != p && p->ctx_root->header != p) {
    p->ctx_root = NULL;
  }
  BK_node_free(p);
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

/* BUI_raster_damage: flattened rects {x,y,w,h} into out (capacity in rects);
 * returns the total C rect count (non-destructive query). */
MOONBIT_FFI_EXPORT int32_t mbx_raster_damage_copy(void *h, int32_t *out, int32_t cap_rects) {
  BuiRaster *r = mb_raster_ptr(h);
  if (!r) return 0;
  const int(*rects)[4] = NULL;
  int n = BUI_raster_damage(r, &rects);
  if (n <= 0) return n;
  if (!rects) return 0;
  int copy_n = (out && cap_rects > 0) ? (n < cap_rects ? n : cap_rects) : 0;
  for (int i = 0; i < copy_n; i++) {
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

/* Live TreeItem MbBox links, indexed by box (for untrack) and by item (for
 * invalidation when C frees an item without knowing its MoonBit boxes). Links
 * stay owned by their box's GC finalizer and are never freed on invalidation. */
typedef struct MbTreeBoxLink {
  MbBox *b;
  BKTreeItem *item;
  struct MbTreeBoxLink *next_box;
  struct MbTreeBoxLink *next_item;
} MbTreeBoxLink;

#define MB_TBOX_BUCKETS 1024
static MbTreeBoxLink *g_tbox_by_box[MB_TBOX_BUCKETS];
static MbTreeBoxLink *g_tbox_by_item[MB_TBOX_BUCKETS];

static size_t mbx_tbox_bucket(const void *p) {
  return ((uintptr_t)p >> 4) % MB_TBOX_BUCKETS;
}

void mbx_treeitem_track_box(MbBox *b, BKTreeItem *p) {
  if (!b || !p) return;
  size_t hb = mbx_tbox_bucket((const void *)b);
  for (MbTreeBoxLink *l = g_tbox_by_box[hb]; l; l = l->next_box) {
    if (l->b == b) return;
  }
  MbTreeBoxLink *l = (MbTreeBoxLink *)calloc(1, sizeof(MbTreeBoxLink));
  if (!l) return;
  l->b = b;
  l->item = p;
  l->next_box = g_tbox_by_box[hb];
  g_tbox_by_box[hb] = l;
  size_t hi = mbx_tbox_bucket((const void *)p);
  l->next_item = g_tbox_by_item[hi];
  g_tbox_by_item[hi] = l;
}

void mbx_treeitem_untrack_box(MbBox *b) {
  if (!b) return;
  size_t hb = mbx_tbox_bucket((const void *)b);
  MbTreeBoxLink **pb = &g_tbox_by_box[hb];
  MbTreeBoxLink *l = *pb;
  while (l && l->b != b) {
    pb = &l->next_box;
    l = l->next_box;
  }
  if (!l) return;
  *pb = l->next_box;
  size_t hi = mbx_tbox_bucket((const void *)l->item);
  MbTreeBoxLink **pi = &g_tbox_by_item[hi];
  while (*pi && *pi != l) pi = &(*pi)->next_item;
  if (*pi) *pi = l->next_item;
  free(l);
}

static void mbx_treeitem_invalidate_item_boxes(BKTreeItem *it) {
  if (!it) return;
  size_t hi = mbx_tbox_bucket((const void *)it);
  for (MbTreeBoxLink *l = g_tbox_by_item[hi]; l; l = l->next_item) {
    if (l->item == it && l->b) {
      l->b->ptr = NULL;
      l->b->owned = 0;
    }
  }
}

static void mbx_treeitem_invalidate_for_free(BKTreeItem *it) {
  if (!it) return;
  size_t cap = 64, n = 0;
  BKTreeItem **stack = (BKTreeItem **)malloc(cap * sizeof(BKTreeItem *));
  if (!stack) {
    mbx_treeitem_invalidate_item_boxes(it);
    return;
  }
  stack[n++] = it;
  while (n > 0) {
    BKTreeItem *cur = stack[--n];
    mbx_treeitem_invalidate_item_boxes(cur);
    int nkids = BK_tree_item_child_count(cur);
    for (int i = 0; i < nkids; i++) {
      BKTreeItem *kid = BK_tree_item_child(cur, i);
      if (!kid || BK_tree_item_ref(kid) != NULL) continue;
      if (n == cap) {
        size_t ncap = cap * 2;
        BKTreeItem **ns = (BKTreeItem **)realloc(stack, ncap * sizeof(BKTreeItem *));
        if (!ns) continue;
        stack = ns;
        cap = ncap;
      }
      stack[n++] = kid;
    }
  }
  free(stack);
}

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
      mbx_treeitem_invalidate_for_free(it);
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
  /* `it->ref` was overwritten or cleared: recover our own kind-2 control record
   * for this item so dropping the box releases only its own hold instead of
   * raw-freeing an item that a parent/tree still holds. */
  for (size_t bi = 0; bi < MB_REF_BUCKETS; bi++) {
    for (MbRefRec *r = g_ref_buckets[bi]; r; r = r->next) {
      if (r->kind == 2 && r->ptr == (void *)p) {
        mbx_ref_release((void *)r);
        return;
      }
    }
  }
  mbx_treeitem_invalidate_for_free(p);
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

static void *mbx_a11y_node_copy(const BKA11yNode *src) {
  if (!src) return NULL;
  MbA11yNode *b =
      (MbA11yNode *)moonbit_make_external_object(mb_A11yNode_strbox_finalize, sizeof(MbA11yNode));
  if (!b) return NULL;
  b->magic = MB_MAGIC_A11yNode;
  b->v = *src;
  memset(b->owned, 0, sizeof(b->owned));
  b->owned[0] = mbx_cstr_copy(src->name);
  b->v.name = b->owned[0];
  b->owned[1] = mbx_cstr_copy(src->description);
  b->v.description = b->owned[1];
  b->owned[2] = mbx_cstr_copy(src->value);
  b->v.value = b->owned[2];
  return b;
}

/* A11yRequest boxes from events may point into C memory that goes away: copy. */
MOONBIT_FFI_EXPORT void *mbx_a11y_request_copy(uint64_t raw) {
  if (!raw) return NULL;
  const BKA11yRequest *src = (const BKA11yRequest *)(uintptr_t)raw;
  MbA11yRequest *b = (MbA11yRequest *)moonbit_make_external_object(mb_A11yRequest_strbox_finalize,
                                                                   sizeof(MbA11yRequest));
  if (!b) return NULL;
  b->magic = MB_MAGIC_A11yRequest;
  b->v = *src;
  memset(b->owned, 0, sizeof(b->owned));
  b->owned[0] = mbx_cstr_copy(src->text);
  b->v.text = b->owned[0];
  return b;
}

/* Replaces a tracked string slot: only pointers previously stored in
 * `*owned_slot` (all NULL initially or `malloc`'d copies) are freed, so borrowed
 * C pointers in `b->v` are never passed to free(). Finalizer-safe (plain free). */
static void mbx_set_owned_cstr(char **owned_slot, const char **field_slot, moonbit_string_t s) {
  if (!owned_slot || !field_slot) return;
  char *d = mb_str_dup(s);
  if (!d) return;
  free(*owned_slot);
  *owned_slot = d;
  *field_slot = d;
}

void mbx_free_owned_cstrs(char **slots, int n) {
  if (!slots) return;
  for (int i = 0; i < n; i++) {
    if (slots[i]) free(slots[i]);
    slots[i] = NULL;
  }
}

static moonbit_string_t mbx_get_cstr_field(const char *s) {
  if (!s) return mb_utf8_to_utf16("", 0);
  return mb_utf8_to_utf16(s, (int32_t)strlen(s));
}

MOONBIT_FFI_EXPORT void mbx_a11y_node_set_name(void *h, moonbit_string_t s) {
  MbA11yNode *b = (MbA11yNode *)h;
  if (mb_A11yNode_ptr(h)) mbx_set_owned_cstr(&b->owned[0], &b->v.name, s);
}
MOONBIT_FFI_EXPORT moonbit_string_t mbx_a11y_node_get_name(void *h) {
  BKA11yNode *p = mb_A11yNode_ptr(h);
  return mbx_get_cstr_field(p ? p->name : NULL);
}
MOONBIT_FFI_EXPORT void mbx_a11y_node_set_description(void *h, moonbit_string_t s) {
  MbA11yNode *b = (MbA11yNode *)h;
  if (mb_A11yNode_ptr(h)) mbx_set_owned_cstr(&b->owned[1], &b->v.description, s);
}
MOONBIT_FFI_EXPORT moonbit_string_t mbx_a11y_node_get_description(void *h) {
  BKA11yNode *p = mb_A11yNode_ptr(h);
  return mbx_get_cstr_field(p ? p->description : NULL);
}
MOONBIT_FFI_EXPORT void mbx_a11y_node_set_value(void *h, moonbit_string_t s) {
  MbA11yNode *b = (MbA11yNode *)h;
  if (mb_A11yNode_ptr(h)) mbx_set_owned_cstr(&b->owned[2], &b->v.value, s);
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
  MbA11yNode *b = (MbA11yNode *)moonbit_make_external_object(mb_A11yNode_strbox_finalize, sizeof(MbA11yNode));
  if (!b) return NULL;
  b->magic = MB_MAGIC_A11yNode;
  memset(&b->v, 0, sizeof(b->v));
  memset(b->owned, 0, sizeof(b->owned));
  return b;
}

MOONBIT_FFI_EXPORT void *mbx_a11y_request_owned_new(void) {
  MbA11yRequest *b = (MbA11yRequest *)moonbit_make_external_object(mb_A11yRequest_strbox_finalize, sizeof(MbA11yRequest));
  if (!b) return NULL;
  b->magic = MB_MAGIC_A11yRequest;
  memset(&b->v, 0, sizeof(b->v));
  memset(b->owned, 0, sizeof(b->owned));
  return b;
}

MOONBIT_FFI_EXPORT void mbx_a11y_request_set_text(void *h, moonbit_string_t s) {
  MbA11yRequest *b = (MbA11yRequest *)h;
  if (mb_A11yRequest_ptr(h)) mbx_set_owned_cstr(&b->owned[0], &b->v.text, s);
}
MOONBIT_FFI_EXPORT moonbit_string_t mbx_a11y_request_get_text(void *h) {
  BKA11yRequest *p = mb_A11yRequest_ptr(h);
  return mbx_get_cstr_field(p ? p->text : NULL);
}
MOONBIT_FFI_EXPORT const char *mbx_a11y_request_text_ptr(void *h) {
  BKA11yRequest *p = mb_A11yRequest_ptr(h);
  return p ? p->text : NULL;
}

MOONBIT_FFI_EXPORT void mbx_widget_draw_set_text(void *h, moonbit_string_t s) {
  MbWidgetDraw *b = (MbWidgetDraw *)h;
  if (mb_WidgetDraw_ptr(h)) mbx_set_owned_cstr(&b->owned[0], &b->v.text, s);
}
MOONBIT_FFI_EXPORT moonbit_string_t mbx_widget_draw_get_text(void *h) {
  BKWidgetDraw *p = mb_WidgetDraw_ptr(h);
  return mbx_get_cstr_field(p ? p->text : NULL);
}
MOONBIT_FFI_EXPORT void mbx_widget_draw_set_text2(void *h, moonbit_string_t s) {
  MbWidgetDraw *b = (MbWidgetDraw *)h;
  if (mb_WidgetDraw_ptr(h)) mbx_set_owned_cstr(&b->owned[1], &b->v.text2, s);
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
  MbImeEvent *b = (MbImeEvent *)h;
  if (mb_ImeEvent_ptr(h)) mbx_set_owned_cstr(&b->owned[0], &b->v.result, s);
}
MOONBIT_FFI_EXPORT moonbit_string_t mbx_ime_event_get_result(void *h) {
  BKImeEvent *p = mb_ImeEvent_ptr(h);
  return mbx_get_cstr_field(p ? p->result : NULL);
}
MOONBIT_FFI_EXPORT void mbx_ime_event_set_composite(void *h, moonbit_string_t s) {
  MbImeEvent *b = (MbImeEvent *)h;
  if (mb_ImeEvent_ptr(h)) mbx_set_owned_cstr(&b->owned[1], &b->v.composite, s);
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
  MbStagger *b = (MbStagger *)h;
  if (mb_Stagger_ptr(h)) mbx_set_owned_cstr(&b->owned[0], &b->v.from, s);
}
MOONBIT_FFI_EXPORT moonbit_string_t mbx_stagger_get_from(void *h) {
  BKStagger *p = mb_Stagger_ptr(h);
  return mbx_get_cstr_field(p ? p->from : NULL);
}
MOONBIT_FFI_EXPORT void mbx_stagger_set_axis(void *h, moonbit_string_t s) {
  MbStagger *b = (MbStagger *)h;
  if (mb_Stagger_ptr(h)) mbx_set_owned_cstr(&b->owned[1], &b->v.axis, s);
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

/* High-resolution monotonic clock in milliseconds for the MoonBit-side frame
 * profiler (`BUI_PROFILE`). Uses the same clock as the kit loop, unlike the
 * millisecond-granularity `mb_ui_monotonic_ms` timer helper above. */
MOONBIT_FFI_EXPORT double mbx_ui_profile_now_ms(void) {
  return bk_time() * 1000.0;
}

/* Returns 0 when `BUI_PROFILE` is unset, 2 for `BUI_PROFILE=each`, else 1.
 * Any set value (including `0` or an empty string) enables profiling, matching
 * the upstream kit `getenv("BUI_PROFILE") != NULL` behavior. */
MOONBIT_FFI_EXPORT int32_t mbx_ui_profile_mode(void) {
  const char *v = getenv("BUI_PROFILE");
  if (!v) return 0;
  return strcmp(v, "each") == 0 ? 2 : 1;
}

/* Writes one `frame ms:` profile line to stderr, matching the kit's own
 * `kit ms:` diagnostics stream. Formatting is centralized in C so MoonBit does
 * not need a float-formatting dependency. */
MOONBIT_FFI_EXPORT void mbx_ui_profile_print(
    double interval,
    double render,
    double cascade,
    double build,
    double layout,
    double place,
    double paint,
    double flush,
    double total) {
  fprintf(
      stderr,
      "frame ms: frame interval %.2f  render %.2f  cascade %.2f  build %.2f  "
      "layout %.2f  place %.2f  paint %.2f  flush %.2f  total %.2f\n",
      interval, render, cascade, build, layout, place, paint, flush, total);
  fflush(stderr);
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

/* Copies only the sub-rectangle `(x0, y0, cw, ch)` of `BUI_raster_pixels` into
 * `out` as packed rows, avoiding a full-frame copy per backdrop-filter node.
 * Returns copied byte count, or 0 on invalid arguments. */
MOONBIT_FFI_EXPORT int32_t mb_ui_raster_region_copy(
    void *h, int32_t x0, int32_t y0, int32_t cw, int32_t ch,
    moonbit_bytes_t out, int32_t cap, int32_t set_alpha) {
  BuiRaster *r = mb_raster_ptr(h);
  if (!r || !out || cw <= 0 || ch <= 0) return 0;
  int rw = BUI_raster_width(r), rh = BUI_raster_height(r);
  if (rw <= 0 || rh <= 0 || x0 < 0 || y0 < 0) return 0;
  if ((int64_t)x0 + cw > rw || (int64_t)y0 + ch > rh) return 0;
  int64_t need = (int64_t)cw * (int64_t)ch * 4;
  if (need > 2147483647LL || (int64_t)cap < need) return 0;
  const uint32_t *px = BUI_raster_pixels(r);
  if (!px) return 0;
  uint8_t *dst = (uint8_t *)out;
  const uint8_t *src = (const uint8_t *)px;
  size_t row_bytes = (size_t)cw * 4;
  size_t src_stride = (size_t)rw * 4;
  for (int32_t j = 0; j < ch; j++) {
    uint8_t *drow = dst + (size_t)j * row_bytes;
    memcpy(drow, src + (size_t)(y0 + j) * src_stride + (size_t)x0 * 4, row_bytes);
    if (set_alpha) {
      for (int32_t i = 3; i < (int32_t)row_bytes; i += 4) drow[i] = 0xff;
    }
  }
  return (int32_t)need;
}

/* ---- @ui software blur and colour-filter kernels -------------------------- */

static double ui_fx_clamp(double v, double lo, double hi) {
  if (v < lo) return lo;
  if (v > hi) return hi;
  return v;
}

static double ui_fx_clamp01(double v) { return ui_fx_clamp(v, 0.0, 1.0); }

static uint8_t ui_fx_u8_round(double v) {
  double c = ui_fx_clamp(v, 0.0, 255.0);
  int32_t t = (int32_t)(c + 0.5);
  if (t < 0) t = 0;
  if (t > 255) t = 255;
  return (uint8_t)t;
}

#ifdef _WIN32
#define UI_FX_TLS __declspec(thread)
#else
#define UI_FX_TLS _Thread_local
#endif

/* Grow-only thread-local C scratch buffers: never scanned by the GC and no
 * per-frame heap page faults. */
static UI_FX_TLS int32_t *g_ui_fx_ab = NULL;
static UI_FX_TLS size_t g_ui_fx_ab_cap = 0;
static UI_FX_TLS int32_t *g_ui_fx_col = NULL;
static UI_FX_TLS size_t g_ui_fx_col_cap = 0;
static UI_FX_TLS int32_t *g_ui_fx_lut = NULL;
static UI_FX_TLS size_t g_ui_fx_lut_cap = 0;

static int ui_fx_ensure_i32(int32_t **slot, size_t *cap, size_t need) {
  if (*slot && *cap >= need) return 1;
  void *np = realloc(*slot, need * sizeof(int32_t));
  if (!np) return 0;
  *slot = (int32_t *)np;
  *cap = need;
  return 1;
}

/* One sliding-window box blur pass on 4-byte pixels stored as int32 channels.
 * Exact C port of the previous MoonBit fx_box_pass_int math (same edge
 * replication, running sums and rounded division via an exact integer LUT). */
static void ui_box_pass_i32(
    const int32_t *src, int32_t *dst, int32_t w, int32_t h, int32_t radius,
    int horizontal, int32_t *lut, int32_t lut_cap) {
  int32_t size = radius * 2 + 1;
  int32_t half = size / 2;
  int64_t n_elem = (int64_t)w * h * 4;
  if (radius <= 0) {
    for (int64_t i = 0; i < n_elem; i++) dst[i] = src[i];
    return;
  }
  if (horizontal) {
    for (int32_t y = 0; y < h; y++) {
      int64_t row = (int64_t)y * w * 4;
      int32_t sb = 0, sg = 0, sr = 0, sa = 0;
      for (int32_t k = -radius; k <= radius; k++) {
        int32_t sx = k;
        if (sx < 0) sx = 0;
        else if (sx >= w) sx = w - 1;
        int64_t o = row + (int64_t)sx * 4;
        sb += src[o];
        sg += src[o + 1];
        sr += src[o + 2];
        sa += src[o + 3];
      }
      for (int32_t x = 0; x < w; x++) {
        int64_t o = row + (int64_t)x * 4;
        int32_t i0 = sb + half, i1 = sg + half, i2 = sr + half, i3 = sa + half;
        dst[o]     = (i0 >= 0 && i0 < lut_cap) ? lut[i0] : i0 / size;
        dst[o + 1] = (i1 >= 0 && i1 < lut_cap) ? lut[i1] : i1 / size;
        dst[o + 2] = (i2 >= 0 && i2 < lut_cap) ? lut[i2] : i2 / size;
        dst[o + 3] = (i3 >= 0 && i3 < lut_cap) ? lut[i3] : i3 / size;
        int32_t ax = x + radius + 1;
        if (ax >= w) ax = w - 1;
        int32_t rx = x - radius;
        if (rx < 0) rx = 0;
        int64_t ao = row + (int64_t)ax * 4;
        int64_t ro = row + (int64_t)rx * 4;
        sb = sb + src[ao] - src[ro];
        sg = sg + src[ao + 1] - src[ro + 1];
        sr = sr + src[ao + 2] - src[ro + 2];
        sa = sa + src[ao + 3] - src[ro + 3];
      }
    }
  } else {
    int32_t *cb = g_ui_fx_col;
    int32_t *cg = cb + w;
    int32_t *cr = cg + w;
    int32_t *ca = cr + w;
    memset(cb, 0, (size_t)w * 4 * sizeof(int32_t));
    for (int32_t y = -radius; y <= radius; y++) {
      int32_t sy = y;
      if (sy < 0) sy = 0;
      else if (sy >= h) sy = h - 1;
      int64_t row = (int64_t)sy * w * 4;
      for (int32_t x = 0; x < w; x++) {
        int64_t o = row + (int64_t)x * 4;
        cb[x] += src[o];
        cg[x] += src[o + 1];
        cr[x] += src[o + 2];
        ca[x] += src[o + 3];
      }
    }
    for (int32_t y = 0; y < h; y++) {
      int32_t ay = y + radius + 1;
      if (ay >= h) ay = h - 1;
      int32_t ry = y - radius;
      if (ry < 0) ry = 0;
      int64_t arow = (int64_t)ay * w * 4;
      int64_t rrow = (int64_t)ry * w * 4;
      int64_t drow = (int64_t)y * w * 4;
      for (int32_t x = 0; x < w; x++) {
        int64_t o = (int64_t)x * 4;
        int32_t i0 = cb[x] + half, i1 = cg[x] + half, i2 = cr[x] + half, i3 = ca[x] + half;
        dst[drow + o]     = (i0 >= 0 && i0 < lut_cap) ? lut[i0] : i0 / size;
        dst[drow + o + 1] = (i1 >= 0 && i1 < lut_cap) ? lut[i1] : i1 / size;
        dst[drow + o + 2] = (i2 >= 0 && i2 < lut_cap) ? lut[i2] : i2 / size;
        dst[drow + o + 3] = (i3 >= 0 && i3 < lut_cap) ? lut[i3] : i3 / size;
        cb[x] = cb[x] + src[arow + o] - src[rrow + o];
        cg[x] = cg[x] + src[arow + o + 1] - src[rrow + o + 1];
        cr[x] = cr[x] + src[arow + o + 2] - src[rrow + o + 2];
        ca[x] = ca[x] + src[arow + o + 3] - src[rrow + o + 3];
      }
    }
  }
}

void mb_ui_blur_in_place(uint8_t *buf, int32_t w, int32_t h, double sigma) {
  if (!buf || w <= 0 || h <= 0 || !(sigma > 0.0)) return;
  int64_t area = (int64_t)w * h;
  if (area <= 0 || area > 33554432LL) return;
  size_t len = (size_t)area * 4;
  if (!ui_fx_ensure_i32(&g_ui_fx_ab, &g_ui_fx_ab_cap, len * 2)) return;
  if (!ui_fx_ensure_i32(&g_ui_fx_col, &g_ui_fx_col_cap, (size_t)w * 4)) return;
  int32_t *a = g_ui_fx_ab;
  int32_t *b = g_ui_fx_ab + len;

  double w_ideal = sqrt(12.0 * sigma * sigma / 3.0 + 1.0);
  int32_t wl = (int32_t)floor(w_ideal);
  if (wl % 2 == 0) wl = wl - 1;
  if (wl < 1) wl = 1;
  int32_t wu = wl + 2;
  double m_ideal = (12.0 * sigma * sigma - 3.0 * (double)(wl * wl) -
                    12.0 * (double)wl - 9.0) /
                   (0.0 - 4.0 * (double)wl - 4.0);
  int32_t m = (int32_t)(m_ideal + 0.5);
  if (m < 0) m = 0;
  if (m > 3) m = 3;
  int32_t r0 = (m >= 1 ? wl : wu) / 2;
  int32_t r1 = (m >= 2 ? wl : wu) / 2;
  int32_t r2 = (m >= 3 ? wl : wu) / 2;

  int32_t max_r = r0 > r1 ? r0 : r1;
  if (r2 > max_r) max_r = r2;
  int64_t max_size = (int64_t)max_r * 2 + 1;
  if (max_size < 1) max_size = 1;
  size_t lut_need = (size_t)(256 * max_size + max_size + 16);
  if (!ui_fx_ensure_i32(&g_ui_fx_lut, &g_ui_fx_lut_cap, lut_need)) return;
  int32_t lut_cap = (int32_t)g_ui_fx_lut_cap;

  for (size_t i = 0; i < len; i++) a[i] = (int32_t)buf[i];

  int32_t cur_size = -1;
  int32_t radii[3] = { r0, r1, r2 };
  for (int pass = 0; pass < 3; pass++) {
    int32_t radius = radii[pass];
    int32_t size = radius * 2 + 1;
    if (size != cur_size) {
      for (int32_t i = 0; i < lut_cap; i++) g_ui_fx_lut[i] = i / size;
      cur_size = size;
    }
    ui_box_pass_i32(a, b, w, h, radius, 1, g_ui_fx_lut, lut_cap);
    ui_box_pass_i32(b, a, w, h, radius, 0, g_ui_fx_lut, lut_cap);
  }

  for (size_t i = 0; i < len; i++) {
    int32_t v = a[i];
    if (v < 0) v = 0;
    if (v > 255) v = 255;
    buf[i] = (uint8_t)v;
  }
}

/* Applies one premultiplied colour filter in place. `kind`:
 * 0 Brightness, 1 Contrast, 2 Grayscale, 3 Sepia, 4 Invert, 5 Saturate,
 * 6 HueRotate (matrix in `m[0..8]`), 7 Opacity. Exact port of apply_filters. */
static void ui_color_filter_raw(
    uint8_t *buf, int32_t w, int32_t h, int32_t kind, double v, const double *m) {
  if (!buf || w <= 0 || h <= 0) return;
  int64_t area = (int64_t)w * h;
  if (area <= 0 || area > 33554432LL || (int64_t)area * 4 > 2147483647LL) return;
  if (kind == 6 && !m) return;
  int64_t n = area;
  double k = ui_fx_clamp01(v);
  double sm00 = 0.0, sm01 = 0.0, sm02 = 0.0;
  double sm10 = 0.0, sm11 = 0.0, sm12 = 0.0;
  double sm20 = 0.0, sm21 = 0.0, sm22 = 0.0;
  if (kind == 5) {
    sm00 = 0.213 + 0.787 * v; sm01 = 0.715 - 0.715 * v; sm02 = 0.072 - 0.072 * v;
    sm10 = 0.213 - 0.213 * v; sm11 = 0.715 + 0.285 * v; sm12 = 0.072 - 0.072 * v;
    sm20 = 0.213 - 0.213 * v; sm21 = 0.715 - 0.715 * v; sm22 = 0.072 + 0.928 * v;
  } else if (kind == 6) {
    sm00 = m[0]; sm01 = m[1]; sm02 = m[2];
    sm10 = m[3]; sm11 = m[4]; sm12 = m[5];
    sm20 = m[6]; sm21 = m[7]; sm22 = m[8];
  }
  for (int64_t i = 0; i < n; i++) {
    int64_t o = i * 4;
    double a = (double)(int32_t)buf[o + 3] / 255.0;
    if (a > 0.0) {
      double sb = ui_fx_clamp01((double)(int32_t)buf[o] / 255.0 / a);
      double sg = ui_fx_clamp01((double)(int32_t)buf[o + 1] / 255.0 / a);
      double sr = ui_fx_clamp01((double)(int32_t)buf[o + 2] / 255.0 / a);
      double nr = sr, ng = sg, nb = sb, na = a;
      switch (kind) {
        case 0:
          nr = sr * v; ng = sg * v; nb = sb * v;
          break;
        case 1:
          nr = (sr - 0.5) * v + 0.5;
          ng = (sg - 0.5) * v + 0.5;
          nb = (sb - 0.5) * v + 0.5;
          break;
        case 2: {
          double lum = 0.2126 * sr + 0.7152 * sg + 0.0722 * sb;
          nr = sr + (lum - sr) * k;
          ng = sg + (lum - sg) * k;
          nb = sb + (lum - sb) * k;
          break;
        }
        case 3: {
          double r2 = 0.393 * sr + 0.769 * sg + 0.189 * sb;
          double g2 = 0.349 * sr + 0.686 * sg + 0.168 * sb;
          double b2 = 0.272 * sr + 0.534 * sg + 0.131 * sb;
          nr = sr + (r2 - sr) * k;
          ng = sg + (g2 - sg) * k;
          nb = sb + (b2 - sb) * k;
          break;
        }
        case 4:
          nr = sr + (1.0 - sr - sr) * k;
          ng = sg + (1.0 - sg - sg) * k;
          nb = sb + (1.0 - sb - sb) * k;
          break;
        case 5:
          nr = sm00 * sr + sm01 * sg + sm02 * sb;
          ng = sm10 * sr + sm11 * sg + sm12 * sb;
          nb = sm20 * sr + sm21 * sg + sm22 * sb;
          break;
        case 6:
          nr = sm00 * sr + sm01 * sg + sm02 * sb;
          ng = sm10 * sr + sm11 * sg + sm12 * sb;
          nb = sm20 * sr + sm21 * sg + sm22 * sb;
          break;
        case 7:
          na = a * k;
          break;
        default:
          break;
      }
      double aa = ui_fx_clamp01(na);
      buf[o]     = ui_fx_u8_round(ui_fx_clamp01(nb) * aa * 255.0);
      buf[o + 1] = ui_fx_u8_round(ui_fx_clamp01(ng) * aa * 255.0);
      buf[o + 2] = ui_fx_u8_round(ui_fx_clamp01(nr) * aa * 255.0);
      buf[o + 3] = ui_fx_u8_round(aa * 255.0);
    }
  }
}

void mb_ui_color_filter(
    uint8_t *buf, int32_t w, int32_t h, int32_t kind, double v, double *m) {
  ui_color_filter_raw(buf, w, h, kind, v, (const double *)m);
}

static double ui_fx_min2(double a, double b) { return a < b ? a : b; }
static double ui_fx_max2(double a, double b) { return a > b ? a : b; }

/* Exact port of fx_round_rect_cov with explicit corner radii. */
static double ui_round_rect_cov_c(
    double px, double py, double x, double y, double w, double h,
    double rtl, double rtr, double rbr, double rbl) {
  if (w <= 0.0 || h <= 0.0) return 0.0;
  if (px < x - 1.0 || py < y - 1.0 || px > x + w + 1.0 || py > y + h + 1.0) return 0.0;
  double lx = px - x, ly = py - y;
  double maxr = ui_fx_min2(w, h) / 2.0;
  int left = lx < w / 2.0, top = ly < h / 2.0;
  double r0 = left ? (top ? rtl : rbl) : (top ? rtr : rbr);
  double r = r0 > maxr ? maxr : (r0 < 0.0 ? 0.0 : r0);
  double u = left ? lx : w - lx;
  double v = top ? ly : h - ly;
  double sdf;
  if (r > 0.0 && u < r && v < r) {
    double du = r - u, dv = r - v;
    sdf = hypot(du, dv) - r;
  } else {
    sdf = 0.0 - ui_fx_min2(u, v);
  }
  return ui_fx_clamp01(0.5 - sdf);
}

/* Exact port of fx_scale_px (premultiplied byte buffer at pixel offset 0). */
static void ui_fx_scale_px_raw(uint8_t *b, double cov) {
  if (cov >= 0.9999) return;
  if (cov <= 0.0001) { b[0] = 0; b[1] = 0; b[2] = 0; b[3] = 0; return; }
  b[0] = ui_fx_u8_round((double)(int32_t)b[0] * cov);
  b[1] = ui_fx_u8_round((double)(int32_t)b[1] * cov);
  b[2] = ui_fx_u8_round((double)(int32_t)b[2] * cov);
  b[3] = ui_fx_u8_round((double)(int32_t)b[3] * cov);
}

static uint8_t ui_fx_trunc_u8(double v) {
  int32_t t = (int32_t)v;
  if (t < 0) t = 0;
  if (t > 255) t = 255;
  return (uint8_t)t;
}

static double ui_fx_linear_t_c(double angle_deg, double rx, double ry) {
  const double pi = 3.141592653589793;
  double rad = angle_deg * pi / 180.0;
  double dx = sin(rad);
  double dy = 0.0 - cos(rad);
  double denom = fabs(dx) + fabs(dy);
  if (denom <= 0.0) return 0.5;
  return 0.5 + (rx * dx + ry * dy) / denom;
}

/* Applies non-DropShadow, non-HueRotate filter specs `fs = [count, k0, v0, ...]`
 * (`kind` 100 = Blur(sigma), 0..5,7 = colour filter kinds of ui_color_filter_raw). */
static void ui_apply_fspec_raw(uint8_t *buf, int32_t w, int32_t h, const double *fs) {
  if (!fs) return;
  int32_t count = (int32_t)fs[0];
  for (int32_t i = 0; i < count; i++) {
    int32_t kind = (int32_t)fs[1 + 2 * i];
    double v = fs[2 + 2 * i];
    if (kind == 100) {
      mb_ui_blur_in_place(buf, w, h, v);
    } else if (kind >= 0 && kind <= 7) {
      ui_color_filter_raw(buf, w, h, kind, v, NULL);
    }
  }
}

static int ui_fx_ensure_u8(uint8_t **slot, size_t *cap, size_t need) {
  if (*slot && *cap >= need) return 1;
  void *np = realloc(*slot, need);
  if (!np) return 0;
  *slot = (uint8_t *)np;
  *cap = need;
  return 1;
}

static UI_FX_TLS uint8_t *g_ui_bd_in = NULL;
static UI_FX_TLS size_t g_ui_bd_in_cap = 0;
static UI_FX_TLS uint8_t *g_ui_bd_out = NULL;
static UI_FX_TLS size_t g_ui_bd_out_cap = 0;
static UI_FX_TLS uint8_t *g_ui_px_tmp = NULL;
static UI_FX_TLS size_t g_ui_px_tmp_cap = 0;

static void ui_c_blit(
    uint8_t *px, int32_t w, int32_t h, BuiRaster *dst,
    double x, double y, double dw, double dh) {
  BuiPixmap img;
  memset(&img, 0, sizeof(img));
  img.px = (const uint32_t *)(const void *)px;
  img.w = w;
  img.h = h;
  img.format = BUI_PIXMAP_ARGB;
  BUI_raster_image(dst, (float)x, (float)y, (float)dw, (float)dh, &img, NULL, 1.0f, 0);
}

void mb_ui_raster_clear_full_c(void *h) {
  BuiRaster *r = mb_raster_ptr(h);
  if (!r) return;
  BUI_raster_set_clip(r, 0, 0, 0, 0);
  BUI_raster_clear(r, 0, 0, BUI_raster_width(r), BUI_raster_height(r));
}

/* Zero-copy layer composite for pooled CPU offscreen rasters.
 * `p` (length 16): [0]dx, [1]dy, [2]lw, [3]lh, [4]mode, [5..8]box x,y,w,h,
 * [9..12]corners tl,tr,br,bl, [13]opacity, [14]apply_op, [15]has_mask.
 * mode 0: optional opacity then `fs` filters; mode 1: optional mask then optional
 * opacity; mode 2: rounded mask. Blits `off` directly into `dst` via BUI_raster_image.
 * Returns 1 when drawn in C, 0 when caller should use fallback path. */
int32_t mb_ui_layer_comp_c(void *off_h, void *dst_h, double *p, double *fs) {
  BuiRaster *off = mb_raster_ptr(off_h);
  BuiRaster *dst = mb_raster_ptr(dst_h);
  if (!off || !dst || !p || BUI_raster_is_gpu(off)) return 0;
  int32_t lw = (int32_t)p[2], lh = (int32_t)p[3];
  if (lw <= 0 || lh <= 0) return 0;
  uint8_t *px = (uint8_t *)(void *)BUI_raster_pixels(off);
  if (!px) return 0;
  int mode = (int)p[4];
  int64_t npix = (int64_t)lw * lh;
  double rtl = p[9], rtr = p[10], rbr = p[11], rbl = p[12];
  double bx = p[5], by = p[6], bw = p[7], bh = p[8];

  double rmax = rtl;
  if (rtr > rmax) rmax = rtr;
  if (rbr > rmax) rmax = rbr;
  if (rbl > rmax) rmax = rbl;
  if (rmax < 0.0) rmax = 0.0;
  const double bix0 = bx + rmax + 1.0, bix1 = bx + bw - rmax - 1.0;
  const double biy0 = by + rmax + 1.0, biy1 = by + bh - rmax - 1.0;
  const int has_interior = (bix1 > bix0 && biy1 > biy0);

  if (mode == 0) {
    if (p[14] != 0.0) {
      for (int64_t i = 0; i < npix; i++) ui_fx_scale_px_raw(px + i * 4, p[13]);
    }
    ui_apply_fspec_raw(px, lw, lh, fs);
  } else if (mode == 1) {
    if (p[15] != 0.0) {
      for (int32_t y = 0; y < lh; y++) {
        double py = (double)y + 0.5;
        int in_y = has_interior && py >= biy0 && py < biy1;
        for (int32_t x = 0; x < lw; x++) {
          double fx = (double)x + 0.5;
          if (in_y && fx >= bix0 && fx < bix1) continue; /* cov == 1: untouched */
          double cov = ui_round_rect_cov_c(fx, py, bx, by, bw, bh, rtl, rtr, rbr, rbl);
          ui_fx_scale_px_raw(px + ((int64_t)y * lw + x) * 4, cov);
        }
      }
    }
    if (p[14] != 0.0) {
      for (int64_t i = 0; i < npix; i++) ui_fx_scale_px_raw(px + i * 4, p[13]);
    }
  } else {
    for (int32_t y = 0; y < lh; y++) {
      double py = (double)y + 0.5;
      int in_y = has_interior && py >= biy0 && py < biy1;
      for (int32_t x = 0; x < lw; x++) {
        double fx = (double)x + 0.5;
        if (in_y && fx >= bix0 && fx < bix1) continue; /* cov == 1: untouched */
        double cov = ui_round_rect_cov_c(fx, py, bx, by, bw, bh, rtl, rtr, rbr, rbl);
        ui_fx_scale_px_raw(px + ((int64_t)y * lw + x) * 4, cov);
      }
    }
  }
  ui_c_blit(px, lw, lh, dst, p[0], p[1], lw, lh);
  return 1;
}

/* Backdrop blur + colour filters + rounded mask in C without intermediate
 * MoonBit buffers. `p` (length 19): [0]cx0, [1]cy0, [2]bw, [3]bh, [4]ex0, [5]ey0,
 * [6]ew, [7]eh, [8]x, [9]y, [10]w, [11]h, [12..15]corners, [16]rmax,
 * [17]square_no_cp, [18]set_alpha. `fs` filter specs as above. */
void mb_ui_backdrop_fast_c(void *dst_h, double *p, double *fs) {
  BuiRaster *dst = mb_raster_ptr(dst_h);
  if (!dst || !p) return;
  int32_t cx0 = (int32_t)p[0], cy0 = (int32_t)p[1], bw = (int32_t)p[2], bh = (int32_t)p[3];
  int32_t ex0 = (int32_t)p[4], ey0 = (int32_t)p[5], ew = (int32_t)p[6], eh = (int32_t)p[7];
  if (bw <= 0 || bh <= 0 || ew <= 0 || eh <= 0) return;
  if ((int64_t)ew * eh * 4 > 2147483647LL || (int64_t)bw * bh * 4 > 2147483647LL) return;
  if (!ui_fx_ensure_u8(&g_ui_bd_in, &g_ui_bd_in_cap, (size_t)ew * eh * 4) ||
      !ui_fx_ensure_u8(&g_ui_bd_out, &g_ui_bd_out_cap, (size_t)bw * bh * 4)) return;
  const uint8_t *src = (const uint8_t *)BUI_raster_pixels(dst);
  if (!src) return;
  size_t src_stride = (size_t)BUI_raster_width(dst) * 4;
  for (int32_t j = 0; j < eh; j++) {
    memcpy(g_ui_bd_in + (size_t)j * ew * 4,
           src + (size_t)(ey0 + j) * src_stride + (size_t)ex0 * 4,
           (size_t)ew * 4);
  }
  if (p[18] != 0.0) {
    for (int32_t i = 3; i < ew * eh * 4; i += 4) g_ui_bd_in[i] = 0xff;
  }
  ui_apply_fspec_raw(g_ui_bd_in, ew, eh, fs);

  uint8_t *in = g_ui_bd_in;
  uint8_t *out = g_ui_bd_out;
  memset(out, 0, (size_t)bw * bh * 4);
  double x = p[8], y = p[9], w = p[10], h = p[11], rmax = p[16];
  double rtl = p[12], rtr = p[13], rbr = p[14], rbl = p[15];
  double bix0 = x + rmax + 1.0, bix1 = x + w - rmax - 1.0;
  double biy0 = y + rmax + 1.0, biy1 = y + h - rmax - 1.0;
  int has_interior = (bix1 > bix0 && biy1 > biy0);
  int square_no_cp = (p[17] != 0.0);
  int32_t offx = cx0 - ex0, offy = cy0 - ey0;
  for (int32_t j = 0; j < bh; j++) {
    double py = (double)(cy0 + j) + 0.5;
    for (int32_t i = 0; i < bw; i++) {
      double px = (double)(cx0 + i) + 0.5;
      int in_int = has_interior && px >= bix0 && px < bix1 && py >= biy0 && py < biy1;
      int64_t so = ((int64_t)(offy + j) * ew + (offx + i)) * 4;
      int64_t dof = ((int64_t)j * bw + i) * 4;
      if (square_no_cp || in_int) {
        out[dof] = in[so]; out[dof + 1] = in[so + 1];
        out[dof + 2] = in[so + 2]; out[dof + 3] = in[so + 3];
      } else {
        double cov = ui_round_rect_cov_c(px, py, x, y, w, h, rtl, rtr, rbr, rbl);
        if (cov >= 1.0) {
          out[dof] = in[so]; out[dof + 1] = in[so + 1];
          out[dof + 2] = in[so + 2]; out[dof + 3] = in[so + 3];
        } else if (cov > 0.0) {
          out[dof]     = ui_fx_u8_round((double)(int32_t)in[so] * cov);
          out[dof + 1] = ui_fx_u8_round((double)(int32_t)in[so + 1] * cov);
          out[dof + 2] = ui_fx_u8_round((double)(int32_t)in[so + 2] * cov);
          out[dof + 3] = ui_fx_u8_round((double)(int32_t)in[so + 3] * cov);
        }
      }
    }
  }
  ui_c_blit(out, bw, bh, dst, (double)cx0, (double)cy0, (double)bw, (double)bh);
}

/* Rounded border ring fill + direct blit.
 * `p` (length 29): [0]bx, [1]by, [2]bw, [3]bh, [4]x, [5]y, [6]w, [7]h,
 * [8..11]outer corners, [12]ix, [13]iy, [14]iw, [15]ih, [16..19]inner corners,
 * [20..23]sk_x0, sk_y0, sk_x1, sk_y1, [24]has_skip, [25..27]b,g,r (0..255), [28]ca. */
void mb_ui_border_rounded_c(void *dst_h, double *p) {
  BuiRaster *dst = mb_raster_ptr(dst_h);
  if (!dst || !p) return;
  int32_t bx = (int32_t)p[0], by = (int32_t)p[1], bw = (int32_t)p[2], bh = (int32_t)p[3];
  if (bw <= 0 || bh <= 0 || (int64_t)bw * bh * 4 > 2147483647LL) return;
  if (!ui_fx_ensure_u8(&g_ui_px_tmp, &g_ui_px_tmp_cap, (size_t)bw * bh * 4)) return;
  uint8_t *buf = g_ui_px_tmp;
  memset(buf, 0, (size_t)bw * bh * 4);
  double x = p[4], y = p[5], w = p[6], h = p[7];
  double rtl = p[8], rtr = p[9], rbr = p[10], rbl = p[11];
  double ix = p[12], iy = p[13], iw = p[14], ih = p[15];
  double itl = p[16], itr = p[17], ibr = p[18], ibl = p[19];
  double sk_x0 = p[20], sk_y0 = p[21], sk_x1 = p[22], sk_y1 = p[23];
  int has_skip = (p[24] != 0.0);
  double cb = p[25], cg = p[26], cr = p[27], ca = p[28];
  for (int32_t j = 0; j < bh; j++) {
    double py = (double)(by + j) + 0.5;
    int row_in = has_skip && py >= sk_y0 && py < sk_y1;
    for (int32_t i = 0; i < bw; i++) {
      double px = (double)(bx + i) + 0.5;
      if (row_in && px >= sk_x0 && px < sk_x1) continue;
      double outer = ui_round_rect_cov_c(px, py, x, y, w, h, rtl, rtr, rbr, rbl);
      double inner_cov = (iw > 0.0 && ih > 0.0)
        ? ui_round_rect_cov_c(px, py, ix, iy, iw, ih, itl, itr, ibr, ibl) : 0.0;
      double cov = ui_fx_clamp01(outer - inner_cov);
      if (cov > 0.0) {
        double a = ui_fx_clamp01(ca * cov);
        int64_t o = ((int64_t)j * bw + i) * 4;
        buf[o]     = ui_fx_u8_round(cb * a);
        buf[o + 1] = ui_fx_u8_round(cg * a);
        buf[o + 2] = ui_fx_u8_round(cr * a);
        buf[o + 3] = ui_fx_u8_round(255.0 * a);
      }
    }
  }
  ui_c_blit(buf, bw, bh, dst, p[0], p[1], p[2], p[3]);
}

/* Multi-stop linear gradient fill via precomputed premultiplied LUT + direct
 * blit. `p` (length 17): [0]bx, [1]by, [2]bw, [3]bh, [4]x, [5]y, [6]w, [7]h,
 * [8]angle, [9..12]ix0, ix1, iy0, iy1, [13..16]corners tl,tr,br,bl. */
void mb_ui_linear_grad_c(void *dst_h, double *p, moonbit_bytes_t lut) {
  BuiRaster *dst = mb_raster_ptr(dst_h);
  if (!dst || !p || !lut) return;
  int32_t bx = (int32_t)p[0], by = (int32_t)p[1], bw = (int32_t)p[2], bh = (int32_t)p[3];
  if (bw <= 0 || bh <= 0 || (int64_t)bw * bh * 4 > 2147483647LL) return;
  if (Moonbit_array_length(lut) < 4096) return;
  if (!ui_fx_ensure_u8(&g_ui_px_tmp, &g_ui_px_tmp_cap, (size_t)bw * bh * 4)) return;
  uint8_t *buf = g_ui_px_tmp;
  memset(buf, 0, (size_t)bw * bh * 4);
  double x = p[4], y = p[5], w = p[6], h = p[7], angle = p[8];
  double ix0 = p[9], ix1 = p[10], iy0 = p[11], iy1 = p[12];
  double rtl = p[13], rtr = p[14], rbr = p[15], rbl = p[16];
  double dt_x = ui_fx_linear_t_c(angle, 1.0 / w, 0.0) - ui_fx_linear_t_c(angle, 0.0, 0.0);
  double px_first = (double)bx + 0.5;
  for (int32_t j = 0; j < bh; j++) {
    double py = (double)(by + j) + 0.5;
    double t = ui_fx_linear_t_c(angle, (px_first - x) / w - 0.5, (py - y) / h - 0.5);
    for (int32_t i = 0; i < bw; i++) {
      int64_t o = ((int64_t)j * bw + i) * 4;
      double px = (double)(bx + i) + 0.5;
      if (px >= ix0 && px < ix1 && py >= iy0 && py < iy1) {
        int32_t ti = (int32_t)(ui_fx_clamp01(t) * 1023.0 + 0.5);
        if (ti < 0) ti = 0;
        if (ti > 1023) ti = 1023;
        int32_t idx = ti * 4;
        buf[o] = lut[idx]; buf[o + 1] = lut[idx + 1];
        buf[o + 2] = lut[idx + 2]; buf[o + 3] = lut[idx + 3];
      } else {
        double cov = ui_round_rect_cov_c(px, py, x, y, w, h, rtl, rtr, rbr, rbl);
        if (cov > 0.0) {
          int32_t ti = (int32_t)(ui_fx_clamp01(t) * 1023.0 + 0.5);
          if (ti < 0) ti = 0;
          if (ti > 1023) ti = 1023;
          int32_t idx = ti * 4;
          if (cov >= 1.0) {
            buf[o] = lut[idx]; buf[o + 1] = lut[idx + 1];
            buf[o + 2] = lut[idx + 2]; buf[o + 3] = lut[idx + 3];
          } else {
            buf[o]     = ui_fx_trunc_u8((double)(int32_t)lut[idx] * cov);
            buf[o + 1] = ui_fx_trunc_u8((double)(int32_t)lut[idx + 1] * cov);
            buf[o + 2] = ui_fx_trunc_u8((double)(int32_t)lut[idx + 2] * cov);
            buf[o + 3] = ui_fx_trunc_u8((double)(int32_t)lut[idx + 3] * cov);
          }
        }
      }
      t += dt_x;
    }
  }
  ui_c_blit(buf, bw, bh, dst, p[0], p[1], p[2], p[3]);
}


#include "kit_intern.h"

/* Reads kit's active draw clip (`bk_draw.clip`, intersected with the active
 * damage rect by kit's `draw_region`) when `h` is the raster currently being
 * drawn by kit. Returns 1 and writes `(x, y, w, h)` into `out[4]`, or 0 when
 * the clip is empty or `h` is not kit's active draw raster. */
int32_t mb_ui_kit_draw_clip_c(void *h, int32_t *out) {
  BuiRaster *r = mb_raster_ptr(h);
  if (!r || !out) return 0;
  int32_t rw = (int32_t)BUI_raster_width(r);
  int32_t rh = (int32_t)BUI_raster_height(r);
  int32_t x0 = 0, y0 = 0, x1 = rw, y1 = rh;
  if (bk_draw.r == r) {
    x0 = (int32_t)bk_draw.clip[0];
    y0 = (int32_t)bk_draw.clip[1];
    x1 = (int32_t)bk_draw.clip[2];
    y1 = (int32_t)bk_draw.clip[3];
  }
  if (x0 < 0) x0 = 0;
  if (y0 < 0) y0 = 0;
  if (x1 > rw) x1 = rw;
  if (y1 > rh) y1 = rh;
  out[0] = x0;
  out[1] = y0;
  out[2] = x1 - x0;
  out[3] = y1 - y0;
  return (x1 > x0 && y1 > y0) ? 1 : 0;
}


/* Window custom-event damage staging. Inside a `WindowHost` custom event kit's
 * own hover bookkeeping (`set_hover` -> `bk_invalidate(custom)`) queues the
 * whole custom node (full window) into `ctx->dirty`, which then absorbs all of
 * `@ui`'s precise scene-diff damage rects through overlap union. While a window
 * custom event is bracketed by `mb_ui_win_dmg_begin_c` / `mb_ui_win_dmg_end_c`,
 * `@ui` damage requests are staged separately; `end` discards rects kit added
 * during the event and rebuilds `ctx->dirty` from the rects present before the
 * event plus our staged rects (or `full_dirty` when full damage was requested). */
#define UI_WIN_DMG_CAP 128
static UI_FX_TLS int g_uipd_depth = 0;
static UI_FX_TLS BKContext *g_uipd_ctx = NULL;
static UI_FX_TLS BKRect g_uipd_pre[UI_WIN_DMG_CAP];
static UI_FX_TLS int g_uipd_pre_n = 0;
static UI_FX_TLS int g_uipd_pre_full = 0;
static UI_FX_TLS BKRect g_uipd_rects[UI_WIN_DMG_CAP];
static UI_FX_TLS int g_uipd_n = 0;
static UI_FX_TLS int g_uipd_full = 0;

void mb_ui_win_dmg_begin_c(void *node_h) {
  BKNode *n = mb_node_ptr(node_h);
  if (!n) return;
  BKContext *ctx = bk_ctx(n);
  if (!ctx) return;
  if (g_uipd_depth == 0) {
    g_uipd_ctx = ctx;
    g_uipd_pre_full = ctx->full_dirty ? 1 : 0;
    int pn = ctx->ndirty;
    if (pn < 0) pn = 0;
    if (pn > UI_WIN_DMG_CAP) pn = UI_WIN_DMG_CAP;
    g_uipd_pre_n = pn;
    if (pn > 0) memcpy(g_uipd_pre, ctx->dirty, (size_t)pn * sizeof(BKRect));
    g_uipd_n = 0;
    g_uipd_full = 0;
  }
  g_uipd_depth += 1;
}

void mb_ui_win_invalidate_c(void *node_h) {
  BKNode *n = mb_node_ptr(node_h);
  if (!n) return;
  if (g_uipd_depth > 0 && bk_ctx(n) == g_uipd_ctx) {
    g_uipd_full = 1;
    return;
  }
  BK_node_invalidate(n);
}

void mb_ui_win_dmg_end_c(void *node_h) {
  (void)node_h;
  if (g_uipd_depth == 0) return;
  g_uipd_depth -= 1;
  if (g_uipd_depth > 0) return;
  BKContext *ctx = g_uipd_ctx;
  g_uipd_ctx = NULL;
  if (!ctx) return;
  bool cur_full = ctx->full_dirty;
  int want_full = (g_uipd_pre_full || g_uipd_full || cur_full) ? 1 : 0;
  ctx->ndirty = 0;
  if (!want_full) {
    for (int i = 0; i < g_uipd_pre_n; i++) bk_ctx_dirty_rect(ctx, g_uipd_pre[i]);
    for (int i = 0; i < g_uipd_n; i++) bk_ctx_dirty_rect(ctx, g_uipd_rects[i]);
  }
  if (want_full) {
    ctx->full_dirty = true;
    bk_ctx_request(ctx);
  }
}

/* Queues a pixel damage rectangle `(x, y, w, h)` on the BKContext owning
 * custom node `node_h` (same internal path as `BK_node_invalidate`, but for a
 * sub-rectangle of the node). Returns 1 when queued, 0 otherwise. Must only be
 * called outside `BK_render`'s draw pass (e.g. from event/timer callbacks). */
int32_t mb_ui_custom_dirty_rect_c(void *node_h, int32_t x, int32_t y, int32_t w, int32_t h) {
  BKNode *n = mb_node_ptr(node_h);
  if (!n || w <= 0 || h <= 0) return 0;
  BKContext *ctx = bk_ctx(n);
  if (!ctx) return 0;
  if (g_uipd_depth > 0 && ctx == g_uipd_ctx) {
    if (g_uipd_full) return 1;
    if (g_uipd_n >= UI_WIN_DMG_CAP) {
      g_uipd_full = 1;
      g_uipd_n = 0;
      return 1;
    }
    BKRect sr = {x, y, x + w, y + h};
    g_uipd_rects[g_uipd_n++] = sr;
    return 1;
  }
  BKRect r = {x, y, x + w, y + h};
  bk_ctx_dirty_rect(ctx, r);
  return 1;
}

/* Overlay damage that a custom-damage reset must keep.
 *
 * `bk_ctx_dirty_rect` merges overlapping dirty rectangles. When kit opens or
 * closes a popup it invalidates both the popup and its owner custom node; the
 * custom node's full-canvas rectangle overlaps the popup rectangle, so the two
 * merge into one rectangle covering the whole custom node. The same happens for
 * tooltips, headers and native siblings layered above the custom node. A
 * subsequent `reset_damage` would drop that merged rectangle and silently lose
 * the overlay paint (or leave the closed popup on screen).
 *
 * Re-queue the overlay regions after dropping: current popups/tooltip/header and
 * visible nodes drawn after the custom node, plus the previous frame's popup and
 * tooltip bounds so closing or moving them erases their old pixels. */
#define UI_OV_MEM_SLOTS 8
#define UI_OV_MEM_RECTS (BK_MAX_POPUPS + 2)
typedef struct UIOvMem {
  BKContext *ctx;
  int n;
  BKRect rects[UI_OV_MEM_RECTS];
} UIOvMem;
static UI_FX_TLS UIOvMem g_ov_mem[UI_OV_MEM_SLOTS];
static UI_FX_TLS int g_ov_mem_next = 0;

static BKRect ui_rect_grow(BKRect r, int m) {
  BKRect out = {r.xmin - m, r.ymin - m, r.xmax + m, r.ymax + m};
  return out;
}

static bool ui_rect_nonempty(BKRect r) {
  return r.xmax > r.xmin && r.ymax > r.ymin;
}

static bool ui_rect_intersects(BKRect a, BKRect b) {
  return a.xmin < b.xmax && a.xmax > b.xmin && a.ymin < b.ymax && a.ymax > b.ymin;
}

static int ui_popup_margin(const BKNode *n) {
  int class_m = (int)ceilf(n->cls->overhang * (float)bk_unit()) + 1;
  if (class_m < 3) class_m = 3;
  int shadow = (int)(bk_theme.menu_shadow_width * bk_scale_fac) + 6;
  return shadow > class_m ? shadow : class_m;
}

static void ui_collect_overlays(BKContext *ctx, BKRect *out, int *n) {
  int count = 0;
  for (int i = 0; i < ctx->npopups && count < UI_OV_MEM_RECTS; i++) {
    BKNode *p = ctx->popups[i];
    if (!p) continue;
    BKRect r = ui_rect_grow(bk_node_rect(p), ui_popup_margin(p));
    if (ui_rect_nonempty(r)) out[count++] = r;
  }
  if (ctx->tip_shown && count < UI_OV_MEM_RECTS) {
    BKRect r = ui_rect_grow(ctx->tip_rect, 12);
    if (ui_rect_nonempty(r)) out[count++] = r;
  }
  *n = count;
}

static void ui_redamage_after_custom(
    BKNode *n,
    BKNode *custom,
    BKRect dropped,
    bool *seen) {
  if (!n) return;
  if (n == custom) {
    *seen = true;
    return;
  }
  if (*seen && NODE_VISIBLE(n)) {
    BKRect r = bk_node_rect(n);
    if (ui_rect_nonempty(r) && ui_rect_intersects(r, dropped)) {
      BK_node_invalidate(n);
    }
  }
  for (int i = 0; i < n->nkids; i++) {
    ui_redamage_after_custom(n->kids[i], custom, dropped, seen);
  }
}

/* Drops pending dirty rectangles that fully contain custom node `node_h`.
 * Kit queues such a full-node rectangle before dispatching an event (hover,
 * grab and focus bookkeeping) or on `BK_node_invalidate`; a custom canvas that
 * computes tighter damage inside `frame` can discard that rectangle before
 * queueing its own sub-rectangles. Unrelated damage (for example native input
 * overlays stacked above the custom node) is preserved, and overlay regions
 * merged into the dropped rectangle (open or just-closed popups, tooltips) are
 * re-queued so they are not lost. Returns the number of removed rectangles.
 * Does nothing while `ctx->full_dirty` is set. Must only be called outside
 * `BK_render`'s draw pass. */
int32_t mb_ui_custom_damage_reset_c(void *node_h) {
  BKNode *n = mb_node_ptr(node_h);
  if (!n) return 0;
  BKContext *ctx = bk_ctx(n);
  if (!ctx || ctx->full_dirty) return 0;
  BKRect nr = bk_node_rect(n);
  int out = 0;
  int dropped = 0;
  BKRect dropped_union = {0, 0, 0, 0};
  for (int i = 0; i < ctx->ndirty; i++) {
    BKRect r = ctx->dirty[i];
    bool covers = r.xmin <= nr.xmin && r.ymin <= nr.ymin &&
                  r.xmax >= nr.xmax && r.ymax >= nr.ymax;
    if (covers) {
      if (dropped == 0) {
        dropped_union = r;
      } else {
        if (r.xmin < dropped_union.xmin) dropped_union.xmin = r.xmin;
        if (r.ymin < dropped_union.ymin) dropped_union.ymin = r.ymin;
        if (r.xmax > dropped_union.xmax) dropped_union.xmax = r.xmax;
        if (r.ymax > dropped_union.ymax) dropped_union.ymax = r.ymax;
      }
      dropped += 1;
    } else {
      ctx->dirty[out++] = r;
    }
  }
  ctx->ndirty = out;
  if (dropped > 0) {
    // Find this context's remembered overlay rects from the previous reset.
    int slot = -1;
    for (int i = 0; i < UI_OV_MEM_SLOTS; i++) {
      if (g_ov_mem[i].ctx == ctx) {
        slot = i;
        break;
      }
    }
    if (slot < 0) {
      slot = g_ov_mem_next % UI_OV_MEM_SLOTS;
      g_ov_mem_next += 1;
      g_ov_mem[slot].ctx = ctx;
      g_ov_mem[slot].n = 0;
    }
    // Previous overlay bounds: erase closed or moved popups/tooltips.
    for (int i = 0; i < g_ov_mem[slot].n; i++) {
      bk_ctx_dirty_rect(ctx, g_ov_mem[slot].rects[i]);
    }
    // Current overlays drawn after `root`: header, popups and tooltip.
    if (ctx->header) {
      BK_node_invalidate(ctx->header);
    }
    for (int i = 0; i < ctx->npopups; i++) {
      if (ctx->popups[i]) BK_node_invalidate(ctx->popups[i]);
    }
    if (ctx->tip_shown) {
      bk_ctx_dirty_rect(ctx, ui_rect_grow(ctx->tip_rect, 12));
    }
    // Visible nodes layered after the custom node in the root tree (native
    // input islands and other sibling widgets).
    bool seen = false;
    if (ctx->root) {
      ui_redamage_after_custom(ctx->root, n, dropped_union, &seen);
    }
    // Remember current overlay bounds for the next reset.
    ui_collect_overlays(ctx, g_ov_mem[slot].rects, &g_ov_mem[slot].n);
  }
  return dropped;
}

static UI_FX_TLS uint8_t *g_ui_comp_buf = NULL;
static UI_FX_TLS size_t g_ui_comp_cap = 0;

static inline void ui_comp_tap(
    const uint8_t *src, int32_t w, int32_t h,
    int32_t x, int32_t y, double wt, double *acc) {
  if (x >= 0 && x < w && y >= 0 && y < h) {
    size_t o = ((size_t)y * (size_t)w + (size_t)x) * 4u;
    acc[0] = acc[0] + (double)src[o] * wt;
    acc[1] = acc[1] + (double)src[o + 1] * wt;
    acc[2] = acc[2] + (double)src[o + 2] * wt;
    acc[3] = acc[3] + (double)src[o + 3] * wt;
  }
}

/* Normal-blend premultiplied layer composite through homography `hmap`.
 * `p` (length 24): [0..8] inverse a..i, [9..17] forward a..i, [18] src_is_bytes,
 * [19] has_dmg, [20..23] dmg x,y,w,h. Computes projected layer bbox intersected
 * with the target raster bounds (and `dmg` when present), bilinearly samples
 * premultiplied BGRA source and blits once via BUI_raster_image. Returns 1 when
 * handled (including an empty result rect), 0 for caller fallback. */
int32_t mb_ui_composite_normal_c(
    void *src_r_h, void *dst_h, moonbit_bytes_t src_bytes,
    int32_t sw, int32_t sh, double *p) {
  BuiRaster *dst = mb_raster_ptr(dst_h);
  if (!dst || !p || sw <= 0 || sh <= 0) return 0;
  const uint8_t *src = NULL;
  if (p[18] > 0.5) {
    if (!src_bytes || (int64_t)Moonbit_array_length(src_bytes) < (int64_t)sw * sh * 4) return 0;
    src = (const uint8_t *)src_bytes;
  } else {
    BuiRaster *sr = mb_raster_ptr(src_r_h);
    if (!sr || BUI_raster_width(sr) != sw || BUI_raster_height(sr) != sh) return 0;
    src = (const uint8_t *)BUI_raster_pixels(sr);
    if (!src) return 0;
  }
  double fa = p[9], fb = p[10], fc = p[11], fd = p[12], fe = p[13], ff = p[14];
  double fg = p[15], fh = p[16], fi = p[17];
  double xs[4] = {0.0, (double)sw, (double)sw, 0.0};
  double ys[4] = {0.0, 0.0, (double)sh, (double)sh};
  double px[4], py[4];
  for (int k = 0; k < 4; k++) {
    double w = fg * xs[k] + fh * ys[k] + fi;
    if (fabs(w) < 0.000000000001) return 1;
    px[k] = (fa * xs[k] + fb * ys[k] + fc) / w;
    py[k] = (fd * xs[k] + fe * ys[k] + ff) / w;
  }
  double w0 = fi, w1 = fg * (double)sw + fi;
  double w2 = fg * (double)sw + fh * (double)sh + fi;
  double w3 = fh * (double)sh + fi;
  if (w0 <= 0.0001 || w1 <= 0.0001 || w2 <= 0.0001 || w3 <= 0.0001) return 1;
  double minx = px[0], maxx = px[0], miny = py[0], maxy = py[0];
  for (int k = 1; k < 4; k++) {
    if (px[k] < minx) minx = px[k];
    if (px[k] > maxx) maxx = px[k];
    if (py[k] < miny) miny = py[k];
    if (py[k] > maxy) maxy = py[k];
  }
  if (minx < -1.0e9 || miny < -1.0e9 || maxx > 1.0e9 || maxy > 1.0e9) return 0;
  int32_t bx0 = (int32_t)minx; if (minx < (double)bx0) bx0 -= 1;
  int32_t by0 = (int32_t)miny; if (miny < (double)by0) by0 -= 1;
  int32_t bx1 = (int32_t)maxx; if (maxx > (double)bx1) bx1 += 1;
  int32_t by1 = (int32_t)maxy; if (maxy > (double)by1) by1 += 1;
  int32_t rw_s = BUI_raster_width(dst), rh_s = BUI_raster_height(dst);
  int32_t x0 = bx0 < 0 ? 0 : bx0;
  int32_t y0 = by0 < 0 ? 0 : by0;
  int32_t x1 = bx1 > rw_s ? rw_s : bx1;
  int32_t y1 = by1 > rh_s ? rh_s : by1;
  if (p[19] > 0.5) {
    int32_t dx0 = (int32_t)p[20], dy0 = (int32_t)p[21];
    int32_t dx1 = dx0 + (int32_t)p[22], dy1 = dy0 + (int32_t)p[23];
    if (dx0 > x0) x0 = dx0;
    if (dy0 > y0) y0 = dy0;
    if (dx1 < x1) x1 = dx1;
    if (dy1 < y1) y1 = dy1;
  }
  if (x1 <= x0 || y1 <= y0) return 1;
  int32_t dw = x1 - x0, dh = y1 - y0;
  if ((int64_t)dw * dh * 4 > 2147483647LL) return 0;
  if (!ui_fx_ensure_u8(&g_ui_comp_buf, &g_ui_comp_cap, (size_t)dw * (size_t)dh * 4u)) return 0;
  uint8_t *out = g_ui_comp_buf;
  memset(out, 0, (size_t)dw * (size_t)dh * 4u);
  double ia = p[0], ib = p[1], ic = p[2], id = p[3], ie = p[4], ifw = p[5];
  double ig = p[6], ih = p[7], ii = p[8];
  for (int32_t j = 0; j < dh; j++) {
    double gy = (double)(y0 + j) + 0.5;
    for (int32_t i = 0; i < dw; i++) {
      double gxx = (double)(x0 + i) + 0.5;
      double w = ig * gxx + ih * gy + ii;
      if (fabs(w) < 0.000000000001) continue;
      double sx = (ia * gxx + ib * gy + ic) / w;
      double sy = (id * gxx + ie * gy + ifw) / w;
      double fx = sx - 0.5, fy = sy - 0.5;
      int32_t x0s = (int32_t)fx; if (fx < (double)x0s) x0s -= 1;
      int32_t y0s = (int32_t)fy; if (fy < (double)y0s) y0s -= 1;
      double tx = fx - (double)x0s, ty = fy - (double)y0s;
      double acc[4] = {0.0, 0.0, 0.0, 0.0};
      ui_comp_tap(src, sw, sh, x0s, y0s, (1.0 - tx) * (1.0 - ty), acc);
      ui_comp_tap(src, sw, sh, x0s + 1, y0s, tx * (1.0 - ty), acc);
      ui_comp_tap(src, sw, sh, x0s, y0s + 1, (1.0 - tx) * ty, acc);
      ui_comp_tap(src, sw, sh, x0s + 1, y0s + 1, tx * ty, acc);
      size_t o = ((size_t)j * (size_t)dw + (size_t)i) * 4u;
      if (acc[3] > 0.0) {
        out[o] = ui_fx_u8_round(acc[0]);
        out[o + 1] = ui_fx_u8_round(acc[1]);
        out[o + 2] = ui_fx_u8_round(acc[2]);
        out[o + 3] = ui_fx_u8_round(acc[3]);
      }
    }
  }
  ui_c_blit(out, dw, dh, dst, (double)x0, (double)y0, (double)dw, (double)dh);
  return 1;
}


/* Copies a sub-rectangle of raw raster pixels (same row-major uint32 layout as
 * BUI_raster_pixels memcpy in mbx_raster_pixels_copy) into caller `out` without
 * allocating/copying a full-window MoonBit Bytes buffer. Returns bytes copied. */
MOONBIT_FFI_EXPORT int32_t mb_ui_crop_rgba_c(void *raster_h, int32_t sx, int32_t sy, int32_t cw, int32_t ch, moonbit_bytes_t out) {
  BuiRaster *r = mb_raster_ptr(raster_h);
  if (!r || !out || cw <= 0 || ch <= 0) return 0;
  int32_t rw = (int32_t)BUI_raster_width(r);
  int32_t rh = (int32_t)BUI_raster_height(r);
  if (rw <= 0 || rh <= 0 || sx < 0 || sy < 0 || sx + cw > rw || sy + ch > rh) return 0;
  const uint32_t *px = BUI_raster_pixels(r);
  if (!px) return 0;
  uint8_t *dst = (uint8_t *)out;
  const size_t row_bytes = (size_t)cw * 4u;
  for (int32_t row = 0; row < ch; row++) {
    memcpy(dst + (size_t)row * row_bytes, px + (size_t)(sy + row) * (size_t)rw + (size_t)sx, row_bytes);
  }
  return (int32_t)(row_bytes * (size_t)ch);
}


/* ---- GPU_backend_sink.h and custom MoonBit BuiGpuSink callbacks -------------
 *
 * Follows the HostOps callback model: C shims forward to global trampoline
 * function pointers (MoonBit `FuncRef`s registered once from manual_gpu_sink.mbt)
 * with a `uint64_t` token in `user` (`BuiGpuSink.user` is passed back verbatim by
 * upstream and never dereferenced there). Shims never dereference `user` as a
 * pointer and never read the `MbCustomSink` struct again after invoking a
 * trampoline, so replacing/uninstalling a sink from inside a callback is safe.
 *
 * Lifetime: `MbCustomSink.sink` is its first member (so `&rec->sink == rec` and
 * `user` holds only the integer token). Each custom handle's `MbBox` owns its
 * record (`owned = 1`); the box finalizer only stores `mb_handle_dead = 1` on that
 * record and never walks the list or frees memory. List pruning and `free()`
 * run only on the main thread inside custom-sink FFI entry points, and free a
 * record only when `mb_handle_dead` is set AND it is not the currently installed
 * global sink (`GPU_backend_sink_get()`). Callback closures in the MoonBit
 * registry are dropped for tokens whose C record no longer exists. */

typedef struct MbCustomSink {
  BuiGpuSink sink;
  uint64_t token;
  volatile int32_t mb_handle_dead;
  struct MbCustomSink *next;
} MbCustomSink;

static MbCustomSink *g_custom_sinks_head = NULL;

static void (*g_gs_begin_frame)(uint64_t, int32_t, int32_t);
static void (*g_gs_scissor)(uint64_t, int32_t, int32_t, int32_t, int32_t);
static void (*g_gs_triangles)(uint64_t, float *, float *, int32_t);
static void (*g_gs_lines)(uint64_t, float *, float *, int32_t);
static void (*g_gs_points)(uint64_t, float *, float *, int32_t, float);
static void (*g_gs_text)(uint64_t, float, float, uint64_t, float, float *);
static void (*g_gs_end_frame)(uint64_t);

MOONBIT_FFI_EXPORT void mb_register_gs_begin_frame(void (*f)(uint64_t, int32_t, int32_t)) { g_gs_begin_frame = f; }
MOONBIT_FFI_EXPORT void mb_register_gs_scissor(void (*f)(uint64_t, int32_t, int32_t, int32_t, int32_t)) { g_gs_scissor = f; }
MOONBIT_FFI_EXPORT void mb_register_gs_triangles(void (*f)(uint64_t, float *, float *, int32_t)) { g_gs_triangles = f; }
MOONBIT_FFI_EXPORT void mb_register_gs_lines(void (*f)(uint64_t, float *, float *, int32_t)) { g_gs_lines = f; }
MOONBIT_FFI_EXPORT void mb_register_gs_points(void (*f)(uint64_t, float *, float *, int32_t, float)) { g_gs_points = f; }
MOONBIT_FFI_EXPORT void mb_register_gs_text(void (*f)(uint64_t, float, float, uint64_t, float, float *)) { g_gs_text = f; }
MOONBIT_FFI_EXPORT void mb_register_gs_end_frame(void (*f)(uint64_t)) { g_gs_end_frame = f; }

static void shim_gs_begin_frame(void *user, int viewport_w, int viewport_h) {
  if (g_gs_begin_frame) g_gs_begin_frame((uint64_t)(uintptr_t)user, (int32_t)viewport_w, (int32_t)viewport_h);
}

static void shim_gs_scissor(void *user, int x, int y, int w, int h) {
  if (g_gs_scissor) g_gs_scissor((uint64_t)(uintptr_t)user, (int32_t)x, (int32_t)y, (int32_t)w, (int32_t)h);
}

static void c_gs_emit_2d(void (*cb)(uint64_t, float *, float *, int32_t), void *user,
                         const float (*coords)[2], const float (*colors)[4], int count) {
  if (!cb) return;
  if (count < 0 || count > 16777216) count = 0;
  float *mc = moonbit_make_float_array_raw((int32_t)(count * 2));
  float *mcol = moonbit_make_float_array_raw((int32_t)(count * 4));
  if (!mc || !mcol) return;
  if (count > 0 && coords) memcpy(mc, coords, (size_t)count * 2u * sizeof(float));
  if (count > 0 && colors) memcpy(mcol, colors, (size_t)count * 4u * sizeof(float));
  cb((uint64_t)(uintptr_t)user, mc, mcol, (int32_t)count);
}

static void shim_gs_triangles(void *user, const float (*coords)[2], const float (*colors)[4], int count) {
  c_gs_emit_2d(g_gs_triangles, user, coords, colors, count);
}

static void shim_gs_lines(void *user, const float (*coords)[2], const float (*colors)[4], int count) {
  c_gs_emit_2d(g_gs_lines, user, coords, colors, count);
}

static void shim_gs_points(void *user, const float (*coords)[2], const float (*colors)[4], int count, float size) {
  if (!g_gs_points) return;
  if (count < 0 || count > 16777216) count = 0;
  float *mc = moonbit_make_float_array_raw((int32_t)(count * 2));
  float *mcol = moonbit_make_float_array_raw((int32_t)(count * 4));
  if (!mc || !mcol) return;
  if (count > 0 && coords) memcpy(mc, coords, (size_t)count * 2u * sizeof(float));
  if (count > 0 && colors) memcpy(mcol, colors, (size_t)count * 4u * sizeof(float));
  g_gs_points((uint64_t)(uintptr_t)user, mc, mcol, (int32_t)count, size);
}

static void shim_gs_text(void *user, float x, float y, const char *text, float size, const float rgba[4]) {
  if (!g_gs_text) return;
  float *mrgba = moonbit_make_float_array_raw(4);
  if (!mrgba) return;
  if (rgba) {
    memcpy(mrgba, rgba, 4u * sizeof(float));
  } else {
    memset(mrgba, 0, 4u * sizeof(float));
    mrgba[3] = 1.0f;
  }
  g_gs_text((uint64_t)(uintptr_t)user, x, y, (uint64_t)(uintptr_t)(text ? text : ""), size, mrgba);
}

static void shim_gs_end_frame(void *user) {
  if (g_gs_end_frame) g_gs_end_frame((uint64_t)(uintptr_t)user);
}

/* Main-thread only. Never call from a GC finalizer or inside a callback. */
static void c_prune_custom_sinks(void) {
  const BuiGpuSink *installed = GPU_backend_sink_get();
  MbCustomSink **link = &g_custom_sinks_head;
  while (*link) {
    MbCustomSink *rec = *link;
    if (rec->mb_handle_dead != 0 && installed != &rec->sink) {
      *link = rec->next;
      free(rec);
    } else {
      link = &rec->next;
    }
  }
}

/* Called from the generated GpuSink MbBox finalizer: single volatile flag store
 * on this record only, never touches list links, free() or MoonBit GC APIs. */
void mbx_custom_gpusink_mark_dead(BuiGpuSink *p) {
  if (!p) return;
  MbCustomSink *rec = (MbCustomSink *)p;
  *(volatile int32_t *)&rec->mb_handle_dead = 1;
}

MOONBIT_FFI_EXPORT void *mbx_custom_gpusink_new(uint64_t token, int32_t mask) {
  c_prune_custom_sinks();
  MbCustomSink *rec = (MbCustomSink *)calloc(1, sizeof(MbCustomSink));
  if (!rec) return NULL;
  rec->token = token;
  rec->mb_handle_dead = 0;
  rec->next = g_custom_sinks_head;
  g_custom_sinks_head = rec;
  rec->sink.user = (void *)(uintptr_t)token;
  if (mask & 1) rec->sink.begin_frame = shim_gs_begin_frame;
  if (mask & 2) rec->sink.scissor = shim_gs_scissor;
  if (mask & 4) rec->sink.triangles = shim_gs_triangles;
  if (mask & 8) rec->sink.lines = shim_gs_lines;
  if (mask & 16) rec->sink.points = shim_gs_points;
  if (mask & 32) rec->sink.text = shim_gs_text;
  if (mask & 64) rec->sink.end_frame = shim_gs_end_frame;
  return mb_gpusink_box(&rec->sink, 1);
}

MOONBIT_FFI_EXPORT int32_t mbx_custom_gpusink_token_live(uint64_t token) {
  c_prune_custom_sinks();
  for (MbCustomSink *it = g_custom_sinks_head; it; it = it->next) {
    if (it->token == token) return 1;
  }
  return 0;
}

/* GPU_backend_sink.h direct entry points. Box handles travel as their MbBox*
 * address integer (`gpu_sink_handle_id`) so `GpuSink?` NULL is explicit. */
MOONBIT_FFI_EXPORT void mbx_gpu_backend_sink_set(uint64_t h_box) {
  c_prune_custom_sinks();
  BuiGpuSink *p = h_box ? mb_gpusink_ptr((void *)(uintptr_t)h_box) : NULL;
  GPU_backend_sink_set(p);
  c_prune_custom_sinks();
}

MOONBIT_FFI_EXPORT void *mbx_gpu_backend_sink_get(void) {
  c_prune_custom_sinks();
  return mb_gpusink_box((BuiGpuSink *)GPU_backend_sink_get(), 0);
}

MOONBIT_FFI_EXPORT void mbx_gpu_viewport_size_set(int32_t width, int32_t height) {
  GPU_viewport_size_set((int)width, (int)height);
}

/* Whitebox test dispatch helper: declared only in *_wbtest.mbt (never in main
 * package `.mbti` and ignored by check_coverage.py's non-test scan). */
extern void GPU_scissor(int x, int y, int width, int height);
MOONBIT_FFI_EXPORT void mbx_gpu_sink_wbtest_emit(void) {
  GPU_scissor(3, 4, 50, 60);
  const BuiGpuSink *s = GPU_backend_sink_get();
  if (!s) return;
  if (s->begin_frame) s->begin_frame(s->user, 320, 200);
  if (s->triangles) {
    const float co[3][2] = {{10.0f, 20.0f}, {30.0f, 20.0f}, {20.0f, 40.0f}};
    const float col[3][4] = {{1.0f, 0.0f, 0.0f, 1.0f}, {0.0f, 1.0f, 0.0f, 1.0f}, {0.0f, 0.0f, 1.0f, 1.0f}};
    s->triangles(s->user, co, col, 3);
  }
  if (s->lines) {
    const float co[2][2] = {{1.0f, 2.0f}, {7.0f, 8.0f}};
    const float col[2][4] = {{0.1f, 0.2f, 0.3f, 1.0f}, {0.4f, 0.5f, 0.6f, 1.0f}};
    s->lines(s->user, co, col, 2);
  }
  if (s->points) {
    const float co[4][2] = {{0.0f, 0.0f}, {1.0f, 0.0f}, {0.0f, 1.0f}, {1.0f, 1.0f}};
    const float col[4][4] = {{1.0f, 1.0f, 1.0f, 1.0f}, {0.5f, 0.5f, 0.5f, 1.0f}, {0.25f, 0.25f, 0.25f, 1.0f}, {0.0f, 0.0f, 0.0f, 1.0f}};
    s->points(s->user, co, col, 4, 5.5f);
  }
  if (s->text) {
    const float rgba[4] = {0.25f, 0.5f, 0.75f, 1.0f};
    s->text(s->user, 12.0f, 24.0f, "sink-hello", 14.0f, rgba);
  }
  if (s->end_frame) s->end_frame(s->user);
}


/* ---- External event-loop cross-thread wake/wait primitives -----------------
 * Pure C synchronization objects only (no MoonBit heap, closures or refcounts).
 * Safe to signal from foreign C threads (e.g. the core/async IO waiter thread).
 *
 * Both platforms implement the same contract:
 *   init()        -> 1 when the wake object is ready, 0 when creation failed.
 *   signal()      -> thread-safe, callable from any thread, never blocks;
 *                    pending signals coalesce into "at least one wait returns 0".
 *   wait(ms)      -> blocks until signaled or `ms` elapsed (< 0: no limit);
 *                    returns 0 (signaled and consumed), 258 (timeout) or -1.
 */

/* Shared monotonic clock in milliseconds (never wall-clock). Exported so
 * `@async_window` can charge `host.pump()` time against its poll budget. */
MOONBIT_FFI_EXPORT double mbx_loop_now_ms(void) {
  return bk_time() * 1000.0;
}

#ifdef _WIN32
static HANDLE g_mbx_loop_wake_ev = NULL;

static HANDLE mbx_loop_wake_event_handle(void) {
  HANDLE cur = (HANDLE)g_mbx_loop_wake_ev;
  if (cur != NULL) return cur;
  /* Auto-reset, initially nonsignaled, non-inheritable, unnamed, process lifetime. */
  HANDLE created = CreateEventW(NULL, FALSE, FALSE, NULL);
  if (created == NULL) return NULL;
  HANDLE prev = (HANDLE)InterlockedCompareExchangePointer(
      (PVOID volatile *)&g_mbx_loop_wake_ev, (PVOID)created, NULL);
  if (prev != NULL) {
    CloseHandle(created);
    return prev;
  }
  return created;
}
#else
/* Self-pipe wake object: `signal` writes one non-blocking byte, `wait` polls the
 * read end and drains every pending byte. A full pipe already means "wake
 * pending", so coalescing matches the Win32 auto-reset event. */
static int g_mbx_loop_wake_pipe[2] = { -1, -1 };
static pthread_once_t g_mbx_loop_wake_once = PTHREAD_ONCE_INIT;

/* Marks `fd` non-blocking (so a foreign-thread wake write can never block) and
 * close-on-exec (so child processes do not inherit the wake pipe). */
static int mbx_fd_set_nonblock_cloexec(int fd) {
  const int fl = fcntl(fd, F_GETFL, 0);
  if (fl < 0 || fcntl(fd, F_SETFL, fl | O_NONBLOCK) < 0) return -1;
  const int fdfl = fcntl(fd, F_GETFD, 0);
  if (fdfl < 0 || fcntl(fd, F_SETFD, fdfl | FD_CLOEXEC) < 0) return -1;
  return 0;
}

/* Sleeps `ms` milliseconds, resuming with the remaining time after EINTR. */
static void mbx_posix_sleep_ms(int32_t ms) {
  if (ms <= 0) return;
  struct timespec ts = {(time_t)(ms / 1000), (long)(ms % 1000) * 1000000L};
  while (nanosleep(&ts, &ts) < 0 && errno == EINTR) {
    /* `nanosleep` already stored the remaining time back into `ts`. */
  }
}

static void mbx_loop_wake_pipe_init(void) {
  int fds[2];
  if (pipe(fds) != 0) return;
  if (mbx_fd_set_nonblock_cloexec(fds[0]) != 0 ||
      mbx_fd_set_nonblock_cloexec(fds[1]) != 0) {
    const int closed_r = close(fds[0]);
    const int closed_w = close(fds[1]);
    (void)closed_r;
    (void)closed_w;
    return;
  }
  g_mbx_loop_wake_pipe[0] = fds[0];
  g_mbx_loop_wake_pipe[1] = fds[1];
}

static void mbx_loop_wake_ensure(void) {
  (void)pthread_once(&g_mbx_loop_wake_once, mbx_loop_wake_pipe_init);
}

static void mbx_loop_wake_drain(void) {
  char buf[64];
  for (;;) {
    const ssize_t n = read(g_mbx_loop_wake_pipe[0], buf, sizeof buf);
    if (n <= 0) break; /* EAGAIN: pipe drained; EINTR/error: stop retrying. */
  }
}
#endif

MOONBIT_FFI_EXPORT int32_t mbx_loop_wake_init(void) {
#ifdef _WIN32
  return mbx_loop_wake_event_handle() != NULL ? 1 : 0;
#else
  mbx_loop_wake_ensure();
  return g_mbx_loop_wake_pipe[1] >= 0 ? 1 : 0;
#endif
}

MOONBIT_FFI_EXPORT void mbx_loop_wake_signal(void) {
#ifdef _WIN32
  HANDLE ev = mbx_loop_wake_event_handle();
  if (ev != NULL) SetEvent(ev);
#else
  mbx_loop_wake_ensure();
  int fd = g_mbx_loop_wake_pipe[1];
  if (fd >= 0) {
    const char byte = 1;
    /* A failed write means the pipe is full: a wake is already pending. */
    const ssize_t written = write(fd, &byte, 1);
    (void)written;
  }
#endif
}

MOONBIT_FFI_EXPORT int32_t mbx_loop_wait(int32_t timeout_ms) {
#ifdef _WIN32
  DWORD ms = timeout_ms < 0 ? INFINITE : (DWORD)timeout_ms;
  /* QS_ALLINPUT | QS_ALLPOSTMESSAGE: 0x1CFF | 0x0100 = 0x1DFF. The dedicated
   * auto-reset event handle lives in the kernel object table, so pumping and
   * removing WM_BK_WAKE messages before waiting cannot swallow a core/async wake. */
  const DWORD wake_mask = 0x1DFFu;
  HANDLE ev = mbx_loop_wake_event_handle();
  DWORD r;
  if (ev != NULL) {
    r = MsgWaitForMultipleObjectsEx(1, &ev, ms, wake_mask, MWMO_INPUTAVAILABLE);
  } else {
    r = MsgWaitForMultipleObjectsEx(0, NULL, ms, wake_mask, MWMO_INPUTAVAILABLE);
  }
  if (r == WAIT_FAILED) {
    DWORD fallback_ms = (timeout_ms < 0 || timeout_ms > 10) ? 10u : (DWORD)timeout_ms;
    if (fallback_ms > 0) Sleep(fallback_ms);
    return -1;
  }
  return (int32_t)r;
#else
  mbx_loop_wake_ensure();
  int fd = g_mbx_loop_wake_pipe[0];
  if (fd < 0) {
    /* Wake pipe unavailable: bounded fallback sleep so callers never busy-spin. */
    int32_t fallback_ms = (timeout_ms < 0 || timeout_ms > 10) ? 10 : timeout_ms;
    mbx_posix_sleep_ms(fallback_ms);
    return -1;
  }
  /* Deadline-based so an EINTR retry never extends the caller's timeout. */
  const double deadline_ms = mbx_loop_now_ms() + (double)timeout_ms;
  for (;;) {
    int slice_ms;
    if (timeout_ms < 0) {
      slice_ms = -1;
    } else {
      const double left_ms = deadline_ms - mbx_loop_now_ms();
      slice_ms = left_ms <= 0.0 ? 0 : (int)ceil(left_ms);
    }
    struct pollfd pfd;
    pfd.fd = fd;
    pfd.events = POLLIN;
    pfd.revents = 0;
    const int r = poll(&pfd, 1, slice_ms);
    if (r < 0) {
      if (errno == EINTR) continue;
      return -1;
    }
    if (r == 0) return 258; /* WAIT_TIMEOUT parity with the Win32 path */
    if (pfd.revents & POLLIN) {
      mbx_loop_wake_drain();
      return 0;
    }
    return -1; /* POLLERR / POLLHUP / POLLNVAL */
  }
#endif
}

/* Whitebox test helpers: declared only in *_wbtest.mbt (never in main targets). */

MOONBIT_FFI_EXPORT double mbx_loop_wbtest_now_ms(void) {
  return mbx_loop_now_ms();
}

#ifdef _WIN32
static DWORD WINAPI mbx_loop_wbtest_signal_thread(void *param) {
  DWORD delay_ms = (DWORD)(uintptr_t)param;
  if (delay_ms > 0) Sleep(delay_ms);
  mbx_loop_wake_signal();
  return 0;
}
#else
static void *mbx_loop_wbtest_signal_thread(void *param) {
  int delay_ms = (int)(intptr_t)param;
  mbx_posix_sleep_ms(delay_ms);
  mbx_loop_wake_signal();
  return NULL;
}
#endif

MOONBIT_FFI_EXPORT void mbx_loop_wbtest_spawn_signal_thread(int32_t delay_ms) {
  void *arg = (void *)(intptr_t)(delay_ms < 0 ? 0 : delay_ms);
#ifdef _WIN32
  HANDLE h = CreateThread(NULL, 0, mbx_loop_wbtest_signal_thread, arg, 0, NULL);
  if (h != NULL) CloseHandle(h);
#else
  pthread_t th;
  if (pthread_create(&th, NULL, mbx_loop_wbtest_signal_thread, arg) == 0) {
    (void)pthread_detach(th);
  }
#endif
}

MOONBIT_FFI_EXPORT void mbx_loop_wbtest_reset_event(void) {
#ifdef _WIN32
  HANDLE ev = mbx_loop_wake_event_handle();
  if (ev != NULL) ResetEvent(ev);
#else
  mbx_loop_wake_ensure();
  if (g_mbx_loop_wake_pipe[0] >= 0) mbx_loop_wake_drain();
#endif
}
