// Regression tests for ownership, view lifetime, per-track tween arrays,
// wrong-kind node guards and pixel buffer length checks (code-smell round).

///|
fn px_rgba_at(px : Bytes, width : Int, x : Int, y : Int) -> (Int, Int, Int, Int) {
  let i = (y * width + x) * 4
  (px[i].to_int(), px[i + 1].to_int(), px[i + 2].to_int(), px[i + 3].to_int())
}

///|
test "Raster::view draws into src clip and never frees src buffers" {
  let src = @kit.Raster::new(32, 32).unwrap()
  src.fill_rect(0.0, 0.0, 32.0, 32.0, @kit.Rgba::rgb(1.0, 0.0, 0.0))
  let dst = @kit.Raster::new(16, 16).unwrap()
  dst.view(src, 4, 4, 20, 20)
  // View shares src's pixel space and clip [4,20) x [4,20).
  dst.fill_rect(0.0, 0.0, 64.0, 64.0, @kit.Rgba::rgb(0.0, 1.0, 0.0))
  let px = src.pixels().unwrap()
  let (_, g_in, r_in, _) = px_rgba_at(px, 32, 8, 8)
  let (_, g_out, r_out, _) = px_rgba_at(px, 32, 2, 2)
  assert_true(g_in > 240 && r_in < 15)
  assert_true(r_out > 240 && g_out < 15)
  // View is non-owning: free is a no-op and src stays valid afterwards.
  assert_true(!dst.free())
  assert_true(src.free())
  assert_true(!src.free())
  @kit.text_sync()
}

///|
test "tween callback Motion handle is a real motion and retain/release pairs" {
  @kit.anim_set_host_clock(true)
  let slider = @kit.Node::new(@kit.NodeKind::Slider).unwrap()
  let _ = slider.set_num("value", 0.0)
  let _ = @kit.anim_tick(0.0)
  let mut cb_calls = 0
  let mut cb_dur_ok = false
  let mut cb_borrow_release_ok = false
  let vars = @kit.MotionVars::new(duration=1.0, ease=@kit.Ease::linear())
  let tr = @kit.Track::new("value", [0.0, 1.0])
  let m_opt = @kit.tween(
    slider,
    [tr],
    vars=vars,
    on=fn(m : @kit.Motion, _ev) {
      cb_calls = cb_calls + 1
      if (m.duration() - 1.0).abs() < 0.01 {
        cb_dur_ok = true
      }
      m.retain()
      if m.release() && !m.is_owned() {
        cb_borrow_release_ok = true
      }
    },
  )
  assert_true(m_opt is Some(_))
  let m = m_opt.unwrap()
  let _ = @kit.anim_tick(0.5)
  let _ = @kit.anim_tick(0.6)
  assert_true(cb_calls > 0)
  assert_true(cb_dur_ok)
  assert_true(cb_borrow_release_ok)

  // Owned handle: extra retain/release leaves base hold intact, then base release drops it.
  let tr2 = @kit.Track::new("value", [0.0, 0.5])
  let m2_opt = @kit.tween(slider, [tr2], vars=vars)
  assert_true(m2_opt is Some(_))
  let m2 = m2_opt.unwrap()
  assert_true(m2.is_owned())
  m2.retain()
  assert_true(m2.release())
  assert_true(m2.is_owned())
  assert_true(m2.release())
  assert_true(!m2.is_owned())
  assert_true(!m2.release())
  let _ = m.release()
  let _ = slider.free()
  @kit.anim_set_host_clock(false)
  @kit.text_sync()
}

///|
test "tween accepts partial per-track eases, current and rel arrays" {
  let slider = @kit.Node::new(@kit.NodeKind::Slider).unwrap()
  let t1 = @kit.Track::new("value", [0.0, 1.0, 2.0])
  let t2 = @kit.Track::new(
    "opacity",
    [1.0, 0.5, 0.2],
    eases=[@kit.Ease::linear(), @kit.Ease::linear()],
    current=[true, false, true],
    rel=[0, 1, -1],
  )
  // Track 1 omits eases/current/rel while track 2 supplies them: previously
  // offsets misaligned and C rejected or misassigned them.
  match @kit.tween(slider, [t1, t2], vars=@kit.MotionVars::new(duration=1.0)) {
    Some(m) => {
      assert_true(m.is_owned())
      assert_true(m.release())
    }
    None => fail("tween with partial per-track arrays returned None")
  }
  let _ = slider.free()
  @kit.text_sync()
}

///|
test "class-specific kit wrappers guard wrong node kinds" {
  let label = @kit.Node::new(@kit.NodeKind::Label).unwrap()
  assert_eq(@kit.tree_row_count(label), 0)
  assert_true(@kit.tree_selected(label) is None)
  assert_true(@kit.tree_row(label, 0) is None)
  assert_true(@kit.tree_row_rect(label, 0) is None)
  @kit.tree_select(label, None)
  @kit.tree_set_roots(label, [])
  @kit.tree_set_row_icon(label, None)

  @kit.textarea_insert(label, 0, "abc")
  @kit.textarea_delete(label, 0, 1)
  assert_eq(@kit.textarea_caret(label), 0)
  @kit.textarea_set_caret(label, 1)
  assert_true(@kit.textarea_selection(label) is None)
  @kit.textarea_set_selection(label, 0, 1)
  @kit.textarea_set_spans(label, [])
  assert_eq(@kit.textarea_index_at(label, 3, 4), 0)
  assert_true(@kit.textarea_pos(label, 0).h == 0.0)
  @kit.textarea_see(label, 0)

  assert_eq(@kit.ramp_count(label), 0)
  assert_eq(@kit.ramp_active(label), 0)
  assert_true(@kit.ramp_get(label, 0) is None)
  @kit.ramp_set(label, [])
  @kit.ramp_set_active_color(label, @kit.Rgba::rgb(1.0, 1.0, 1.0))
  assert_eq(@kit.curve_count(label, 0), 0)
  assert_true(@kit.curve_get(label, 0, 0) is None)
  @kit.curve_set(label, 0, [])
  assert_eq(@kit.curve_evaluate(label, 0, 0.5), 0.0)
  @kit.histogram_set(label, [1.0, 2.0, 3.0], 1)
  @kit.gridview_set_colors(label, [])
  assert_true(label.free())
  @kit.text_sync()
}

///|
test "pixel and texture buffers reject short lengths and overflow dims" {
  assert_true(@kit.ImBuf::from_rgba(Bytes::make(8, b'\x00'), 4, 4) is None)
  assert_true(@kit.ImBuf::from_argb(Bytes::make(12, b'\x00'), 2, 2) is None)
  assert_true(@kit.ImBuf::from_rgba(Bytes::make(64, b'\x00'), 4, 4, stride=2) is None)
  assert_true(@kit.Texture::new(8, 8, rgba=Bytes::make(16, b'\x00')) is None)
  let tex_opt = @kit.Texture::new(4, 4)
  assert_true(tex_opt is Some(_))
  let tex = tex_opt.unwrap()
  assert_true(!tex.update(0, 0, 4, 4, Bytes::make(10, b'\x00')))
  assert_true(tex.update(0, 0, 2, 2, Bytes::make(16, b'\x00')))

  // y0 + rows overflow in 32-bit arithmetic used to bypass bounds and read OOB.
  let huge_y0 = 2_000_000_000
  assert_true(
    @bui.pixmap_read_rgba(Bytes::make(64, b'\x00'), 4, 10, 0, huge_y0, 200_000_000) is None,
  )
  assert_true(
    @bui.pixmap_read_rgba(Bytes::make(16, b'\x00'), 4, 4, 0, 0, 4) is None,
  )
  assert_true(
    @bui.pixmap_read_rgba(Bytes::make(64, b'\x00'), 4, 4, 0, 0, 4) is Some(_),
  )

  // Short src/clip float arrays on immediate mesh/image helpers never index past end.
  let r = @kit.Raster::new(16, 16).unwrap()
  let short_src : FixedArray[Float]? = Some([0.0, 0.0])
  @bui.raster_image_pixels(
    r.raw(), 0.0, 0.0, 4.0, 4.0, Bytes::make(8, b'\x00'), 4, 4, short_src, 0UL, 0, 0UL,
    1.0, 0,
  )
  let short_xyuv : FixedArray[Float] = [0.0, 0.0, 0.0, 0.0]
  let cols4 : FixedArray[Int] = [0, 0, 0, 0]
  let idx3 : FixedArray[Int] = [0, 1, 2]
  let short_clip : FixedArray[Float]? = Some([0.0, 0.0])
  @bui.raster_mesh_arrays(
    r.raw(), short_xyuv, 4, cols4, idx3, 3, 0, 0, short_clip, 0.0, 0.0,
  )
  assert_true(r.free())
  @kit.text_sync()
}
