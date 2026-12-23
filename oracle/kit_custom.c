/* C oracle for the `kit_custom` example: a "custom" node with event / frame /
 * draw handlers driven by the same synthetic input sequence as
 * src/examples/kit_custom/main.mbt (motion, press, release, key, leave).
 * Usage: kit_custom <out.ppm>                                                  */

#include "common.h"

typedef struct {
  int state; // 0 idle, 1 pressed, 2 hover
  int clicks;
  int hover;
  int frames;
  char log[512];
  size_t log_len;
} CustomState;

static void log_append(CustomState *st, const char *s) {
  size_t n = strlen(s);
  if (st->log_len + n >= sizeof(st->log)) n = sizeof(st->log) - 1 - st->log_len;
  memcpy(st->log + st->log_len, s, n);
  st->log_len += n;
  st->log[st->log_len] = 0;
}

static void log_sep(CustomState *st) {
  if (st->log_len) log_append(st, "|");
}

/* prints an integral double the way MoonBit's Double::to_string does ("120") */
static void log_append_num(CustomState *st, float v) {
  char buf[48];
  double d = (double)v;
  if (d == (double)(long long)d) {
    snprintf(buf, sizeof(buf), "%lld", (long long)d);
  } else {
    snprintf(buf, sizeof(buf), "%g", d);
  }
  log_append(st, buf);
}

static int custom_event(void *data, BKNode *node, const BKCustomEvent *e) {
  (void)node;
  CustomState *st = (CustomState *)data;
  char buf[64];
  switch (e->type) {
    case BK_CUSTOM_PRESS:
      st->state = 1;
      st->clicks++;
      log_sep(st);
      log_append(st, "press:");
      log_append_num(st, e->x);
      log_append(st, ",");
      log_append_num(st, e->y);
      return 1;
    case BK_CUSTOM_RELEASE:
      st->state = 2;
      log_sep(st);
      log_append(st, "release");
      return 1;
    case BK_CUSTOM_MOTION:
      st->hover = 1;
      if (st->state == 0) st->state = 2;
      log_sep(st);
      log_append(st, "motion:");
      log_append_num(st, e->x);
      return 1;
    case BK_CUSTOM_LEAVE:
      st->hover = 0;
      st->state = 0;
      log_sep(st);
      log_append(st, "leave");
      return 1;
    case BK_CUSTOM_KEY:
      log_sep(st);
      log_append(st, "key:");
      log_append(st, e->text ? e->text : "");
      return 1;
    default:
      log_sep(st);
      snprintf(buf, sizeof(buf), "other:%d", e->type);
      log_append(st, buf);
      return 0;
  }
}

static void custom_frame(void *data, BKNode *node) {
  (void)node;
  CustomState *st = (CustomState *)data;
  st->frames++;
}

static void custom_draw(void *data, BKNode *node, BuiRaster *r, const int *rect) {
  (void)node;
  CustomState *st = (CustomState *)data;
  float base[4];
  if (st->state == 1) {
    oracle_rgba(base, 0.9, 0.4, 0.2, 1.0);
  } else if (st->state == 2) {
    oracle_rgba(base, 0.2, 0.75, 0.4, 1.0);
  } else {
    oracle_rgba(base, 0.25, 0.45, 0.85, 1.0);
  }
  float white[4];
  oracle_rgba(white, 1.0, 1.0, 1.0, 1.0);
  BUI_raster_fill_rect(r, 0.0f, 0.0f, (float)rect[2], (float)rect[3], base);
  BUI_raster_round_rect(r, 8.0f, 8.0f, (float)(rect[2] - 16), (float)(rect[3] - 16), 8.0f, white);
  BUI_raster_fill_rect(r, 16.0f, 16.0f, (float)(rect[2] - 32), (float)(rect[3] - 32), base);
}

int main(int argc, char **argv) {
  const char *out = argc > 1 ? argv[1] : "kit_custom.ppm";
  CustomState st;
  memset(&st, 0, sizeof(st));

  BKNode *root = BK_node_new("frame");
  BKNode *custom = BK_node_new("custom");
  BK_geom_set_manager(custom, BK_GEOM_PACK);
  BK_geom_set(custom, "fill", 1.0);
  BK_geom_set(custom, "expand", 1.0);
  BK_node_add(root, custom, -1);

  BKCustomClass cls;
  memset(&cls, 0, sizeof(cls));
  cls.event = custom_event;
  cls.frame = custom_frame;
  cls.draw = custom_draw;
  cls.free = NULL;
  cls.natural_w = 160;
  cls.natural_h = 80;
  if (!BK_custom_set(custom, &cls, &st)) {
    printf("kit_custom: attach failed\n");
    return 0;
  }

  BKContext *ctx = BK_context_new(root);
  BuiRaster *raster = BUI_raster_create(240, 140);
  (void)BK_render(ctx, raster, 240, 140, 1);
  // synthetic interaction: motion over the node, press, release, key, leave
  (void)BK_motion(ctx, 120, 70, 0);
  (void)BK_press(ctx, 120, 70, BK_BUTTON1);
  (void)BK_render(ctx, raster, 240, 140, 0);
  (void)BK_release(ctx, 120, 70, BK_BUTTON1);
  (void)BK_key(ctx, "a", "a", 0);
  (void)BK_motion(ctx, 400, 140, 0);
  (void)BK_render(ctx, raster, 240, 140, 0);
  BK_custom_request_frame(custom, 0);
  (void)BK_render(ctx, raster, 240, 140, 0);

  oracle_write_ppm(raster, out);
  printf("kit_custom: clicks=%d frames=%d log=%s out=%s\n", st.clicks, st.frames, st.log, out);

  BK_context_free(ctx);
  BK_node_free(root);
  BUI_raster_free(raster);
  oracle_sync_text();
  return 0;
}
