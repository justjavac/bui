/* Copyright 2026 The BUI Authors. SPDX-License-Identifier: GPL-2.0-or-later
 *
 * Appendix concatenated to the build-time patched copy of upstream
 * gpu/intern/gpu_raster.c (see scripts/build_kit.py). It lets the optional
 * justjavac/bui/font_inter package plug the original Inter variable font into
 * the same generic-family lookup path that upstream's embedded face_inter()
 * uses. Core bui_gpu stays free of the 874 KB font array; before the optional
 * package registers data, generic sans lookup behaves as plain BUI_NO_INTER
 * (system fallback fonts). */

static int g_optional_inter_face[2] = {-1, -1};
static const void *g_optional_inter_data = NULL;
static int g_optional_inter_len = 0;

/* Mirror upstream face_inter(): bold bit selects the wght 700 face; FreeType
 * reports the real bold style while stb_truetype synthesizes bold. Italic is
 * always synthesized by the text renderer. */
static int bui_optional_inter_lookup(int bold, int style, int *r_have)
{
  const int idx = bold ? 1 : 0;
  const int f = g_optional_inter_face[idx];
  if (f < 0 || f >= g_face_count) {
    return -1;
  }
  if (r_have) {
#if TEXT_FT
    *r_have = g_faces[f].ft ? (style & BUI_FONT_BOLD) : 0;
#else
    (void)style;
    *r_have = 0;
#endif
  }
  return f;
}

static const void *bui_optional_inter_default_font(int *r_len)
{
  if (r_len) {
    *r_len = g_optional_inter_data ? g_optional_inter_len : 0;
  }
  return g_optional_inter_data;
}

/* Called by justjavac/bui/font_inter with the original Inter variable font.
 * Keeps the caller's data alive as the default-font handle and makes two
 * private copies for the regular/bold FreeType faces (same memory model as
 * BUI_text_add_font). Returns 1 on success, 0 on failure; idempotent. */
int BUI_text_register_optional_inter_font(const void *data, int len)
{
  if (!data || len <= 0) {
    return 0;
  }
  if (g_optional_inter_face[0] >= 0 && g_optional_inter_face[1] >= 0) {
    return 1;
  }
  if (g_face_count + 2 > MAX_FACES - FACES_KEPT) {
    return 0;
  }
  unsigned char *regular = (unsigned char *)malloc((size_t)len);
  unsigned char *bold = (unsigned char *)malloc((size_t)len);
  if (!regular || !bold) {
    free(regular);
    free(bold);
    return 0;
  }
  memcpy(regular, data, (size_t)len);
  memcpy(bold, data, (size_t)len);
  Face *f0 = &g_faces[g_face_count];
  memset(f0, 0, sizeof(*f0));
  if (!face_init(f0, regular, len, 0)) {
    free(regular);
    free(bold);
    return 0;
  }
  Face *f1 = &g_faces[g_face_count + 1];
  memset(f1, 0, sizeof(*f1));
  if (!face_init(f1, bold, len, 0)) {
    free(regular);
    free(bold);
    return 0;
  }
#if TEXT_FT
  f0->wght = 400.0f;
  f1->wght = 700.0f;
#endif
  strcpy(f0->key, "embed:inter");
  strcpy(f1->key, "embed:inter-bold");
  g_optional_inter_face[0] = g_face_count++;
  g_optional_inter_face[1] = g_face_count++;
  g_optional_inter_data = data;
  g_optional_inter_len = len;
  fonts_flush();
  return 1;
}