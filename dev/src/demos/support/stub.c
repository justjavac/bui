#ifndef _WIN32
#ifndef _POSIX_C_SOURCE
#define _POSIX_C_SOURCE 200809L
#endif
#include <time.h>
#endif

#include <moonbit.h>
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <errno.h>
#ifdef _WIN32
#include <windows.h>
#include <direct.h>
#include <sys/stat.h>
#else
#include <sys/stat.h>
#include <sys/types.h>
#endif

/* Minimal UTF-16 (MoonBit String) -> UTF-8 for file paths. */
static char *sup_utf8(moonbit_string_t s) {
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
MOONBIT_FFI_EXPORT int32_t mb_sup_write_file(moonbit_string_t path, moonbit_bytes_t data, int32_t len) {
  if (!path || !data || len < 0) return -1;
  char *p = sup_utf8(path);
  if (!p) return -1;
  FILE *f = fopen(p, "wb");
  free(p);
  if (!f) return -1;
  size_t w = len > 0 ? fwrite(data, 1, (size_t)len, f) : 0;
  fclose(f);
  return w == (size_t)len ? 0 : -1;
}

/* Creates `path` and every missing parent directory; returns 0 when the
   directory exists afterwards. */
MOONBIT_FFI_EXPORT int32_t mb_sup_mkdirs(moonbit_string_t path) {
  if (!path) return -1;
  char *p = sup_utf8(path);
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
      /* skip a bare drive prefix such as "D:" */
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

/* Whether `path` exists as a readable file. */
MOONBIT_FFI_EXPORT int32_t mb_sup_exists(moonbit_string_t path) {
  if (!path) return 0;
  char *p = sup_utf8(path);
  if (!p) return 0;
  FILE *f = fopen(p, "rb");
  free(p);
  if (!f) return 0;
  fclose(f);
  return 1;
}

MOONBIT_FFI_EXPORT int32_t mb_sup_wall_ms(void) {
#ifdef _WIN32
  return (int32_t)(GetTickCount64() & 0x7fffffff);
#else
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (int32_t)(((int64_t)ts.tv_sec * 1000 + ts.tv_nsec / 1000000) & 0x7fffffff);
#endif
}
