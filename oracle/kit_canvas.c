/* C oracle for the `kit_canvas` example: a display-list "canvas" node with
 * rect / round-rect / text / image / shadow / effect-fallback items, edited
 * with set / add / put / delete / truncate / raise — mirroring
 * src/examples/kit_canvas/main.mbt.
 * Usage: kit_canvas <out.ppm>                                                  */

#include "common.h"

/* premultiplied 0xAARRGGBB pixels stored little-endian: B, G, R, A — the same
 * bytes as solid_pixels() in the MoonBit example. */
static void solid_pixels(unsigned char *dst, int w, int h, int r, int g, int b, int a) {
  for (int i = 0; i < w * h * 4; i++) {
    int v = 0;
    switch (i % 4) {
      case 0: v = b; break;
      case 1: v = g; break;
      case 2: v = r; break;
      default: v = a; break;
    }
    int out = (i % 4 == 3) ? a : (v * a / 255);
    if (out < 0) out = 0;
    if (out > 255) out = 255;
    dst[i] = (unsigned char)out;
  }
}

static void set_rgba(float c[4], double r, double g, double b, double a) {
  c[0] = (float)r;
  c[1] = (float)g;
  c[2] = (float)b;
  c[3] = (float)a;
}

int main(int argc, char **argv) {
  const char *out = argc > 1 ? argv[1] : "kit_canvas.ppm";

  BKNode *root = BK_node_new("frame");
  BKNode *canvas = BK_node_new("canvas");
  BK_geom_set_manager(canvas, BK_GEOM_PACK);
  BK_geom_set(canvas, "fill", 1.0);
  BK_geom_set(canvas, "expand", 1.0);
  BK_node_add(root, canvas, -1);

  static const float bg_coords[4] = {0.0f, 0.0f, 320.0f, 200.0f};
  BKCanvasItem bg;
  memset(&bg, 0, sizeof(bg));
  bg.id = 1;
  bg.type = BK_ITEM_RECT;
  bg.coords = bg_coords;
  bg.ncoords = 4;
  set_rgba(bg.fill, 0.12, 0.12, 0.14, 1.0);

  static const float box_coords[4] = {20.0f, 20.0f, 140.0f, 80.0f};
  BKCanvasItem box;
  memset(&box, 0, sizeof(box));
  box.id = 2;
  box.type = BK_ITEM_ROUNDRECT;
  box.coords = box_coords;
  box.ncoords = 4;
  box.radius = 10.0f;
  set_rgba(box.fill, 0.2, 0.45, 0.85, 1.0);

  static const float title_coords[2] = {30.0f, 110.0f};
  BKCanvasItem title;
  memset(&title, 0, sizeof(title));
  title.id = 3;
  title.type = BK_ITEM_TEXT;
  title.coords = title_coords;
  title.ncoords = 2;
  title.text = "Canvas";
  set_rgba(title.fill, 0.95, 0.95, 0.95, 1.0);

  static unsigned char img_px[4 * 4 * 4];
  solid_pixels(img_px, 4, 4, 240, 80, 40, 255);
  static const float img_coords[4] = {160.0f, 20.0f, 224.0f, 84.0f};
  BKCanvasItem img;
  memset(&img, 0, sizeof(img));
  img.id = 4;
  img.type = BK_ITEM_IMAGE;
  img.coords = img_coords;
  img.ncoords = 4;
  img.rgba = img_px;
  img.iw = 4;
  img.ih = 4;
  img.fit = 0; // Fit::Fill

  static const float shadow_coords[8] = {
      24.0f,  124.0f, 144.0f, 174.0f, // shadow box (offset and spread applied)
      20.0f,  120.0f, 140.0f, 170.0f, // casting box
  };
  BKCanvasItem shadow;
  memset(&shadow, 0, sizeof(shadow));
  shadow.id = 5;
  shadow.type = BK_ITEM_SHADOW;
  shadow.coords = shadow_coords;
  shadow.ncoords = 8;
  shadow.radius = 8.0f; // shadow box corner radius
  shadow.size = 8.0f;   // casting box corner radius
  shadow.width = 6.0f;  // blur sigma
  set_rgba(shadow.fill, 0.0, 0.0, 0.0, 0.6);

  static const float card_coords[4] = {20.0f, 120.0f, 140.0f, 170.0f};
  BKCanvasItem card;
  memset(&card, 0, sizeof(card));
  card.id = 6;
  card.type = BK_ITEM_ROUNDRECT;
  card.coords = card_coords;
  card.ncoords = 4;
  card.radius = 8.0f;
  set_rgba(card.fill, 0.28, 0.28, 0.3, 1.0);

  static unsigned char fx_px[4 * 4 * 4];
  solid_pixels(fx_px, 4, 4, 40, 200, 120, 255);
  static const float fx_coords[4] = {240.0f, 110.0f, 300.0f, 170.0f};
  BKCanvasItem effect;
  memset(&effect, 0, sizeof(effect));
  effect.id = 7;
  effect.type = BK_ITEM_EFFECT;
  effect.coords = fx_coords;
  effect.ncoords = 4;
  effect.effect = 0;
  effect.rgba = fx_px; // software-raster fallback
  effect.iw = 4;
  effect.ih = 4;
  effect.fit = 0;

  BK_canvas_set_item(canvas, &bg);
  BK_canvas_set_item(canvas, &box);
  BK_canvas_set_item(canvas, &title);
  BK_canvas_add_item(canvas, &img);
  BK_canvas_add_item(canvas, &shadow);
  BK_canvas_add_item(canvas, &card);
  BK_canvas_add_item(canvas, &effect);
  int after_build = BK_canvas_count(canvas);

  // replace the text item in place, drop the card, rebuild one item via put
  BKCanvasItem title2;
  memset(&title2, 0, sizeof(title2));
  title2.id = 3;
  title2.type = BK_ITEM_TEXT;
  title2.coords = title_coords;
  title2.ncoords = 2;
  title2.text = "Canvas!";
  set_rgba(title2.fill, 1.0, 0.9, 0.4, 1.0);
  BK_canvas_set_item(canvas, &title2);
  BK_canvas_delete(canvas, 6);

  static const float patch_coords[4] = {250.0f, 20.0f, 290.0f, 60.0f};
  BKCanvasItem patch;
  memset(&patch, 0, sizeof(patch));
  patch.id = 10;
  patch.type = BK_ITEM_RECT;
  patch.coords = patch_coords;
  patch.ncoords = 4;
  set_rgba(patch.fill, 0.9, 0.9, 0.2, 1.0);
  BK_canvas_put_item(canvas, 4, &patch);
  BK_canvas_truncate(canvas, 6);
  BK_canvas_raise(canvas, 1, 0);
  int after_edit = BK_canvas_count(canvas);

  BKContext *ctx = BK_context_new(root);
  BuiRaster *raster = BUI_raster_create(320, 200);
  int regions = BK_render(ctx, raster, 320, 200, 1);
  long lit = oracle_lit_bytes(raster);
  oracle_write_ppm(raster, out);

  printf("kit_canvas: items=%d->%d regions=%d lit_bytes=%ld out=%s\n", after_build, after_edit,
         regions, lit, out);

  BK_context_free(ctx);
  BK_node_free(root);
  BUI_raster_free(raster);
  oracle_sync_text();
  return 0;
}
