/* C oracle for the `kit_gallery` example: widgets with the three geometry
 * managers (pack, grid, place) and a theme switch (dark -> light -> dark),
 * mirroring src/examples/kit_gallery/main.mbt.
 * Usage: kit_gallery <out.ppm>  (also writes <out.ppm>.light)                  */

#include "common.h"

static BKNode *mk(const char *type) {
  BKNode *n = BK_node_new(type);
  if (!n) {
    fprintf(stderr, "oracle: BK_node_new(%s) failed\n", type);
    exit(1);
  }
  return n;
}

static void add(BKNode *parent, BKNode *child) { BK_node_add(parent, child, -1); }

int main(int argc, char **argv) {
  const char *out = argc > 1 ? argv[1] : "kit_gallery.ppm";

  BKNode *root = mk("frame");
  BKNode *col = mk("column");
  BK_geom_set_manager(col, BK_GEOM_PACK);
  BK_geom_set(col, "fill", 1.0);
  BK_geom_set(col, "expand", 1.0);
  BK_geom_set(col, "padx0", 8.0);
  BK_geom_set(col, "pady0", 8.0);
  add(root, col);

  // widgets in a pack column
  BKNode *title = mk("label");
  BK_set_str(title, "text", "Kit Gallery");
  BK_geom_set_manager(title, BK_GEOM_PACK);
  BK_geom_set(title, "pady0", 4.0);
  add(col, title);

  BKNode *button = mk("button");
  BK_set_str(button, "text", "Action");
  BK_geom_set_manager(button, BK_GEOM_PACK);
  BK_geom_set(button, "fill", 1.0);
  BK_geom_set(button, "pady0", 2.0);
  add(col, button);

  BKNode *checkbox = mk("checkbox");
  BK_set_str(checkbox, "text", "Enable option");
  BK_geom_set_manager(checkbox, BK_GEOM_PACK);
  add(col, checkbox);

  BKNode *slider = mk("slider");
  BK_set_num(slider, "set_value", 0.4);
  BK_geom_set_manager(slider, BK_GEOM_PACK);
  BK_geom_set(slider, "fill", 1.0);
  add(col, slider);

  // pack row
  BKNode *row = mk("row");
  BK_geom_set_manager(row, BK_GEOM_PACK);
  BK_geom_set(row, "fill", 1.0);
  for (int i = 0; i < 3; i++) {
    BKNode *b = mk("button");
    char label[32];
    snprintf(label, sizeof(label), "Pack %d", i);
    BK_set_str(b, "text", label);
    BK_geom_set_manager(b, BK_GEOM_PACK);
    BK_geom_set(b, "expand", 1.0);
    add(row, b);
  }
  add(col, row);

  // grid of number fields
  BKNode *grid = mk("frame");
  BK_geom_set_manager(grid, BK_GEOM_GRID);
  BK_geom_set(grid, "fill", 1.0);
  for (int i = 0; i < 4; i++) {
    BKNode *n = mk("number");
    BK_set_num(n, "set_value", (double)(i + 1));
    BK_geom_set_manager(n, BK_GEOM_GRID);
    BK_geom_set(n, "row", (double)(i / 2));
    BK_geom_set(n, "column", (double)(i % 2));
    BK_geom_set(n, "sticky", 3.0);
    add(grid, n);
  }
  add(col, grid);

  // place: absolutely positioned labels
  BKNode *stage = mk("frame");
  BK_geom_set_manager(stage, BK_GEOM_PACK);
  BK_geom_set(stage, "fill", 1.0);
  BK_geom_set(stage, "expand", 1.0);
  BKNode *placed = mk("label");
  BK_set_str(placed, "text", "placed");
  BK_geom_set_manager(placed, BK_GEOM_PLACE);
  BK_geom_set(placed, "relx", 0.05);
  BK_geom_set(placed, "rely", 0.05);
  BK_geom_set(placed, "relwidth", 0.3);
  BK_geom_set(placed, "relheight", 0.2);
  add(stage, placed);
  add(col, stage);

  BKContext *ctx = BK_context_new(root);
  BuiRaster *raster = BUI_raster_create(400, 300);
  (void)BK_render(ctx, raster, 400, 300, 1);
  int dark_regions = BK_render(ctx, raster, 400, 300, 1);
  oracle_write_ppm(raster, out);

  // theme switch: light then back to dark
  const char *cur = BK_theme_name();
  char before[64];
  snprintf(before, sizeof(before), "%s", cur ? cur : "dark");
  int switched = BK_set_theme("light");
  (void)BK_render(ctx, raster, 400, 300, 1);
  {
    size_t n = strlen(out);
    char *light_path = (char *)malloc(n + 7);
    memcpy(light_path, out, n);
    memcpy(light_path + n, ".light", 7);
    oracle_write_ppm(raster, light_path);
    free(light_path);
  }
  (void)BK_set_theme(before);
  (void)BK_render(ctx, raster, 400, 300, 1);
  printf("kit_gallery: theme=%s switched=%s themes=%d regions=%d out=%s\n", before,
         switched ? "true" : "false", BK_theme_count(), dark_regions, out);

  BK_context_free(ctx);
  BK_node_free(root);
  BUI_raster_free(raster);
  oracle_sync_text();
  return 0;
}
