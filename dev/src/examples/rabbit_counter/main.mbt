// Rabbit counter, unstyled: a 1:1 port of the rabbita 0.18.0 counter example
// (only the package names changed: `@rabbita` -> `@ui`, `rabbita/html` ->
// `@html`). Run with no arguments for a window, `--out FILE [--clicks N]`
// for a PPM screenshot, or `--screenshot FILE` / `--storyboard DIR` /
// `--size WxH` through the shared demo support package.

using @ui {type Html, type Val}
using @html {button, div, h1}

///|
priv enum Msg {
  Inc
  Dec
}

///|
fn counter() -> Val[Html] {
  let (count, emit) = @ui.create_pure_state(0, update=fn(count, msg) {
    match msg {
      Inc => count + 1
      Dec => count - 1
    }
  })
  count.view(count => {
    div([
      h1(count.to_string()),
      button(on_click=emit(Inc), "+"),
      button(on_click=emit(Dec), "-"),
    ])
  })
}

///|
fn int_arg(name : String) -> Int {
  match @support.arg_value(name) {
    Some(v) => {
      if v.is_empty() {
        return 0
      }
      let mut n = 0L
      for c in v {
        let d = c.to_int() - 48
        if d < 0 || d > 9 {
          return 0
        }
        n = n * 10L + d.to_int64()
        if n > 2147483647L {
          return 0
        }
      }
      n.to_int()
    }
    None => 0
  }
}

///|
fn story(s : @demos.Story) -> Unit {
  let _ = s.shot("00-initial")
  let _ = s.click_by_text("+")
  let _ = s.shot("01-after-inc")
  let _ = s.click_by_text("+")
  let _ = s.click_by_text("+")
  let _ = s.shot("02-after-three-incs")
  let _ = s.click_by_text("-")
  let _ = s.shot("03-after-dec")
}

///|
fn main {
  let app = @ui.new(counter)
  match @support.arg_value("--out") {
    Some(_) => {
      ignore(@font_inter.install())
      ignore(@icons_blender.install())
      let session = app.mount_headless(width=320, height=180)
      let clicks = int_arg("--clicks")
      for i = 0; i < clicks; i = i + 1 {
        match session.bounds_by_text("+") {
          Some((x, y, w, h)) => {
            let _ = session.click(x + w / 2.0, y + h / 2.0)
          }
          None => ()
        }
      }
      let px = session.pixels().unwrap()
      let path = @support.save_pixels_ppm(px, 320, 180, "rabbit_counter.ppm")
      println(
        "rabbit_counter: clicks=" +
        clicks.to_string() +
        " text=" +
        session.texts().join(",") +
        " out=" +
        path,
      )
      session.free()
      @kit.text_sync()
    }
    None =>
      @demos.run_app(
        app,
        title="Counter",
        width=320,
        height=180,
        story=story,
      )
  }
}
