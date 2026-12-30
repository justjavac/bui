// HUD Shell: a desktop taskbar dressed as a heads-up display, on BUI.
// Port of upstream `demos/src/bin/hud.rs` to `@ui` typed `Style`, `Fx` shaders,
// `kit_canvas` minimap, virtual-clock storyboard and `--frames` stills.

// ---- Safe desktop-shell bridge (opt-in; DOM HUD is the primary surface) ------
// Upstream `hud` draws its own toast cards, tray readout and progress bars in
// HTML (its "Shell" is the HUD desktop shell). OS shell entry points below
// always check `Shell::features()` bits and an `allow_os` gate before touching
// desktop notifications / tray / window progress, so headless and test runs
// never create shell windows, tray icons or toast balloons.

fn bridge_os_notify(
  head : String,
  title : String,
  sub : String,
  allow_os : Bool,
) -> Int {
  let f = @ext.Shell::features()
  if !allow_os || !f.notify() {
    return 0
  }
  @ext.Shell::notify(title, head + " · " + sub)
}

fn bridge_os_tray(tooltip : String, allow_os : Bool) -> Bool {
  if !allow_os || !@ext.Shell::features().tray() {
    return false
  }
  match @ext.Shell::tray(tooltip=tooltip) {
    Some(t) => {
      let _ = t.free()
      true
    }
    None => false
  }
}

fn bridge_os_progress(
  win : @kit.Window?,
  fraction : Double,
  allow_os : Bool,
) -> Bool {
  if !allow_os || win is None || !@ext.Shell::features().progress() {
    return false
  }
  match win {
    Some(w) =>
      @ext.Shell::set_progress(
        w,
        @kit.ProgressState::Normal,
        clamp_d(fraction, 0.0, 1.0),
      )
    None => false
  }
}

// ---- TEA update & subscriptions ---------------------------------------------

fn update(m : Model, msg : Msg) -> (Model, @cmd.Cmd) {
  let now = @demos.now()
  let m1 = reduce(m, msg, now)
  let ts = prune_toasts(m1.toasts, now)
  let m2 = { ..m1, now_s: now, toasts: ts }
  // OS desktop notifications are opt-in only; HUD toasts in DOM always render.
  let allow_os = false
  if m2.toast_n > m.toast_n && m2.toasts.length() > 0 {
    let newest = m2.toasts[m2.toasts.length() - 1]
    let _ = bridge_os_notify(
      newest.head,
      newest.title,
      newest.sub,
      allow_os,
    )
  }
  (m2, @cmd.none)
}

fn subscriptions(_m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  @sub.batch([
    @sub.on_animation_frame(@cmd.Emit(fn(_ts : Double) { emit(Frame) })),
    @sub.on_key_down(@cmd.Emit(fn(k : @common.Keyboard) { emit(Key(k.key())) })),
  ])
}

fn hud_app() -> @ui.App {
  let sfx = screen_fx()
  let mfx = minimap_fx()
  let map_cache = MinimapCache::new()
  @ui.elmish(
    model=initial_model(),
    view=fn(m, emit) { hud_view(m, emit, sfx, mfx, map_cache) },
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions=subscriptions,
  )
}

// ---- storyboard --------------------------------------------------------------

/// Mirrors upstream `storyboard` stages and step timings verbatim: 11 stage
/// groups, 34 PNG frames total (<= 35 budget).
fn story(s : @demos.Story) -> Unit {
  s.play("00-enter", [0, 200, 500, 1200])
  let _ = s.hover_at(5.0, 5.0)
  let _ = s.key("s")
  s.play("01-launcher", [0, 80, 300])
  let _ = s.key("Down")
  let _ = s.key("Down")
  let _ = s.key("Return")
  s.play("02-launch-mail", [0, 120, 260, 700])
  let _ = s.hover("slot0")
  s.play("03-hover-slot", [0, 200])
  let _ = s.click("slot0")
  s.play("04-click-terminal", [0, 120, 700])
  let _ = s.context_click("slot4")
  s.play("05-right-click", [0, 100, 400])
  let _ = s.key("Down")
  s.play("06-down", [0, 150])
  let _ = s.key("Return")
  s.play("07-new-window", [0, 200, 800])
  let _ = s.click("goal0")
  s.play("08-goal", [0, 200, 800])
  let _ = s.key("w")
  let _ = s.key("Tab")
  s.play("09-tab-signal", [0, 300, 900])
  let _ = s.key("Escape")
  s.play("10-escape", [0, 100, 400, 5000])
}

fn main {
  let _ = bridge_os_tray("VANTA//OS", false)
  let _ = bridge_os_progress(None, 0.0, false)
  @demos.run_app(
    hud_app(),
    title="BUI · HUD Shell",
    width=1600,
    height=900,
    theme=demo_theme(),
    story=story,
    frames=render_frames,
  )
}
