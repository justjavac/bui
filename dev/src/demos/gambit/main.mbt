// Gambit: a noir chess collage rendered by two GPU passes (raymarched scene into
// an 800x450 render target, then a full-resolution halftone/sparkle composite that
// samples it). Port of upstream demos/src/bin/gambit.rs. A click anywhere is a move.

const IMPACT : Double = 0.34

const SCENE_W : Int = 800

const SCENE_H : Int = 450

fn slam(age : Double) -> Double {
  if age < 0.0 {
    return 0.0
  }
  if age < 0.22 {
    let u = age / 0.22
    return 0.45 * (1.0 - (1.0 - u) * (1.0 - u))
  }
  let a = age - 0.22
  0.45 * @math.exp(-a * 3.2) * @math.cos(a * 13.0) -
  0.35 * @math.exp(-a * 2.4) * @math.sin((a * 13.0).min(@math.PI))
}

fn settle(age : Double) -> Double {
  if age < 0.0 {
    0.0
  } else {
    1.0 - @math.exp(-age * 1.6)
  }
}

fn topple(age : Double) -> Double {
  if age < IMPACT {
    return 0.0
  }
  let a = age - IMPACT
  let d = (a / 0.42).clamp(min=0.0, max=1.0)
  let down = d * d
  let b = (a - 0.42).max(0.0)
  let bounce = 0.12 * @math.exp(-b * 7.0) * @math.sin(b * 16.0).abs()
  (down - bounce) * (1.0 - @demos.smoothstep(4.0, 5.6, a))
}

fn set_turn(u : Array[Double], c_slot : Int, s_slot : Int, angle : Double) -> Unit {
  u[c_slot] = @math.cos(angle)
  u[s_slot] = @math.sin(angle)
}

fn pose_at(t : Double, age : Double) -> Array[Double] {
  let u = Array::make(N_SLOTS, 0.0)
  let since = if age >= IMPACT { age - IMPACT } else { -1.0 }
  u[S_T] = t
  u[S_SHOCK] = since
  u[S_FLASH] = if since >= 0.0 { @math.exp(-since * 7.0) } else { 0.0 }
  let slm = slam(age)
  u[S_QX] = -0.5
  u[S_QY] = 1.55 + 0.1 * @math.sin(t * 0.55) + slm
  u[S_QZ] = -1.55
  set_turn(u, S_QC, S_QS, 0.17 + 0.03 * @math.sin(t * 0.4) - 0.08 * slm)
  set_turn(u, S_QYC, S_QYS, t * 0.12)
  let sw = 0.12 * @math.sin(t * 0.7)
  set_turn(u, S_HC, S_HS, sw)
  set_turn(u, S_HPC, S_HPS, 2.6 + sw * 0.5)
  set_turn(u, S_HYC, S_HYS, -t * 0.2)
  u[S_FY] = 3.85 + 0.15 * @math.sin(t * 0.3 + 1.0)
  set_turn(u, S_FC, S_FS, 1.9 + t * 0.05)
  let lean = 0.55 + 0.08 * @math.sin(t * 1.3)
  set_turn(u, S_BC, S_BS, lean + (1.3 - lean) * topple(age))
  let spin = t * 0.9 + 9.0 * settle(age)
  let chips = [
    (S_C0Y, S_C0C, S_C0S, S_C0YC, S_C0YS),
    (S_C1Y, S_C1C, S_C1S, S_C1YC, S_C1YS),
    (S_C2Y, S_C2C, S_C2S, S_C2YC, S_C2YS),
  ]
  for i = 0; i < chips.length(); i = i + 1 {
    let (y_slot, c_slot, s_slot, yc_slot, ys_slot) = chips[i]
    let f = i.to_double()
    u[y_slot] = 1.55 - 0.47 * f + 0.06 * @math.sin(t * 0.8 + f * 2.0)
    set_turn(u, c_slot, s_slot, 0.5 + 0.4 * f + 0.15 * @math.sin(t * 0.5 + f))
    set_turn(u, yc_slot, ys_slot, spin * (1.0 + 0.3 * f))
  }
  set_turn(u, S_CBC, S_CBS, t * 0.1)
  set_turn(u, S_GC, S_GS, 2.38 + 0.05 * @math.sin(t * 0.6))
  u[S_GBEND] = 0.1 * @math.sin(t * 0.5)
  u[S_KY] = 2.25 + 0.06 * @math.sin(t * 0.7)
  set_turn(u, S_KC, S_KS, t * 0.3)
  let lx = -0.55 + 0.35 * @math.sin(t * 0.17)
  let ly = 0.85
  let lz = -0.3
  let n = (lx * lx + ly * ly + lz * lz).sqrt()
  u[S_LX] = lx / n
  u[S_LY] = ly / n
  u[S_LZ] = lz / n
  let k = 1.0 - @demos.smoothstep(0.0, 4.0, t)
  let intro = k * k
  u[S_CX] = 0.3 + 0.3 * @math.sin(t * 0.09)
  u[S_CY] = 2.3 + 0.08 * @math.sin(t * 0.21) + 0.4 * intro
  u[S_CZ] = -7.0 + 0.3 * @math.sin(t * 0.06) - 2.2 * intro
  u[S_MARCH] = 72.0
  u[S_REFLECT] = 28.0
  u[S_SHADOWS] = 14.0
  u[S_BOUNCES] = 2.0
  u[S_TAPS] = 4.0
  u
}

fn move_age(moved : Double?, t : Double) -> Double {
  match moved {
    Some(m0) => t - m0
    None => -1.0
  }
}

fn shader_defines() -> String {
  let names = slot_names()
  let mut s = ""
  for i = 0; i < names.length(); i = i + 1 {
    s = s + "#define " + names[i] + " U[" + i.to_string() + "]\n"
  }
  s
}

fn scene_glsl() -> String {
  shader_defines() + NOISE + SCENE
}

fn composite_glsl() -> String {
  shader_defines() + NOISE + COMPOSITE
}

fn shaders() -> (@demos.Fx, @demos.Fx) {
  (
    @demos.Fx::new("gambit_scene", scene_glsl(), N_SLOTS, (12, 12, 12)),
    @demos.Fx::sampling("gambit", composite_glsl(), 1, N_SLOTS, (12, 12, 12)),
  )
}


#derive(Eq)
priv struct Model {
  moved : Double?
  now_s : Double
  reported : Bool
}

priv enum Msg {
  Frame
  Clicked
}

fn init_model() -> Model {
  { moved: None, now_s: @demos.now(), reported: false }
}

fn update(m : Model, msg : Msg) -> (Model, @cmd.Cmd) {
  match msg {
    Frame => {
      let t = @demos.now()
      ({ ..m, now_s: t, reported: m.reported || t > 1.0 }, @cmd.none)
    }
    Clicked => {
      let t = @demos.now()
      ({ ..m, moved: Some(t), now_s: t }, @cmd.none)
    }
  }
}

fn subscriptions(_m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  @sub.on_animation_frame(@cmd.Emit(fn(_ts : Double) { emit(Frame) }))
}

fn body_style() -> @style.Style {
  @style.Style::new()
    .relative()
    .width_dim(@style.Dim::pct(100.0))
    .height_dim(@style.Dim::pct(100.0))
    .margin(@style.Edge::all(0.0))
    .bg(@style.Color::hex("#050505").unwrap())
    .overflow(@style.Overflow::Hidden)
}

fn scene_style() -> @style.Style {
  @style.Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .width_dim(@style.Dim::pct(100.0))
    .height_dim(@style.Dim::pct(100.0))
}

fn demo_theme() -> @style.Theme {
  { ..@style.Theme::dark(), bg: @style.Color::hex("#050505").unwrap() }
}

fn view(
  m : Model,
  emit : @cmd.Emit[Msg],
  scene_fx : @demos.Fx,
  composite_fx : @demos.Fx,
  target_opt : @kit.Target?,
  fb_cache : FallbackCache
) -> @html.Html {
  let moved = m.moved
  let moved_attr = match moved {
    Some(v) => v.to_string()
    None => "none"
  }
  let attrs = @html.Attrs::build()
    .on_click(fn(_d) { emit(Clicked) })
    .data_set("moved", moved_attr)
  let scene = @demos.kit_canvas(
    "gambit-scene",
    fn(b, p) {
      let t = @demos.now()
      let age = move_age(moved, t)
      let f = pose_at(t, age)
      let target_id = match target_opt {
        Some(tg) => tg.id()
        None => 0
      }
      p.effect_to(b, target_id, scene_fx.id(), [], f)
      p.effect(
        b,
        composite_fx.id(),
        [target_id],
        f,
        fallback=fallback_image_for(fb_cache, t, age),
      )
    },
    style=scene_style(),
  )
  @html.body(style=body_style(), attrs=attrs, [scene])
}

fn gambit_app() -> @ui.App {
  let fb_cache = make_fallback_cache()
  let (scene_fx, composite_fx) = shaders()
  let target_opt = match @kit.Target::new(
    SCENE_W,
    SCENE_H,
    format=@kit.TargetFormat::Rgba16f,
  ) {
    Some(t) => Some(t)
    None =>
      @kit.Target::new(SCENE_W, SCENE_H, format=@kit.TargetFormat::Rgba8)
  }
  @ui.elmish(
    model=init_model(),
    view=fn(m, emit) { view(m, emit, scene_fx, composite_fx, target_opt, fb_cache) },
    update=fn(m, msg, _emit) { update(m, msg) },
    subscriptions=subscriptions,
  )
}

fn story(s : @demos.Story) -> Unit {
  let _ = s.shot("00-idle")
  let _ = s.click_at(640.0, 360.0)
  s.play("01-move", [0, 120, 220, 340, 500, 1200])
  let _ = s.click_at(300.0, 500.0)
  s.play("02-second-move", [0, 340, 900])
}

fn render_frames(dir : String) -> Unit {
  let _ = @demos.mkdir_all(dir)
  let (scene_fx, composite_fx) = shaders()
  let rt_opt = match @ext.RenderTarget::new(
    SCENE_W,
    SCENE_H,
    format=@kit.TargetFormat::Rgba16f,
  ) {
    Some(rt) => Some(rt)
    None =>
      @ext.RenderTarget::new(
        SCENE_W,
        SCENE_H,
        format=@kit.TargetFormat::Rgba8,
      )
  }
  let stills = [
    ("intro", pose_at(1.2, -1.0)),
    ("t09", pose_at(9.0, -1.0)),
    ("lift", pose_at(9.2, 0.2)),
    ("impact", pose_at(9.4, 0.4)),
    ("fallen", pose_at(10.3, 1.3)),
    ("after", pose_at(15.0, 6.0)),
  ]
  match @kit.Raster::new(1280, 720) {
    Some(r) => {
      r.set_alpha(true)
      for i = 0; i < stills.length(); i = i + 1 {
        let (name, f) = stills[i]
        r.clear(0, 0, 1280, 720)
        let mut drawn = false
        match rt_opt {
          Some(rt) => {
            let scene_ok = scene_fx.effect().draw_to(r, rt, floats=f)
            if scene_ok {
              drawn = composite_fx.effect().draw(
                r,
                0.0,
                0.0,
                1280.0,
                720.0,
                inputs=[rt.as_texture()],
                floats=f,
              )
            }
          }
          None => ()
        }
        if !drawn {
          draw_cpu_fallback_raster(r, 0.0, 0.0, 1280.0, 720.0, f)
        }
        match r.pixels() {
          Some(px) => {
            let _ = @demos.save_png(dir + "/" + name + ".png", 1280, 720, px)
          }
          None => ()
        }
      }
      let _ = r.free()
    }
    None => ()
  }
  match rt_opt {
    Some(rt) => rt.free()
    None => ()
  }
}

fn main {
  @demos.run_app(
    gambit_app(),
    title="BUI · Gambit",
    width=1280,
    height=720,
    theme=demo_theme(),
    story=story,
    frames=render_frames,
  )
}
