// Non-blocking window host for integrating `@ui.App` with an external event
// loop (e.g. `moonbitlang/core/async`'s `ExternalEventLoop`).
//
// `App::run` owns and blocks in `@kit.run_event_loop()`. `WindowHost` performs
// the exact same window, timer and paint setup as `App::run` but leaves message
// dispatch to the caller via `WindowHost::pump()`, so an external main-thread
// loop can interleave window events with coroutine scheduling without polling
// threads or background OS UI threads.

///|
/// Non-blocking host for an `App` native window integrated with an external
/// main-thread event loop.
///
/// Unlike `App::run` (which blocks inside `@kit.run_event_loop()` until the loop
/// exits and then frees the host), `App::mount_window` creates a `WindowHost`
/// with the same window, timer and paint setup and leaves message dispatch to
/// the caller. `WindowHost` owns its native window, kit `Context`, root `Frame`
/// and custom canvas nodes, and the `Session` driving the virtual tree.
///
/// Driving contract (always on the main thread):
/// - Call `pump()` to dispatch pending native window messages non-blockingly;
///   `draw`, `event` and `on_timer` callbacks run synchronously inside `pump`.
/// - Register `set_close_listener(Some(...))` to observe a window close (a user
///   close request delivered by `pump()`, or `close()`) without polling
///   `is_open()`; the listener fires once per open-to-closed transition.
/// - Bound external event waits by `wake_delay()` (`min(external_timeout,
///   host.wake_delay())`), and never block when the effective timeout is
///   `Some(0)`. The host also arms kit one-shot timers for animations and timer
///   commands, which `pump()` dispatches.
/// - `post_cmd(cmd)` executes a non-blocking `@cmd` from external main-thread
///   code (such as an async coroutine), drains jobs, queues scene-diff damage,
///   re-arms native timers and wakes the loop via `@kit.wake()`.
/// - Pointer/key/timer callbacks advance the virtual clock from real monotonic
///   elapsed time and queue scene-diff damage automatically; `draw` itself is a
///   pure paint pass and never advances the clock. Check `frames()` to verify
///   that a pump actually presented a frame (idle pumps present 0 frames).
///
/// Ownership: call `free()` once when done (idempotent, also after the window
/// closes). `session()` returns a borrowed `Session` owned by this host — never
/// call `Session::free()` on it directly.
///
/// For apps using `moonbitlang/core/async` coroutine IO alongside a window,
/// prefer `justjavac/bui-rabbita/async_window`'s `run_window` (built on
/// `WindowEventLoop` and `mount_window`) over hand-writing platform wait code.
pub struct WindowHost {
  priv win : @kit.Window
  priv ctx : @kit.Context
  priv frame : @kit.Node
  priv custom : @kit.Node
  priv session : Session
  priv timer_id : Ref[Int32]
  priv last_wall : Ref[Int32]
  priv close_listener : Ref[(() -> Unit)?]
  priv mut freed : Bool
}

///|
/// Invokes the current close listener, if any.
fn notify_close_listener(listener : Ref[(() -> Unit)?]) -> Unit {
  match listener.val {
    Some(f) => f()
    None => ()
  }
}

///|
fn arm_next_window_timer(
  w : @kit.Window,
  timer_id : Ref[Int32],
  session : Session,
) -> Unit {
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

///|
/// Creates and shows the native window for `self` without entering the blocking
/// message loop (`@kit.run_event_loop()`). Returns `None` when the native window
/// cannot be created (cleaning up the partially created context, node tree and
/// session before returning `None`).
///
/// Parameters and defaults:
/// - `title?` defaults to `"rabbita_bui"`, `width?`/`height?` (`Int32`) to `640` and
///   `480` pixels, `theme?` to `@style.Theme::dark()`.
/// - `gpu`, `resizable` and `scale` are accepted for source compatibility and
///   currently ignored (same as `App::run`).
///
/// Setup and ownership:
/// - Evaluates the app mount thunk once, drains initial runtime jobs, creates a
///   `Frame` root with a filling `Custom` child and a `@kit.Context` with no
///   header, runs an initial `session.flush()` and opens and shows the window.
/// - The returned `WindowHost` owns the session, native window, kit context and
///   node tree. Always release it with `WindowHost::free` (idempotent), even
///   after the user closes the window or you call `WindowHost::close` — closing
///   the window alone does not free these resources. `App::run` is simply
///   `mount_window` followed by `@kit.run_event_loop()` and `host.free()`.
///
/// Clock and paint behavior in the hosted callbacks:
/// - Custom `event` and window `on_timer` advance the shared virtual clock from
///   real monotonic elapsed milliseconds (`pump_window_clock`, capped at `1000` ms
///   per wake) and queue scene-diff damage (up to a few tight dirty rects rather
///   than always invalidating the whole window; events stage damage so kit's own
///   whole-widget hover invalidation is reconciled).
/// - The custom `draw` callback is a pure paint pass (`render_window_draw`): it
///   paints into kit's raster for the current clip and records the painted
///   snapshot, never advancing the clock. Native kit timers are armed on demand
///   (`window_wake_delay`) and not armed at all when idle (`None`).
///
/// Example:
/// ```mbt nocheck
/// let app : App = App::new(fn() -> Val[Html] {
///   Val::constant(
///     @html.div([
///       @html.input(id="q"),
///       @html.button(id="go", "Go"),
///     ]),
///   )
/// })
/// match app.mount_window(title="Demo", width=480, height=320) {
///   Some(host) => {
///     // Non-blocking: one pump dispatches currently pending messages.
///     host.pump()
///     // Borrowed session: use it, but do not call `s.free()`.
///     let s : Session = host.session()
///     s.type_text("hello", into="q")
///     ignore(s.native_input_text("q"))
///     host.close()
///     // `free()` releases window, context, nodes and session together.
///     host.free()
///     host.free() // idempotent
///     ignore(host.is_open()) // false after free
///   }
///   None => ()
/// }
/// ```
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
  let close_listener : Ref[(() -> Unit)?] = Ref(None)
  let ctx = @kit.Context::new(frame)
  ctx.set_header(None)
  match @kit.Window::new(ctx, t, w, h) {
    Some(win) => {
      let arm_next = fn(w : @kit.Window) -> Unit {
        arm_next_window_timer(w, timer_id, session)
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
            on_close=fn(_w : @kit.Window) -> Bool {
              notify_close_listener(close_listener)
              true
            },
          ),
        ),
      )
      win.show()
      custom.invalidate()
      arm_next(win)
      Some({
        win,
        ctx,
        frame,
        custom,
        session,
        timer_id,
        last_wall,
        close_listener,
        freed: false,
      })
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
/// Dispatches all currently pending native window messages non-blockingly via
/// `@kit.pump()` (C `BK_window_pump`; `pump()` discards its open-window count
/// return). Invokes `draw`/`event`/`on_timer` callbacks synchronously on the
/// calling thread — always pump on the main thread that owns the UI.
///
/// Clock/timer jobs advance in `event` and `on_timer` (`pump_window_clock` from
/// monotonic wall elapsed time), never inside `draw`. Events and timers also
/// queue precise scene-diff damage and arm the next kit timer automatically, so
/// you only need to call `pump()` (not `request_repaint()`) on each iteration.
/// Calling `pump()` after `free()` is a no-op (guarded by `self.freed`).
///
/// Example:
/// ```mbt nocheck
/// fn window_host_poll_step(host : WindowHost, external_timeout_ms : Int32) -> Unit {
///   host.pump()
///   let eff : Int32? = match host.wake_delay() {
///     Some(w) => if external_timeout_ms < w { Some(external_timeout_ms) } else { Some(w) }
///     None => Some(external_timeout_ms)
///   }
///   // Pass `eff` to your platform event wait: never block when it is `Some(0)`
///   // (or `external_timeout_ms <= 0`). Then pump again after waking. A `None`
///   // `wake_delay()` means BUI has no timer deadline of its own.
///   match eff {
///     Some(ms) if ms <= 0 => host.pump()
///     _ => ()
///   }
///   ignore(host.frames())
/// }
/// ```
pub fn WindowHost::pump(self : WindowHost) -> Unit {
  if !self.freed {
    let _ = @kit.pump()
  }
}

///|
/// Whether the hosted native window is currently open.
///
/// Returns `false` after the user closes the window, after `close()` takes
/// effect, or after `free()` (the underlying window handle is null after `free`,
/// which reads back as `false`). A window becoming closed does not by itself
/// release the host: still call `free()` (or let `App::run` / `run_window` free
/// it for you) to release the session, subscriptions and kit context.
pub fn WindowHost::is_open(self : WindowHost) -> Bool {
  self.win.is_open()
}

///|
/// Number of frames presented to the native window since creation (C
/// `BK_window_frames`, source return type `Int`).
///
/// Kit increments this counter only when a render pass actually presents pixels
/// (non-empty damage regions or a full redraw) — idle `pump()` calls, unchanged
/// no-op pointer moves and events that produce no scene damage do not increment
/// it. Use it to verify on-demand rendering (zero extra presented frames while
/// idle) and to measure input-to-present latency. After `free()` the null window
/// handle reads back as `0`.
///
/// Example:
/// ```mbt nocheck
/// let app : App = App::new(fn() -> Val[Html] {
///   Val::constant(@html.div(id="f", "frame counter"))
/// })
/// match app.mount_window(title="Frames", width=320, height=200) {
///   Some(host) => {
///     let f0 = host.frames()
///     host.pump()
///     ignore(host.frames() >= f0)
///     host.request_repaint()
///     host.pump()
///     ignore(host.frames() >= f0)
///     host.free()
///     ignore(host.frames()) // 0 after free
///   }
///   None => ()
/// }
/// ```
pub fn WindowHost::frames(self : WindowHost) -> Int {
  self.win.frames()
}

///|
/// Borrowed reference to the `Session` driving this window's virtual tree.
///
/// Ownership stays with the `WindowHost`: the returned `Session` shares all of
/// the host's internal refs and cleanup hooks. **Never call `session.free()` on
/// it directly** — doing so marks the session freed, frees its native input
/// island and runs its `elmish` disposal hooks while the window still uses it
/// (afterwards `mark_window_repaint*` and `queue_window_damage` early-return on
/// `freed`, so model/timer changes stop repainting the window). Release it via
/// `WindowHost::free` (idempotent) instead.
///
/// Useful from keyboard/shortcut handlers, timers or external loop code to
/// trigger programmatic focus (`s.focus_id("q")`, `s.blur()`), scroll a selected
/// item into view (`s.scroll_to`), or query `focused()`, `text_input_focused()`,
/// `bounds` and `native_input_text`. Prefer calling imperative `Session` methods
/// from after-render commands (for example `@cmd.custom_cmd(..., kind=@cmd.after_render)`)
/// rather than reentrantly inside DOM event handlers, which already run inside
/// a `Session` event dispatch and flush.
///
/// Example:
/// ```mbt nocheck
/// let app : App = App::new(fn() -> Val[Html] {
///   Val::constant(
///     @html.div([
///       @html.input(id="search"),
///       @html.button(id="run", "Run"),
///     ]),
///   )
/// })
/// match app.mount_window(title="Session", width=360, height=120) {
///   Some(host) => {
///     let s : Session = host.session() // borrowed, owned by `host`
///     let _ = s.focus_id("search")
///     s.type_text("bui")
///     ignore(s.native_input_text("search")) // Some("bui")
///     ignore(s.text_input_focused())
///     s.blur()
///     host.free() // frees `s` once along with window and rendering resources
///   }
///   None => ()
/// }
/// ```
pub fn WindowHost::session(self : WindowHost) -> Session {
  self.session
}

///|
/// Milliseconds until the window should next wake for CSS transitions/keyframes,
/// `on_animation_frame`, `@cmd.delay` or `@sub.every` timers; `None` when idle.
///
/// Returns `Some(ms)` with `ms >= 1` (minimum clamped to `1`):
/// - When `session.has_active_animations()` is true, capped at `16` ms so
///   animations advance smoothly, also taking pending timer deadlines into
///   account.
/// - Otherwise the smallest remaining `delay` or `every` timer delay, or `None`
///   when nothing is scheduled.
///
/// Note that timer delays and `@sub.every` intervals come from the shared
/// process-global runtime registries, so pending timers created by other live
/// sessions can also bound this value. `WindowHost` separately arms kit native
/// one-shot timers for these deadlines so `pump()` fires them. External loops
/// use `wake_delay()` to bound their own event wait:
/// `min(external_timeout, host.wake_delay())`, and must not block when the
/// effective timeout is `Some(0)`. `WindowEventLoop` in
/// `justjavac/bui-rabbita/async_window` implements exactly this pump/wait/pump cycle.
pub fn WindowHost::wake_delay(self : WindowHost) -> Int32? {
  window_wake_delay(
    self.session.has_active_animations(),
    min_delay_timer_ms(),
    min_every_ms(),
  )
}

///|
/// Marks the whole custom widget dirty (`custom.invalidate()`), requesting a
/// full-window redraw on the next frame rendered by kit.
///
/// Prefer relying on the automatic scene-diff damage that `WindowHost` already
/// queues after input events, timers and `Session` imperative helpers (which
/// queues nothing when unchanged and up to a few tight rectangles otherwise).
/// Calling `request_repaint()` on every mouse move or timer defeats partial
/// damage and forces whole-widget repaints; use it only for out-of-band external
/// state changes that did not go through a `Session` method or command.
///
/// This does not paint synchronously and does not advance the virtual clock:
/// layout and paint happen when kit next runs `draw` during `pump()`/frame
/// presentation (`frames()` advances only when pixels are presented). After
/// `free()` the custom node handle is null and this call is a safe no-op.
pub fn WindowHost::request_repaint(self : WindowHost) -> Unit {
  self.custom.invalidate()
}

///|
/// Executes a `@cmd` command from external main-thread code (such as a
/// `core/async` coroutine spawned on the `TaskGroup` of `@async_window.run_window`
/// or another non-reentrant external loop callback), drains the resulting
/// runtime jobs, queues precise scene-diff window damage, re-arms native kit
/// timers, and wakes the native event loop via `@kit.wake()`.
///
/// Why this exists:
/// - `emit(msg)` (see `Emit::run`) only **builds** a `Cmd` value; it does not
///   execute the command or call `update` by itself. `run_cmd` is internal to
///   `@ui`, and plain `drain()` alone does not advance the window clock from real
///   elapsed time, re-arm native timers, queue window damage or wake a blocked
///   external event loop.
/// - `post_cmd` performs that exact bridge using the same clock/damage/timer
///   path as `WindowHost`'s own timer callbacks, without entering a nested
///   `core/async` event loop and without forcing a whole-widget repaint.
///
/// Semantics and ordering:
/// - First advances the shared virtual clock by real monotonic elapsed time
///   (`pump_window_clock`, capped at 1000 ms per wake) and drains jobs already
///   due, so newly registered `delay` timers start from the current time rather
///   than being aged by stale elapsed milliseconds.
/// - Executes `cmd` via the runtime command runner and drains queued jobs and
///   after-render effects (`drain()`). Elmish `emit(msg)` messages enqueue their
///   `update` call on the FIFO job queue, so `update` does not run reentrantly
///   inside `run_cmd`; by the time `post_cmd` returns on the caller's thread,
///   those queued `update` calls have been processed synchronously.
/// - Calls `session.mark_window_repaint()` (tight scene-diff damage, or nothing
///   when the scene is unchanged), re-arms the window's native one-shot timer
///   for pending animations/`delay`/`every` deadlines, and calls `@kit.wake()`
///   so a blocked `WindowEventLoop` native wait wakes immediately.
///
/// Thread, reentrancy and lifecycle rules:
/// - **Main/UI thread only**: call on the thread that owns `host` and runs
///   `host.pump()` / `WindowEventLoop`. Coroutines spawned with
///   `group.spawn_bg` inside `run_window` run on that thread.
/// - Do **not** call inside the custom `draw` callback (paint must stay pure), and
///   avoid reentrant calls inside active DOM `event` dispatch or `update`; post
///   from coroutines, external loop hooks or after-render callbacks instead.
/// - Safe no-op after `free()` (`self.freed` guard; borrowed `host` references
///   never become dangling pointers that crash here, though you must drop them
///   after teardown). After `close()` but before `free()` the native window is
///   closed and `mark_window_repaint` only queues damage on still-live kit nodes.
/// - Inside `@async_window.run_window` (as with `WindowHost` events/timers),
///   pass non-blocking commands (`emit(msg)`, `custom_cmd`, `batch`, `delay`);
///   do **not** build `effect`/`perform`/`attempt` commands whose async bodies
///   bridge through blocking `run_async`.
///
/// Example:
/// ```mbt nocheck
/// fn doc_window_host_post_cmd_example(emit_tick : @cmd.Emit[Int]) -> Unit {
///   let host_opt : WindowHost? = None
///   match host_opt {
///     Some(host) =>
///       host.post_cmd(emit_tick(1)) // called on main thread from a coroutine
///     None => ()
///   }
/// }
/// ```
pub fn WindowHost::post_cmd(self : WindowHost, cmd : Cmd) -> Unit {
  if self.freed {
    return
  }
  let _ = pump_window_clock(self.last_wall)
  run_cmd(cmd)
  let _ = drain()
  self.session.mark_window_repaint()
  arm_next_window_timer(self.win, self.timer_id, self.session)
  @kit.wake()
}

///|
/// Requests OS foreground activation and keyboard focus for this host's
/// native window, restoring it first if `wm_get("state")` reports minimized
/// (`1`) or hidden/withdrawn (`2`). Takes no parameters and returns `Unit`.
/// Delegates directly to `Window::request_focus()` on the underlying window.
///
/// Semantics and ownership:
/// - Typical use is bringing an existing single-instance window back to the
///   foreground when a second instance or protocol URL asks for focus.
/// - Safe no-op after `close()` or `free()` (and on windows whose native handle
///   is already gone): `is_open()` is `false`, so nothing is called and no
///   panic occurs. Maximizing is preserved (`state 3` is not reset to `0`).
/// - Must be called on the main / UI thread that owns the window. Activation
///   is subject to OS / window-manager policy (for example Windows foreground
///   lock may refuse to hand foreground to a background process) and is never
///   reported as an error.
/// - Does not change ownership or lifetime: the host still owns its window,
///   context and borrowed `session()`; this method never frees or closes them.
///   See `Window::request_focus` for full per-platform details.
///
/// Example:
/// ```mbt nocheck
/// fn doc_window_host_request_focus() -> Unit {
///   if @kit.window_supported() {
///     let app : App = App::new(fn() -> Val[Html] {
///       Val::constant(@html.div(id="focus-root", "Focus target"))
///     })
///     match app.mount_window(title="Focus", width=320, height=200) {
///       Some(host) => {
///         host.request_focus()
///         host.request_repaint()
///         host.close()
///         host.request_focus() // Safe no-op after close().
///         host.free()
///         host.request_focus() // Safe no-op after free().
///       }
///       None => ()
///     }
///   }
/// }
/// ```
pub fn WindowHost::request_focus(self : WindowHost) -> Unit {
  self.win.request_focus()
}

///|
/// Requests closing the native window (`win.close()` / `BK_window_close`).
///
/// Once closed, `is_open()` returns `false`. The window's `on_close` callback
/// returns `true` (closing is allowed, for both `close()` and the user's close
/// button). Closing the window does **not** free the host: call `free()`
/// afterwards to release the session, subscriptions and rendering resources
/// (or call `free()` directly to do both without an extra message-loop pump).
/// Calling `close()` after `free()` is a no-op on the null window handle.
///
/// When `close()` closes an open window it invokes the registered
/// `set_close_listener` closure once, right after the close request is issued.
pub fn WindowHost::close(self : WindowHost) -> Unit {
  if self.freed {
    return
  }
  let was_open = self.win.is_open()
  self.win.close()
  if was_open {
    notify_close_listener(self.close_listener)
  }
}

///|
/// Installs (`Some(listener)`) or removes (`None`) a closure invoked when the
/// hosted window becomes closed, for both close paths: a user close request
/// (dispatched from `pump()` through the native `on_close` callback) and an
/// explicit `WindowHost::close()` on an open window.
///
/// Semantics:
/// - Main/UI thread only, like every other `WindowHost` operation. The closure
///   runs synchronously at the point the close is observed.
/// - Fires once per transition from open to closed: repeated `close()` on an
///   already-closed window does not invoke it, and `free()` never invokes it.
/// - Setting a listener replaces the previous one; clearing with `None` never
///   invokes it. Both are no-ops after `free()`.
/// - Because the closure may run inside `pump()`, keep it tiny: set a flag,
///   signal a `@async.Cond`, and return. Do not pump, free the host, or block
///   from inside it.
///
/// Example:
/// ```mbt nocheck
/// let closed = Ref(false)
/// host.set_close_listener(Some(fn() { closed.val = true }))
/// ```
pub fn WindowHost::set_close_listener(
  self : WindowHost,
  listener : (() -> Unit)?,
) -> Unit {
  if !self.freed {
    self.close_listener.val = listener
  }
}

///|
/// Releases all resources owned by this host. Idempotent and safe to call after
/// the user closed the window, after `close()`, or more than once.
///
/// Order of teardown:
/// 1. Frees the native `Window` (dropping its callbacks first) and frees the kit
///    `Context` (forgetting its host callbacks first).
/// 2. Frees the root `Frame` node tree, including its child `custom` canvas node.
/// 3. Calls `session.free()` on the owned session (runs `elmish` subscription
///    disposal hooks, releases canvas painter registrations and frees the
///    native input island host, its controls and raster).
/// 4. Calls `@kit.text_sync()` so any background font-index thread finishes
///    before a short-lived program exits (long-running apps never need it).
///
/// Afterwards `pump()` is a no-op, `is_open()` returns `false` and `frames()`
/// returns `0`; any registered close listener is cleared without being invoked.
/// The `Session` previously returned by `session()` is now freed —
/// do not use it. Note `free()` frees the session without closing any shared
/// global runtime timers belonging to other sessions (use `reset_runtime()`
/// between isolated headless tests when needed).
pub fn WindowHost::free(self : WindowHost) -> Unit {
  if self.freed {
    return
  }
  self.freed = true
  self.close_listener.val = None
  let _ = self.win.free()
  let _ = self.ctx.free()
  let _ = self.frame.free()
  self.session.free()
  @kit.text_sync()
}
