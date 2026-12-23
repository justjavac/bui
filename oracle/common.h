/* Shared helpers for the C oracle programs.
 *
 * Every oracle renders or dumps the same inputs as the matching MoonBit
 * example under `src/examples/` and writes the same PPM / stdout summary, so
 * `scripts/check_oracle.py` can compare the two implementations byte for byte.
 *
 * Oracles link the same kit libraries as the MoonBit build and use no Rust. */

#ifndef BUI_ORACLE_COMMON_H
#define BUI_ORACLE_COMMON_H

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "BUI_kit.h"
#include "GPU_raster.h"

/* The dark-theme background the MoonBit `support.raster_ppm` composites over. */
#define ORACLE_BG 29

static void oracle_rgba(float out[4], double r, double g, double b, double a) {
  out[0] = (float)r;
  out[1] = (float)g;
  out[2] = (float)b;
  out[3] = (float)a;
}

/* Binary PPM (P6) of a premultiplied 0xAARRGGBB raster, same bytes as
 * `support.raster_ppm` in src/examples/support/support.mbt. */
static void oracle_write_ppm(BuiRaster *r, const char *path) {
  int w = BUI_raster_width(r), h = BUI_raster_height(r);
  const uint32_t *px = BUI_raster_pixels(r);
  FILE *f = fopen(path, "wb");
  if (!f) {
    fprintf(stderr, "oracle: cannot write %s\n", path);
    return;
  }
  fprintf(f, "P6\n%d %d\n255\n", w, h);
  for (int i = 0; i < w * h; i++) {
    uint32_t v = px ? px[i] : 0;
    int b = (int)(v & 0xff), g = (int)((v >> 8) & 0xff), rr = (int)((v >> 16) & 0xff),
        a = (int)((v >> 24) & 0xff);
    int inv = 255 - a;
    unsigned char rgb[3];
    int rv = rr + ORACLE_BG * inv / 255;
    int gv = g + ORACLE_BG * inv / 255;
    int bv = b + ORACLE_BG * inv / 255;
    rgb[0] = (unsigned char)(rv > 255 ? 255 : rv);
    rgb[1] = (unsigned char)(gv > 255 ? 255 : gv);
    rgb[2] = (unsigned char)(bv > 255 ? 255 : bv);
    fwrite(rgb, 1, 3, f);
  }
  fclose(f);
}

/* Non-zero byte count over the raster pixels (w * h * 4 bytes), matching the
 * `lit_bytes` the MoonBit examples print. */
static long oracle_lit_bytes(BuiRaster *r) {
  int w = BUI_raster_width(r), h = BUI_raster_height(r);
  const uint32_t *px = BUI_raster_pixels(r);
  if (!px) return 0;
  const unsigned char *b = (const unsigned char *)(const void *)px;
  long total = (long)w * (long)h * 4L;
  long lit = 0;
  for (long i = 0; i < total; i++) {
    if (b[i] != 0) lit++;
  }
  return lit;
}

/* Wait for the kit's background font-index thread before the process exits
 * (a short-lived process can otherwise race the thread during CRT teardown). */
static void oracle_sync_text(void) {
  float a = 0, d = 0, g = 0;
  (void)BUI_text_vmetrics("__bui_sync__", 0, &a, &d, &g);
}

#endif /* BUI_ORACLE_COMMON_H */
