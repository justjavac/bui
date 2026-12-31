// MoonBit-side frame profiler for `BUI_PROFILE`.
//
// The upstream C kit already prints `kit ms: raster ... present ...` when
// `BUI_PROFILE` is set. This module adds the high-level breakdown that the
// upstream Rust/JS bindings print as `frame ms:` lines, instrumented around the
// MoonBit reactive pipeline and the kit custom-widget draw callback:
//
//   frame interval  wall time between frame starts
//   render          root `Val[Html]` evaluation
//   cascade         per-element `@style.resolve` calls (computed styles)
//   build           virtual node walk + transition/keyframe sampling minus cascade
//   layout          `layout_html_iter` geometry pass when layout is recomputed
//   place           style patching / node finalization / canvas + island prep
//   paint           `paint_prepared` raster painting (draw clip aware)
//   flush           `record_window_paint` scene-diff bookkeeping for kit damage
//   total           wall time of the instrumented frame
//
// `BUI_PROFILE` unset disables profiling; any set value (including `0`) enables
// it and prints averages every 60 frames; `BUI_PROFILE=each` prints every frame.

///|
extern "c" fn profile_mode_ffi() -> Int32 = "mbx_ui_profile_mode"

///|
extern "c" fn profile_now_ms_ffi() -> Double = "mbx_ui_profile_now_ms"

///|
extern "c" fn profile_print_ffi(
  interval : Double,
  render : Double,
  cascade : Double,
  build : Double,
  layout : Double,
  place : Double,
  paint : Double,
  flush : Double,
  total : Double,
) -> Unit = "mbx_ui_profile_print"

///|
priv enum ProfStage {
  Render
  Cascade
  Build
  Layout
  Place
  Paint
  Flush
}

///|
priv struct ProfState {
  mut mode : Int
  mut frame_active : Bool
  mut frame_start : Double
  mut last_start : Double
  mut has_last : Bool
  mut cur_interval : Double
  mut cur_render : Double
  mut cur_cascade : Double
  mut cur_build_raw : Double
  mut cur_layout : Double
  mut cur_place : Double
  mut cur_paint : Double
  mut cur_flush : Double
  mut batch_count : Int
  mut sum_interval : Double
  mut sum_render : Double
  mut sum_cascade : Double
  mut sum_build_raw : Double
  mut sum_layout : Double
  mut sum_place : Double
  mut sum_paint : Double
  mut sum_flush : Double
  mut sum_total : Double
}

///|
let g_prof : ProfState = {
  mode: -1,
  frame_active: false,
  frame_start: 0.0,
  last_start: 0.0,
  has_last: false,
  cur_interval: 0.0,
  cur_render: 0.0,
  cur_cascade: 0.0,
  cur_build_raw: 0.0,
  cur_layout: 0.0,
  cur_place: 0.0,
  cur_paint: 0.0,
  cur_flush: 0.0,
  batch_count: 0,
  sum_interval: 0.0,
  sum_render: 0.0,
  sum_cascade: 0.0,
  sum_build_raw: 0.0,
  sum_layout: 0.0,
  sum_place: 0.0,
  sum_paint: 0.0,
  sum_flush: 0.0,
  sum_total: 0.0,
}

///|
/// Returns 0 when `BUI_PROFILE` is unset, 2 for `each`, and 1 for aggregate
/// mode; the environment is read once and cached for the process lifetime.
fn prof_mode() -> Int {
  if g_prof.mode < 0 {
    g_prof.mode = profile_mode_ffi().to_int()
  }
  g_prof.mode
}

///|
/// Whether frame profiling is enabled for this process.
fn prof_active() -> Bool {
  prof_mode() != 0
}

///|
/// High-resolution monotonic timestamp in milliseconds.
fn prof_now() -> Double {
  profile_now_ms_ffi()
}

///|
/// Starts an instrumented frame unless profiling is disabled or a frame is
/// already active. Returns whether the caller should call `prof_frame_end`.
fn prof_frame_begin() -> Bool {
  if prof_mode() == 0 || g_prof.frame_active {
    return false
  }
  let now = prof_now()
  let interval = if g_prof.has_last {
    let dt = now - g_prof.last_start
    if dt > 0.0 {
      dt
    } else {
      0.0
    }
  } else {
    0.0
  }
  g_prof.cur_interval = interval
  g_prof.cur_render = 0.0
  g_prof.cur_cascade = 0.0
  g_prof.cur_build_raw = 0.0
  g_prof.cur_layout = 0.0
  g_prof.cur_place = 0.0
  g_prof.cur_paint = 0.0
  g_prof.cur_flush = 0.0
  g_prof.frame_start = now
  g_prof.last_start = now
  g_prof.has_last = true
  g_prof.frame_active = true
  true
}

///|
/// Adds an elapsed duration to one phase of the active frame.
fn prof_add_dt(stage : ProfStage, dt : Double) -> Unit {
  let d = if dt > 0.0 {
    dt
  } else {
    0.0
  }
  match stage {
    Render => g_prof.cur_render = g_prof.cur_render + d
    Cascade => g_prof.cur_cascade = g_prof.cur_cascade + d
    Build => g_prof.cur_build_raw = g_prof.cur_build_raw + d
    Layout => g_prof.cur_layout = g_prof.cur_layout + d
    Place => g_prof.cur_place = g_prof.cur_place + d
    Paint => g_prof.cur_paint = g_prof.cur_paint + d
    Flush => g_prof.cur_flush = g_prof.cur_flush + d
  }
}

///|
/// Adds `now - t0` to one phase when the caller's `prof_active()` guard passed.
fn prof_elapsed_add(stage : ProfStage, t0 : Double) -> Unit {
  if g_prof.frame_active {
    prof_add_dt(stage, prof_now() - t0)
  }
}

///|
/// `build` excludes cascade time already accumulated separately so phase
/// timings do not double count.
fn prof_build_phase(raw_build : Double, cascade : Double) -> Double {
  let b = raw_build - cascade
  if b > 0.0 {
    b
  } else {
    0.0
  }
}

///|
/// Whether an aggregate batch has reached the upstream 60-frame cadence.
fn prof_batch_ready(count : Int) -> Bool {
  count >= 60
}

///|
/// Emits one formatted `frame ms:` line on stderr.
fn prof_print(
  interval : Double,
  render : Double,
  cascade : Double,
  build : Double,
  layout : Double,
  place : Double,
  paint : Double,
  flush : Double,
  total : Double,
) -> Unit {
  profile_print_ffi(
    interval,
    render,
    cascade,
    build,
    layout,
    place,
    paint,
    flush,
    total,
  )
}

///|
/// Finishes the active frame: prints immediately in `each` mode or accumulates
/// into the 60-frame average batch in aggregate mode.
fn prof_frame_end(started : Bool) -> Unit {
  if !started || !g_prof.frame_active {
    return
  }
  let end = prof_now()
  let total = if end > g_prof.frame_start {
    end - g_prof.frame_start
  } else {
    0.0
  }
  let build = prof_build_phase(g_prof.cur_build_raw, g_prof.cur_cascade)
  g_prof.frame_active = false
  if g_prof.mode == 2 {
    prof_print(
      g_prof.cur_interval,
      g_prof.cur_render,
      g_prof.cur_cascade,
      build,
      g_prof.cur_layout,
      g_prof.cur_place,
      g_prof.cur_paint,
      g_prof.cur_flush,
      total,
    )
  } else {
    g_prof.batch_count = g_prof.batch_count + 1
    g_prof.sum_interval = g_prof.sum_interval + g_prof.cur_interval
    g_prof.sum_render = g_prof.sum_render + g_prof.cur_render
    g_prof.sum_cascade = g_prof.sum_cascade + g_prof.cur_cascade
    g_prof.sum_build_raw = g_prof.sum_build_raw + g_prof.cur_build_raw
    g_prof.sum_layout = g_prof.sum_layout + g_prof.cur_layout
    g_prof.sum_place = g_prof.sum_place + g_prof.cur_place
    g_prof.sum_paint = g_prof.sum_paint + g_prof.cur_paint
    g_prof.sum_flush = g_prof.sum_flush + g_prof.cur_flush
    g_prof.sum_total = g_prof.sum_total + total
    if prof_batch_ready(g_prof.batch_count) {
      let inv = 1.0 / g_prof.batch_count.to_double()
      prof_print(
        g_prof.sum_interval * inv,
        g_prof.sum_render * inv,
        g_prof.sum_cascade * inv,
        prof_build_phase(g_prof.sum_build_raw, g_prof.sum_cascade) * inv,
        g_prof.sum_layout * inv,
        g_prof.sum_place * inv,
        g_prof.sum_paint * inv,
        g_prof.sum_flush * inv,
        g_prof.sum_total * inv,
      )
      g_prof.batch_count = 0
      g_prof.sum_interval = 0.0
      g_prof.sum_render = 0.0
      g_prof.sum_cascade = 0.0
      g_prof.sum_build_raw = 0.0
      g_prof.sum_layout = 0.0
      g_prof.sum_place = 0.0
      g_prof.sum_paint = 0.0
      g_prof.sum_flush = 0.0
      g_prof.sum_total = 0.0
    }
  }
}
