// Non-blocking window host for integrating `@ui.App` with an external event
// loop (e.g. `moonbitlang/core/async`'s `ExternalEventLoop`).
//
// `App::run` owns and blocks in `@kit.run_event_loop()`. `WindowHost` performs
// the exact same window, timer and paint setup as `App::run` but leaves message
// dispatch to the caller via `WindowHost::pump()`, so an external main-thread
// loop can interleave window events with coroutine scheduling without polling
// threads or background OS UI threads.

///|
/// Non-blocking host for an `App` window integrated with an external event loop.
///
/// Unlike `App::run` (which blocks inside `@kit.run_event_loop()`), a
/// `WindowHost` performs window/timer/paint setup and leaves message dispatch
/// to the caller: drive it by calling `pump` when events are ready, sleeping up
/// to `wake_delay()` between iterations, and releasing with `free` when done.
pub struct WindowHost {
  priv win : @kit.Window
  priv ctx : @kit.Context
  priv frame : @kit.Node
  priv custom : @kit.Node
  priv session : Session
  priv mut freed : Bool
}

///|
/// Creates and shows the native window for `self` without entering the blocking
/// message loop. Returns `None` when the native window cannot be created.
/// `gpu`, `resizable` and `scale` are accepted for source compatibility and
/// currently ignored (same as `App::run`).
pub fn App::mount_window(
  self : App,
  title? : String,
  width? : Int32,
  height? : Int32,
  gpu? : Bool,
  resizable? : Bool,
  theme? : @style.Theme,
  scale? : Double,
) -> WindowHost? {
  let _ = (gpu, resizable, scale)
  let w = width.unwrap_or(640)
  let h = height.unwrap_or(480)
  let t = title.unwrap_or("rabbita_bui")
  let th = theme.unwrap_or(@style.Theme::dark())
  let (root_val, hooks) = (self.mount)()
  let session = session_of(root_val, w, h, th, None, free_hooks=hooks)
  let _ = drain()
  session.flush()
  let frame = @kit.Node::new(@kit.NodeKind::Frame).unwrap()
  let custom = @kit.Node::new(@kit.NodeKind::Custom).unwrap()
  session.win_custom.val = Some(custom)
  custom.geom_set_manager(@kit.GeomManager::Pack)
  custom.geom_set("fill", 3.0)
  custom.geom_set("expand", 1.0)
  let _ = frame.add(custom)
  let last_wall = Ref(window_clock_ms_ffi())
  let timer_id : Ref[Int32] = Ref(-1)
  let ctx = @kit.Context::new(frame)
  ctx.set_header(None)
  match @kit.Window::new(ctx, t, w, h) {
    Some(win) => {
      let arm_next = fn(w : @kit.Window) -> Unit {
        let old = timer_id.val
        timer_id.val = -1
        if old >= 0 {
          w.cancel_timer(old)
        }
        match
          window_wake_delay(
            session.has_active_animations(),
            min_delay_timer_ms(),
            min_every_ms(),
          ) {
          Some(ms) => timer_id.val = w.timer(ms)
          None => ()
        }
      }
      let kit_clip : FixedArray[Int] = FixedArray::make(4, 0)
      let cls = @kit.CustomClass::new(
        natural=@kit.Size::new(w, h),
        draw=fn(raster : @kit.Raster, rect : @kit.Rect) -> Unit {
          // Pure paint: never advance the virtual clock or run model jobs here.
          // Advancing state inside `draw` would paint different scene snapshots
          // across kit's per-dirty-rect `draw_region` calls and leave unpainted
          // regions out of sync with `win_nodes`.
          let pc : (Int32, Int32, Int32, Int32)? = if ui_kit_draw_clip_ffi(
              raster.raw(),
              kit_clip,
            ) !=
            0 {
            Some((kit_clip[0], kit_clip[1], kit_clip[2], kit_clip[3]))
          } else {
            None
          }
          session.render_window_draw(raster, rect.w, rect.h, pc)
          arm_next(win)
        },
        event=fn(e : @kit.CustomEvent) -> Bool {
          // Kit's own hover tracking invalidates the whole custom node on
          // enter/leave; bracket the event so our precise scene-diff damage
          // replaces (rather than merges with) those whole-node rects.
          ui_win_dmg_begin_ffi(custom.raw())
          let clock_jobs = pump_window_clock(last_wall)
          handle_custom_event(session, e)
          // When clock/timer jobs ran but the event itself skipped `flush()`
          // (e.g. a no-op pointer move), recompute fresh nodes before damage.
          if clock_jobs > 0 {
            session.mark_window_repaint()
          } else {
            session.mark_window_repaint_after_flush()
          }
          ui_win_dmg_end_ffi(custom.raw())
          arm_next(win)
          true
        },
      )
      let _ = cls.attach(custom)
      win.set_callbacks(
        Some(
          @kit.WindowCallbacks::new(
            on_timer=fn(w : @kit.Window, id : Int32) {
              if id == timer_id.val {
                timer_id.val = -1
                let _ = pump_window_clock(last_wall)
                session.mark_window_repaint()
                arm_next(w)
              }
            },
            on_close=fn(_w : @kit.Window) -> Bool { true },
          ),
        ),
      )
      win.show()
      custom.invalidate()
      arm_next(win)
      Some({ win, ctx, frame, custom, session, freed: false })
    }
    None => {
      let _ = ctx.free()
      let _ = frame.free()
      session.free()
      None
    }
  }
}

///|
/// Dispatches all currently pending native window messages non-blockingly
/// (equivalent to one non-blocking iteration of the event loop underlying
/// `BK_window_pump`). Invokes `draw`/`event`/`on_timer` callbacks synchronously
/// on the calling thread; clock/timer jobs advance in `on_timer` and `event`
/// (never inside `draw`).
pub fn WindowHost::pump(self : WindowHost) -> Unit {
  if !self.freed {
    let _ = @kit.pump()
  }
}

///|
/// Whether the hosted native window is still open.
pub fn WindowHost::is_open(self : WindowHost) -> Bool {
  self.win.is_open()
}

///|
/// Number of frames presented to the native window since creation (C
/// `BK_window_frames`). Idle pumps and events that leave the rendered scene
/// unchanged do not advance this counter, which makes it useful for verifying
/// on-demand rendering and measuring input-to-present latency.
pub fn WindowHost::frames(self : WindowHost) -> Int {
  self.win.frames()
}

///|
/// Borrowed reference to the `Session` driving this window's virtual tree.
///
/// Useful from custom keyboard/shortcut handlers to trigger programmatic focus
/// (for example `session.focus_id("q")` on `Ctrl+K`), scroll a selected item into
/// view, or query focus state and bounds. Ownership stays with the `WindowHost`:
/// never call `Session::free` on it directly — release it via `WindowHost::free`
/// (idempotent) as usual. Prefer calling imperative `Session` methods from
/// after-render commands rather than reentrantly inside DOM event handlers.
pub fn WindowHost::session(self : WindowHost) -> Session {
  self.session
}

///|
/// Milliseconds until the window loop should next wake for CSS animations,
/// `on_animation_frame`, `Cmd::delay` or `every` timers; `None` when idle.
/// Callers driving an external loop should take the minimum of this and the
/// external loop's own timer timeout before blocking for events.
pub fn WindowHost::wake_delay(self : WindowHost) -> Int32? {
  window_wake_delay(
    self.session.has_active_animations(),
    min_delay_timer_ms(),
    min_every_ms(),
  )
}

///|
/// Marks the custom canvas dirty so the next pump paints a fresh frame.
pub fn WindowHost::request_repaint(self : WindowHost) -> Unit {
  self.custom.invalidate()
}

///|
/// Closes the native window (subsequent `is_open()` returns false).
/// Requests closing the native window (`win.close()`). Call `free()` afterwards
/// to release the session, its subscriptions and rendering resources (or call
/// `free()` directly to do both without an extra message-loop pump).
pub fn WindowHost::close(self : WindowHost) -> Unit {
  self.win.close()
}

///|
/// Frees the window, rendering context, session and synchronizes font index
/// threads. Idempotent and safe to call after the window has already closed.
pub fn WindowHost::free(self : WindowHost) -> Unit {
  if self.freed {
    return
  }
  self.freed = true
  let _ = self.win.free()
  let _ = self.ctx.free()
  let _ = self.frame.free()
  self.session.free()
  @kit.text_sync()
}
