#include <moonbit.h>
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>

/* Minimal UTF-16 (MoonBit String) -> UTF-8 for file paths. */
static char *ex_utf8(moonbit_string_t s) {
  int32_t n = Moonbit_array_length(s);
  char *buf = (char *)malloc((size_t)n * 4 + 8);
  if (!buf) return NULL;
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
  return buf;
}

/* Writes `data` to `path`; returns 0 on success. */
MOONBIT_FFI_EXPORT int32_t mb_ex_write_file(moonbit_string_t path, moonbit_bytes_t data, int32_t len) {
  if (!path || !data || len < 0) return -1;
  char *p = ex_utf8(path);
  if (!p) return -1;
  FILE *f = fopen(p, "wb");
  free(p);
  if (!f) return -1;
  size_t w = len > 0 ? fwrite(data, 1, (size_t)len, f) : 0;
  fclose(f);
  return w == (size_t)len ? 0 : -1;
}
