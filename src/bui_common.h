#pragma once
/* Shared helpers for the generated and hand-written BUI C wrappers.
 *
 * Every wrapper in this package normalizes the ABI to what MoonBit native
 * passes across `extern "c"`:
 *   Int       <-> int32_t            Float  <-> float
 *   Double    <-> double             UInt64 <-> uint64_t
 *   String    <-> moonbit_string_t (UTF-16, converted to/from UTF-8 here)
 *   Bytes     <-> uint8_t * (moonbit_bytes_t, length via Moonbit_array_length)
 *   FixedArray[Float|Int|Double|UInt64] <-> element pointer
 *   FixedArray[String] <-> moonbit_string_t * (elements are string pointers)
 *   T (opaque) <-> void * pointing at a MbBox / Mb<Struct> external object
 */
#include <moonbit.h>
#include <stdint.h>
#include <stddef.h>
#include <stdlib.h>
#include <string.h>

#include "GPU_raster.h"
#include "BUI_anim.h"
#include "BUI_kit.h"
#include "bui_c_api.h"

/* ---- boxes ---------------------------------------------------------------- */

typedef struct {
  uint32_t magic;
  void *ptr;
  int32_t owned;
} MbBox;

#define MB_BOX_MAGIC 0x4D420000u

static void mb_noop_finalize(void *self) { (void)self; }

/* ---- host reference records (defined in wrapper_manual.c) ------------------
 * BUI calls `bk_release(node->bref)` when a node is freed (including children
 * freed by an ancestor) and `bk_release(item->ref)` when a tree item loses a
 * hold; the records installed here use those hooks to invalidate the MoonBit
 * box that owned the object, so a stale finalizer can never double free. */
static void *mbx_node_box_owned(BKNode *p);
static void *mbx_treeitem_box_owned(BKTreeItem *p);
static void mbx_treeitem_drop_box(BKTreeItem *p);

/* Non-static helpers defined in wrapper_manual.c, also called from wrapper_gen.c. */
void mbx_free_owned_cstrs(char **slots, int n);
void mbx_node_free_raw(BKNode *p);
void mbx_treeitem_track_box(MbBox *b, BKTreeItem *p);
void mbx_treeitem_untrack_box(MbBox *b);

/* ---- UTF-16 (MoonBit String) <-> UTF-8 ----------------------------------- */

static char *mb_utf16_to_utf8_len(moonbit_string_t s, int32_t *out_len) {
  int32_t n = Moonbit_array_length(s);
  char *buf = (char *)malloc((size_t)n * 4 + 8);
  if (!buf) {
    if (out_len) *out_len = 0;
    return NULL;
  }
  int32_t k = 0;
  for (int32_t i = 0; i < n; i++) {
    uint32_t c = s[i];
    if (c >= 0xD800 && c <= 0xDBFF && i + 1 < n && s[i + 1] >= 0xDC00 && s[i + 1] <= 0xDFFF) {
      c = 0x10000 + ((c - 0xD800) << 10) + (s[i + 1] - 0xDC00);
      i++;
    }
    if (c < 0x80) {
      buf[k++] = (char)c;
    } else if (c < 0x800) {
      buf[k++] = (char)(0xC0 | (c >> 6));
      buf[k++] = (char)(0x80 | (c & 0x3F));
    } else if (c < 0x10000) {
      buf[k++] = (char)(0xE0 | (c >> 12));
      buf[k++] = (char)(0x80 | ((c >> 6) & 0x3F));
      buf[k++] = (char)(0x80 | (c & 0x3F));
    } else {
      buf[k++] = (char)(0xF0 | (c >> 18));
      buf[k++] = (char)(0x80 | ((c >> 12) & 0x3F));
      buf[k++] = (char)(0x80 | ((c >> 6) & 0x3F));
      buf[k++] = (char)(0x80 | (c & 0x3F));
    }
  }
  buf[k] = 0;
  if (out_len) *out_len = k;
  return buf;
}

static char *mb_str_dup(moonbit_string_t s) {
  return mb_utf16_to_utf8_len(s, NULL);
}

static moonbit_string_t mb_utf8_to_utf16(const char *u, int32_t len) {
  int32_t units = 0;
  for (int32_t i = 0; i < len;) {
    uint32_t c = (unsigned char)u[i];
    int adv = 1;
    if (c < 0x80) {
      adv = 1;
    } else if ((c & 0xE0) == 0xC0 && i + 1 < len) {
      c = ((c & 0x1F) << 6) | ((unsigned char)u[i + 1] & 0x3F);
      adv = 2;
    } else if ((c & 0xF0) == 0xE0 && i + 2 < len) {
      c = ((c & 0x0F) << 12) | (((unsigned char)u[i + 1] & 0x3F) << 6) |
          ((unsigned char)u[i + 2] & 0x3F);
      adv = 3;
    } else if ((c & 0xF8) == 0xF0 && i + 3 < len) {
      c = ((c & 0x07) << 18) | (((unsigned char)u[i + 1] & 0x3F) << 12) |
          (((unsigned char)u[i + 2] & 0x3F) << 6) | ((unsigned char)u[i + 3] & 0x3F);
      adv = 4;
    }
    units += (c >= 0x10000) ? 2 : 1;
    i += adv;
  }
  moonbit_string_t out = moonbit_make_string(units, 0);
  int32_t k = 0;
  for (int32_t i = 0; i < len;) {
    uint32_t c = (unsigned char)u[i];
    int adv = 1;
    if (c < 0x80) {
      adv = 1;
    } else if ((c & 0xE0) == 0xC0 && i + 1 < len) {
      c = ((c & 0x1F) << 6) | ((unsigned char)u[i + 1] & 0x3F);
      adv = 2;
    } else if ((c & 0xF0) == 0xE0 && i + 2 < len) {
      c = ((c & 0x0F) << 12) | (((unsigned char)u[i + 1] & 0x3F) << 6) |
          ((unsigned char)u[i + 2] & 0x3F);
      adv = 3;
    } else if ((c & 0xF8) == 0xF0 && i + 3 < len) {
      c = ((c & 0x07) << 18) | (((unsigned char)u[i + 1] & 0x3F) << 12) |
          (((unsigned char)u[i + 2] & 0x3F) << 6) | ((unsigned char)u[i + 3] & 0x3F);
      adv = 4;
    }
    if (c >= 0x10000) {
      c -= 0x10000;
      out[k++] = (uint16_t)(0xD800 + (c >> 10));
      out[k++] = (uint16_t)(0xDC00 + (c & 0x3FF));
    } else {
      out[k++] = (uint16_t)c;
    }
    i += adv;
  }
  return out;
}

static moonbit_string_t mb_cstr_to_string_nullable(const char *u) {
  if (!u) return mb_utf8_to_utf16("", 0);
  return mb_utf8_to_utf16(u, (int32_t)strlen(u));
}

/* Converts `n` MoonBit strings to a NULL-terminated array of UTF-8 copies.
 * Returns NULL when n is out of range for the array. */
static char **mb_cstrs_dup(moonbit_string_t *vals, int32_t n) {
  if (n < 0 || n > Moonbit_array_length(vals)) return NULL;
  char **out = (char **)calloc((size_t)n + 1, sizeof(char *));
  if (!out) return NULL;
  for (int32_t i = 0; i < n; i++) {
    out[i] = mb_str_dup(vals[i]);
  }
  out[n] = NULL;
  return out;
}

static void mb_cstrs_free(char **cstrs, int32_t n) {
  if (!cstrs) return;
  for (int32_t i = 0; i < n; i++) free(cstrs[i]);
  free(cstrs);
}

/* ---- generic entry points used from MoonBit through externs --------------- */

MOONBIT_FFI_EXPORT int32_t mb_handle_is_null(void *h) { return h == NULL ? 1 : 0; }

MOONBIT_FFI_EXPORT int32_t mb_cstr_is_null(const void *p) { return p == NULL ? 1 : 0; }

MOONBIT_FFI_EXPORT moonbit_string_t mb_cstr_to_string(const void *p) {
  return mb_cstr_to_string_nullable((const char *)p);
}

/* Copies a malloc'd C string into a MoonBit string and frees the original. */
MOONBIT_FFI_EXPORT moonbit_string_t mb_cstr_take_to_string(void *p) {
  moonbit_string_t s = mb_cstr_to_string_nullable((const char *)p);
  free(p);
  return s;
}

/* Builds a NULL-terminated C array from a FixedArray[String]; returns NULL on
 * a bad count. The caller frees it with mb_cstrs_free(arr, n). */
MOONBIT_FFI_EXPORT void *mb_cstrs_from(moonbit_string_t *vals, int32_t n) {
  return (void *)mb_cstrs_dup(vals, n);
}

MOONBIT_FFI_EXPORT void mb_cstrs_release(void *arr, int32_t n) {
  mb_cstrs_free((char **)arr, n);
}

/* A stable identifier for a MoonBit handle (the address of its external box).
 * Used as the token stored in C callback `data` fields so the MoonBit side
 * can look the handlers up again. */
MOONBIT_FFI_EXPORT uint64_t mb_handle_id(void *h) { return (uint64_t)(uintptr_t)h; }

/* 1 when the handle box owns its C object (its free function will release it). */
MOONBIT_FFI_EXPORT int32_t mb_handle_owned(void *h) {
  MbBox *b = (MbBox *)h;
  return (b && b->owned && b->ptr) ? 1 : 0;
}
