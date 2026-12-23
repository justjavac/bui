/* C oracle for the `kit_headless` example: immediate drawing on an offscreen
 * raster (rect, rounded rect, circle, line, polygon, gradient, shadow, text,
 * immediate widget) — the same call sequence as
 * src/examples/kit_headless/main.mbt.
 * Usage: kit_headless <out.ppm>                                               */

#include "common.h"

int main(int argc, char **argv) {
  const char *out = argc > 1 ? argv[1] : "kit_headless.ppm";
  const int w = 400, h = 300;
  BuiRaster *r = BUI_raster_create(w, h);

  float white[4], red[4], green[4], blue[4], bg[4], grey[4];
  oracle_rgba(white, 0.95, 0.95, 0.95, 1.0);
  oracle_rgba(red, 0.9, 0.2, 0.2, 1.0);
  oracle_rgba(green, 0.2, 0.75, 0.3, 1.0);
  oracle_rgba(blue, 0.2, 0.4, 0.9, 1.0);
  oracle_rgba(bg, 0.11, 0.11, 0.11, 1.0);
  oracle_rgba(grey, 0.25, 0.25, 0.25, 1.0);

  // background
  BUI_raster_fill_rect(r, 0.0f, 0.0f, (float)w, (float)h, bg);
  // rectangle
  BUI_raster_fill_rect(r, 10.0f, 10.0f, 80.0f, 50.0f, red);
  // rounded rectangle with an outline
  BUI_raster_round_rect(r, 110.0f, 10.0f, 90.0f, 50.0f, 10.0f, green);
  BUI_raster_frame_rect(r, 110.0f, 10.0f, 90.0f, 50.0f, 2.0f, white);
  // circle and ring
  BUI_raster_circle(r, 250.0f, 40.0f, 25.0f, 0.0f, blue);
  BUI_raster_circle(r, 310.0f, 40.0f, 20.0f, 3.0f, white);
  // lines and polygon
  BUI_raster_line(r, 10.0f, 90.0f, 150.0f, 140.0f, 3.0f, white);
  {
    static const float pts[3][2] = {{170.0f, 140.0f}, {210.0f, 90.0f}, {250.0f, 140.0f}};
    BUI_raster_polygon(r, pts, 3, green);
  }
  // gradient: red (tl), green (tr), blue (br), white (bl)
  BUI_raster_gradient(r, 270.0f, 90.0f, 110.0f, 50.0f, red, green, blue, white);
  // soft shadow around a rounded box
  BUI_raster_shadow(r, 30.0f, 180.0f, 100.0f, 60.0f, 8.0f, 12.0f, 0.6f);
  BUI_raster_round_rect(r, 30.0f, 180.0f, 100.0f, 60.0f, 8.0f, grey);
  // text (baseline at y)
  {
    static const char msg[] = "Hello, BUI";
    BUI_raster_text(r, 160.0f, 215.0f, msg, (int)(sizeof(msg) - 1), 20.0f, white);
  }
  // an immediate kit widget (WIDGET_LABEL) with the same defaults as
  // WidgetDraw::new(...).with_text("Widget").with_color(white)
  {
    BKWidgetDraw d;
    memset(&d, 0, sizeof(d));
    d.kind = BK_WIDGET_LABEL;
    d.state = 0;
    d.corners = 15; // BK_CORNERS_ALL
    d.align = -1;
    d.rect[0] = 160.0f;
    d.rect[1] = 235.0f;
    d.rect[2] = 140.0f;
    d.rect[3] = 28.0f;
    d.color[0] = white[0];
    d.color[1] = white[1];
    d.color[2] = white[2];
    d.color[3] = white[3];
    d.text = "Widget";
    d.text2 = "";
    BK_draw_widget(r, &d);
  }

  long lit = oracle_lit_bytes(r);
  oracle_write_ppm(r, out);
  printf("kit_headless: %dx%d lit_bytes=%ld out=%s\n", w, h, lit, out);

  BUI_raster_free(r);
  oracle_sync_text();
  return 0;
}
