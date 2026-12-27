// Whitebox tests for GPU_backend_sink.h direct bindings and custom BuiGpuSink callbacks.

///|
extern "c" fn wbtest_gpu_sink_emit_ffi() -> Unit = "mbx_gpu_sink_wbtest_emit"

test "GPU_backend_sink.h string constants and direct sink/viewport functions" {
  assert_eq(BUI_KIT_VERSION_STRING, "0.6.0")
  assert_eq(BUI_GPU_API_MARKER, "BUIGPUAPI=d3d11")

  gpu_backend_sink_set(None)
  assert_true(gpu_backend_sink_get() is None)
  assert_true(bui_get_render_sink() is None)

  gpu_viewport_size_set(640, 480)
  gpu_viewport_size_set(0, 0)

  gpu_backend_sink_set(None)
  assert_true(gpu_backend_sink_get() is None)
}

test "custom GpuSinkOps delivers all seven callbacks and interoperates with bui_set_render_sink" {
  gpu_backend_sink_set(None)
  let begin_calls : Array[(Int, Int)] = []
  let sc_calls : Array[(Int, Int, Int, Int)] = []
  let tri_meta : Array[(Int, Int, Int)] = []
  let tri_vals : Array[Float] = []
  let line_meta : Array[(Int, Int, Int)] = []
  let pt_meta : Array[(Int, Int, Int, Float)] = []
  let txt_meta : Array[(Float, Float, String, Float, Int, Float, Float)] = []
  let end_count = Ref(0)

  let ops = GpuSinkOps::new(
    begin_frame=fn(w, h) { begin_calls.push((w, h)) },
    scissor=fn(x, y, w, h) { sc_calls.push((x, y, w, h)) },
    triangles=fn(coords, colors, count) {
      tri_meta.push((count, coords.length(), colors.length()))
      tri_vals.push(coords[0])
      tri_vals.push(coords[5])
      tri_vals.push(colors[0])
    },
    lines=fn(coords, colors, count) {
      line_meta.push((count, coords.length(), colors.length()))
    },
    points=fn(coords, colors, count, size) {
      pt_meta.push((count, coords.length(), colors.length(), size))
    },
    text=fn(x, y, text, size, rgba) {
      txt_meta.push((x, y, text, size, rgba.length(), rgba[0], rgba[3]))
    },
    end_frame=fn() { end_count.val = end_count.val + 1 },
  )
  let sink = gpu_sink_new(ops)
  assert_true(sink.is_owned())

  gpu_backend_sink_set(Some(sink))
  match gpu_backend_sink_get() {
    Some(g) => assert_true(!g.is_owned())
    None => fail("expected installed sink from gpu_backend_sink_get")
  }
  assert_true(bui_get_render_sink() is Some(_))

  wbtest_gpu_sink_emit_ffi()
  assert_eq(begin_calls, [(320, 200)])
  assert_true(sc_calls.length() >= 1)
  assert_eq(sc_calls[0], (3, 4, 50, 60))
  assert_eq(tri_meta, [(3, 6, 12)])
  assert_eq(tri_vals, [10.0, 40.0, 1.0])
  assert_eq(line_meta, [(2, 4, 8)])
  assert_eq(pt_meta, [(4, 8, 16, 5.5)])
  assert_eq(txt_meta, [(12.0, 24.0, "sink-hello", 14.0, 4, 0.25, 1.0)])
  assert_eq(end_count.val, 1)

  // Existing generated bui_set_render_sink shares the same C global sink.
  bui_set_render_sink(sink)
  wbtest_gpu_sink_emit_ffi()
  assert_eq(tri_meta.length(), 2)
  assert_eq(end_count.val, 2)

  gpu_backend_sink_set(None)
  assert_true(gpu_backend_sink_get() is None)
  assert_true(bui_get_render_sink() is None)
  wbtest_gpu_sink_emit_ffi()
  assert_eq(tri_meta.length(), 2)
  assert_eq(end_count.val, 2)
  gpu_sink_collect()
}

test "partial GpuSinkOps NULL handlers and replacing global sink stop old callbacks" {
  gpu_backend_sink_set(None)
  let tri_a = Ref(0)
  let bad_shape = Ref(0)
  let sc_b : Array[(Int, Int, Int, Int)] = []

  let sink_a = gpu_sink_new(GpuSinkOps::new(
    triangles=fn(coords, colors, count) {
      if coords.length() != count * 2 || colors.length() != count * 4 {
        bad_shape.val = bad_shape.val + 1
      }
      tri_a.val = tri_a.val + 1
    },
  ))
  let sink_b = gpu_sink_new(GpuSinkOps::new(
    scissor=fn(x, y, w, h) { sc_b.push((x, y, w, h)) },
  ))

  gpu_backend_sink_set(Some(sink_a))
  wbtest_gpu_sink_emit_ffi()
  assert_eq(tri_a.val, 1)
  assert_eq(bad_shape.val, 0)
  assert_eq(sc_b.length(), 0)

  gpu_backend_sink_set(Some(sink_b))
  wbtest_gpu_sink_emit_ffi()
  assert_eq(tri_a.val, 1)
  assert_true(sc_b.length() >= 1)
  assert_eq(sc_b[0], (3, 4, 50, 60))

  gpu_backend_sink_set(None)
  gpu_sink_collect()
}

test "custom sink GC finalizer and prune sweep keep live installed sink healthy" {
  gpu_backend_sink_set(None)
  let keeper_tris = Ref(0)
  let keeper = gpu_sink_new(GpuSinkOps::new(
    triangles=fn(_coords, _colors, _count) { keeper_tris.val = keeper_tris.val + 1 },
  ))
  gpu_backend_sink_set(Some(keeper))

  for i = 0; i < 300; i = i + 1 {
    // Temporary sinks become unreachable right after creation; churn triggers
    // GC finalizers (`mark_dead` only) while prune runs on the main thread.
    let tmp = gpu_sink_new(GpuSinkOps::new(
      scissor=fn(_x, _y, _w, _h) { () },
    ))
    if i % 3 == 0 {
      gpu_backend_sink_set(Some(tmp))
    }
    gpu_backend_sink_set(Some(keeper))
    if i % 10 == 0 {
      gpu_sink_collect()
    }
    let _ = Array::make(64, i)
  }

  gpu_backend_sink_set(Some(keeper))
  let before = keeper_tris.val
  wbtest_gpu_sink_emit_ffi()
  assert_eq(keeper_tris.val, before + 1)

  gpu_backend_sink_set(None)
  gpu_sink_collect()
}
