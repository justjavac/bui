/* Reference oracle for the kit_hello example: the same node tree, host,
 * render and PPM encoding as src/examples/kit_hello/main.mbt, written in plain
 * C against the kit.
 * Usage: kit_hello <out.ppm>                                                   */

#include "common.h"

static void host_request(void *d) { (void)d; }
static void host_set_cursor(void *d, int cursor) { (void)d; (void)cursor; }
static void host_warp(void *d, int x, int y) { (void)d; (void)x; (void)y; }
static char *host_clipboard_get(void *d) { (void)d; return NULL; }
static void host_clipboard_set(void *d, const char *text) { (void)d; (void)text; }
static void host_schedule(void *d, int ms, int timer) { (void)d; (void)ms; (void)timer; }
static void host_emit(void *d, BKNode *node, int kind, void *ref, double a, double b) {
  (void)d;
  (void)node;
  (void)kind;
  (void)ref;
  (void)a;
  (void)b;
}

int main(int argc, char **argv) {
  const char *out = argc > 1 ? argv[1] : "kit_hello.ppm";
  BKNode *root = BK_node_new("frame");
  BKNode *slider = BK_node_new("slider");
  BK_geom_set_manager(slider, BK_GEOM_PACK);
  BK_geom_set(slider, "fill", 1.0);
  BK_geom_set(slider, "expand", 1.0);
  BK_set_num(slider, "value", 0.35);
  BKNode *button = BK_node_new("button");
  BK_set_str(button, "text", "Apply");
  BK_geom_set_manager(button, BK_GEOM_PACK);
  BK_geom_set(button, "pady0", 4.0);
  BK_node_add(root, slider, -1);
  BK_node_add(root, button, -1);
  BKContext *ctx = BK_context_new(root);
  // the MoonBit example installs a host (its emit handler prints events; none
  // happen in the default headless run). Mirror that with no-op callbacks.
  BKHost host;
  memset(&host, 0, sizeof(host));
  host.data = NULL;
  host.request = host_request;
  host.set_cursor = host_set_cursor;
  host.warp = host_warp;
  host.clipboard_get = host_clipboard_get;
  host.clipboard_set = host_clipboard_set;
  host.schedule = host_schedule;
  host.emit = host_emit;
  BK_context_set_host(ctx, &host);
  BuiRaster *raster = BUI_raster_create(320, 120);
  int regions = BK_render(ctx, raster, 320, 120, 1);
  oracle_write_ppm(raster, out);
  printf("kit_hello: version=%s theme=%s regions=%d events=0 out=%s\n", BK_version_string(),
         BK_theme_name(), regions, out);
  BK_context_free(ctx);
  BK_node_free(root);
  BUI_raster_free(raster);
  oracle_sync_text();
  return 0;
}
