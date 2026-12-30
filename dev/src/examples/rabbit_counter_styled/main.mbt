// Styled counter: typed `@style.Style` builders, hover/active state overlays,
// layout through crater-layout and painting through the kit raster.
// CLI: `--screenshot FILE` / `--storyboard DIR` / `--size WxH` (shared
// demo support), or `--out FILE [--clicks N]` for a legacy PPM dump.

using @ui {type Html, type Val}
using @html {button, div, span}
using @style {type Style, type Color, type Edge, type Border, type Justify, type Align, type TextAlign}

///|
priv enum Msg {
  Inc
  Dec
}

///|
fn card_style() -> Style {
  Style::new()
    .flex_col()
    .gap(12.0)
    .padding(Edge::all(16.0))
    .bg(Color::hex("#1e1e2e").unwrap())
    .radius(12.0)
    .hover(Style::new().bg(Color::hex("#232336").unwrap()))
}

///|
fn title_style() -> Style {
  Style::new()
    .font_size(22.0)
    .bold()
    .fg(Color::hex("#cdd6f4").unwrap())
}

///|
fn count_style() -> Style {
  Style::new()
    .font_size(48.0)
    .bold()
    .fg(Color::hex("#89b4fa").unwrap())
    .text_align(TextAlign::Center)
}

///|
fn button_style() -> Style {
  Style::new()
    .padding(Edge::xy(14.0, 8.0))
    .bg(Color::hex("#45475a").unwrap())
    .fg(Color::hex("#ffffff").unwrap())
    .border(Border::new(1.0, Color::hex("#585b70").unwrap()).radius(6.0))
    .hover(Style::new().bg(Color::hex("#585b70").unwrap()))
    .active(Style::new().bg(Color::hex("#313244").unwrap()))
}

///|
fn counter() -> Val[Html] {
  let (count, emit) = @ui.create_pure_state(0, update=fn(count : Int, msg : Msg) -> Int {
    match msg {
      Inc => count + 1
      Dec => count - 1
    }
  })
  count.view(fn(n : Int) -> Html {
    div(style=card_style(), [
      span(style=title_style(), "Counter"),
      span(style=count_style(), n.to_string()),
      div(style=Style::new().flex_row().gap(8.0).justify(Justify::Start).align(Align::Center), [
        button(id="inc", style=button_style(), on_click=emit(Inc), "+"),
        button(id="dec", style=button_style(), on_click=emit(Dec), "-"),
      ]),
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
  let _ = s.hover("inc")
  let _ = s.shot("01-hover-inc")
  let _ = s.click("inc")
  let _ = s.click("inc")
  let _ = s.shot("02-after-inc")
  let _ = s.click("dec")
  let _ = s.shot("03-after-dec")
}

///|
fn main {
  let app = @ui.new(counter)
  match @support.arg_value("--out") {
    Some(_) => {
      ignore(@font_inter.install())
      ignore(@icons_blender.install())
      let session = app.mount_headless(width=320, height=220)
      let clicks = int_arg("--clicks")
      for i = 0; i < clicks; i = i + 1 {
        match session.bounds_by_text("-") {
          Some((x, y, w, h)) => {
            let _ = session.click(x + w / 2.0, y + h / 2.0)
          }
          None => ()
        }
      }
      let px = session.pixels().unwrap()
      let path = @support.save_pixels_ppm(px, 320, 220, "rabbit_counter_styled.ppm")
      println(
        "rabbit_counter_styled: clicks=" +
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
        height=220,
        story=story,
      )
  }
}
