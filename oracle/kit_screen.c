/* C oracle for the `kit_screen` example: a "screen" with two "area"s,
 * split / dock / layout save-restore / close and BK_EV_AREA handling,
 * mirroring src/examples/kit_screen/main.mbt.
 * Usage: kit_screen <out.ppm>                                                  */

#include "common.h"

typedef struct {
  char log[256];
  size_t log_len;
} HostState;

static void host_request(void *d) { (void)d; }
static void host_set_cursor(void *d, int cursor) { (void)d; (void)cursor; }
static void host_warp(void *d, int x, int y) { (void)d; (void)x; (void)y; }
static char *host_clipboard_get(void *d) { (void)d; return NULL; }
static void host_clipboard_set(void *d, const char *text) { (void)d; (void)text; }
static void host_schedule(void *d, int ms, int timer) { (void)d; (void)ms; (void)timer; }

static void host_emit(void *d, BKNode *node, int kind, void *ref, double a, double b) {
  (void)node;
  (void)ref;
  HostState *st = (HostState *)d;
  if (kind != BK_EV_AREA) return;
  char buf[64];
  snprintf(buf, sizeof(buf), "%sarea:%d:%d", st->log_len ? "|" : "", (int)a, (int)b);
  size_t n = strlen(buf);
  if (st->log_len + n >= sizeof(st->log)) n = sizeof(st->log) - 1 - st->log_len;
  memcpy(st->log + st->log_len, buf, n);
  st->log_len += n;
  st->log[st->log_len] = 0;
}

static BKNode *area_node(const char *editor) {
  BKNode *area = BK_node_new("area");
  if (!area) {
    fprintf(stderr, "oracle: BK_node_new(area) failed\n");
    exit(1);
  }
  BK_set_str(area, "editor", editor);
  BK_geom_set_manager(area, BK_GEOM_PACK);
  BK_geom_set(area, "fill", 1.0);
  BK_geom_set(area, "expand", 1.0);
  return area;
}

int main(int argc, char **argv) {
  const char *out = argc > 1 ? argv[1] : "kit_screen.ppm";
  HostState hs;
  memset(&hs, 0, sizeof(hs));

  BKNode *root = BK_node_new("frame");
  BKNode *screen = BK_node_new("screen");
  BK_geom_set_manager(screen, BK_GEOM_PACK);
  BK_geom_set(screen, "fill", 1.0);
  BK_geom_set(screen, "expand", 1.0);
  BK_node_add(root, screen, -1);

  BKNode *left = area_node("3dview");
  BK_node_add(screen, left, -1);

  BKContext *ctx = BK_context_new(root);
  // the MoonBit Host installs every callback (missing ones are no-ops), so
  // mirror that with no-op functions and the emit hook
  BKHost host;
  memset(&host, 0, sizeof(host));
  host.data = &hs;
  host.request = host_request;
  host.set_cursor = host_set_cursor;
  host.warp = host_warp;
  host.clipboard_get = host_clipboard_get;
  host.clipboard_set = host_clipboard_set;
  host.schedule = host_schedule;
  host.emit = host_emit;
  BK_context_set_host(ctx, &host);

  BuiRaster *raster = BUI_raster_create(480, 300);
  (void)BK_render(ctx, raster, 480, 300, 1);

  // split horizontally: a new area becomes the second child
  BKNode *right = BK_area_split(left, BK_AXIS_H, 0.5f);
  if (!right) right = area_node("outliner");
  (void)BK_render(ctx, raster, 480, 300, 0);
  int after_split = BK_node_child_count(screen);
  const char *l = BK_get_str(screen, "layout");
  char *layout = strdup(l ? l : "");
  // dock the right area to the bottom of the left one, then back to the side
  int docked = BK_area_dock(right, left, BK_DOCK_BOTTOM, 0.4f);
  (void)BK_render(ctx, raster, 480, 300, 0);
  int restored = BK_set_str(screen, "layout", layout);
  (void)BK_render(ctx, raster, 480, 300, 0);
  int after_restore = BK_node_child_count(screen);
  int closed = BK_area_close(right);
  (void)BK_render(ctx, raster, 480, 300, 0);

  oracle_write_ppm(raster, out);
  printf("kit_screen: split=%d docked=%s restored=%s areas=%d closed=%s layout_len=%zu events=%s out=%s\n",
         after_split, docked ? "true" : "false", restored ? "true" : "false", after_restore,
         closed ? "true" : "false", strlen(layout), hs.log, out);

  free(layout);
  BK_context_free(ctx);
  BK_node_free(screen);
  BK_node_free(root);
  BUI_raster_free(raster);
  oracle_sync_text();
  return 0;
}
