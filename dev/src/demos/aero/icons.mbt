// Icons drawn with the Painter on a 24-unit grid (stroke weight 1.8 units),
// and the play/pause cross-fade stack — 1:1 with upstream aero.rs `paint_ico`.

///|
priv enum Ico {
  Home
  Search
  Library
  Plus
  Play
  Pause
  Prev
  Next
  Shuffle
  Repeat
  Heart
  Check
  Download
  More
  Back
  Forward
  Bell
  Volume
  Device
  Sparkle
  Chevron
  Clock
  Queue
}

///|
fn paint_ico(k : Ico, b : @demos.RectF, p : @demos.Painter, c : @kit.Rgba) -> Unit {
  let s = b.w.min(b.h) / 24.0
  let ox = b.x + (b.w - 24.0 * s) / 2.0
  let oy = b.y + (b.h - 24.0 * s) / 2.0
  let at = fn(x : Double, y : Double) -> (Double, Double) { (ox + x * s, oy + y * s) }
  let w = 1.8 * s
  let bx = fn(x : Double, y : Double, ww : Double, hh : Double) -> @demos.RectF {
    @demos.RectF::new(ox + x * s, oy + y * s, ww * s, hh * s)
  }
  let tr = @demos.transparent()
  match k {
    Home => {
      p.line([at(3.5, 11.0), at(12.0, 3.8), at(20.5, 11.0)], c, w)
      p.line([at(6.0, 9.5), at(6.0, 20.0), at(18.0, 20.0), at(18.0, 9.5)], c, w)
    }
    Search => {
      p.oval(bx(4.0, 4.0, 13.0, 13.0), tr, c, w)
      p.line([at(15.0, 15.0), at(20.5, 20.5)], c, w)
    }
    Library => {
      p.line([at(5.0, 4.0), at(5.0, 20.0)], c, w)
      p.line([at(10.0, 4.0), at(10.0, 20.0)], c, w)
      p.line([at(14.0, 5.0), at(19.0, 19.5)], c, w)
    }
    Plus => {
      p.line([at(12.0, 5.0), at(12.0, 19.0)], c, w)
      p.line([at(5.0, 12.0), at(19.0, 12.0)], c, w)
    }
    Play => p.polygon([at(8.0, 4.5), at(20.0, 12.0), at(8.0, 19.5)], c)
    Pause => {
      p.quad(bx(6.0, 5.0, 4.2, 14.0), 1.2 * s, c, tr, 0.0)
      p.quad(bx(13.8, 5.0, 4.2, 14.0), 1.2 * s, c, tr, 0.0)
    }
    Prev => {
      p.polygon([at(19.0, 5.5), at(8.5, 12.0), at(19.0, 18.5)], c)
      p.quad(bx(5.0, 5.5, 2.6, 13.0), 1.0 * s, c, tr, 0.0)
    }
    Next => {
      p.polygon([at(5.0, 5.5), at(15.5, 12.0), at(5.0, 18.5)], c)
      p.quad(bx(16.4, 5.5, 2.6, 13.0), 1.0 * s, c, tr, 0.0)
    }
    Shuffle => {
      p.line([at(3.5, 7.0), at(8.0, 7.0), at(15.0, 17.0), at(19.0, 17.0)], c, w)
      p.line([at(3.5, 17.0), at(8.0, 17.0), at(15.0, 7.0), at(19.0, 7.0)], c, w)
      p.polygon([at(18.0, 4.0), at(21.5, 7.0), at(18.0, 10.0)], c)
      p.polygon([at(18.0, 14.0), at(21.5, 17.0), at(18.0, 20.0)], c)
    }
    Repeat => {
      p.line([at(4.5, 13.0), at(4.5, 8.0), at(17.0, 8.0)], c, w)
      p.line([at(19.5, 11.0), at(19.5, 16.0), at(7.0, 16.0)], c, w)
      p.polygon([at(16.0, 5.0), at(19.5, 8.0), at(16.0, 11.0)], c)
      p.polygon([at(8.0, 13.0), at(4.5, 16.0), at(8.0, 19.0)], c)
    }
    Heart => {
      let pts : Array[(Double, Double)] = []
      for i = 0; i < 28; i = i + 1 {
        let t = i.to_double() / 28.0 * (2.0 * @math.PI)
        let st = @math.sin(t)
        let x = 16.0 * st * st * st
        let y = 13.0 * @math.cos(t) -
          5.0 * @math.cos(2.0 * t) -
          2.0 * @math.cos(3.0 * t) -
          @math.cos(4.0 * t)
        pts.push(at(12.0 + x * 0.5, 11.5 - y * 0.5))
      }
      p.polygon(pts, c)
    }
    Check => p.line([at(6.0, 12.5), at(10.2, 16.5), at(18.0, 7.5)], c, w)
    Download => {
      p.line([at(12.0, 4.5), at(12.0, 16.0)], c, w)
      p.line([at(7.0, 11.5), at(12.0, 16.5), at(17.0, 11.5)], c, w)
      p.line([at(5.0, 20.0), at(19.0, 20.0)], c, w)
    }
    More => {
      for x in [5.0, 12.0, 19.0] {
        p.oval(bx(x - 1.7, 10.3, 3.4, 3.4), c, tr, 0.0)
      }
    }
    Back => p.line([at(14.5, 5.5), at(8.0, 12.0), at(14.5, 18.5)], c, w)
    Forward | Chevron => p.line([at(9.5, 5.5), at(16.0, 12.0), at(9.5, 18.5)], c, w)
    Bell => {
      p.line(
        [
          at(5.0, 17.0),
          at(6.5, 15.0),
          at(6.5, 10.5),
          at(8.0, 6.5),
          at(12.0, 4.5),
          at(16.0, 6.5),
          at(17.5, 10.5),
          at(17.5, 15.0),
          at(19.0, 17.0),
          at(5.0, 17.0),
        ],
        c,
        w,
      )
      p.line([at(10.0, 19.5), at(14.0, 19.5)], c, w)
    }
    Volume => {
      p.polygon(
        [
          at(3.5, 9.0),
          at(7.5, 9.0),
          at(12.5, 4.8),
          at(12.5, 19.2),
          at(7.5, 15.0),
          at(3.5, 15.0),
        ],
        c,
      )
      p.line([at(15.5, 9.0), at(16.8, 12.0), at(15.5, 15.0)], c, w)
      p.line([at(18.0, 6.0), at(20.5, 12.0), at(18.0, 18.0)], c, w)
    }
    Device => {
      p.quad(bx(3.5, 5.0, 17.0, 11.5), 2.0 * s, tr, c, w)
      p.line([at(8.0, 19.5), at(16.0, 19.5)], c, w)
    }
    Sparkle =>
      p.polygon(
        [
          at(12.0, 3.0),
          at(13.8, 10.2),
          at(21.0, 12.0),
          at(13.8, 13.8),
          at(12.0, 21.0),
          at(10.2, 13.8),
          at(3.0, 12.0),
          at(10.2, 10.2),
        ],
        c,
      )
    Clock => {
      p.oval(bx(3.5, 3.5, 17.0, 17.0), tr, c, w)
      p.line([at(12.0, 7.0), at(12.0, 12.0), at(15.5, 14.0)], c, w)
    }
    Queue => {
      p.line([at(4.0, 6.0), at(20.0, 6.0)], c, w)
      p.line([at(4.0, 12.0), at(14.0, 12.0)], c, w)
      p.line([at(4.0, 18.0), at(14.0, 18.0)], c, w)
      p.polygon([at(16.5, 10.0), at(21.0, 14.5), at(16.5, 19.0)], c)
    }
  }
}

///|
fn ico(
  id : String,
  kind : Ico,
  color : Int,
  size : Double,
  sc : Double,
  extra? : Style,
) -> @html.Html {
  let st = @style.Style::new()
    .width(size * sc)
    .height(size * sc)
    .pointer_events(false)
    .merge(extra.unwrap_or(@style.Style::new()))
  @demos.kit_canvas(id, fn(b, p) { paint_ico(kind, b, p, @demos.rgb(color)) }, style=st)
}

///|
fn swap_ico_style(on : Bool, sc : Double) -> Style {
  let st = @style.Style::new()
    .absolute()
    .left(0.0)
    .top(0.0)
    .opacity(if on { 1.0 } else { 0.0 })
    .scale(if on { 1.0 } else { 0.25 })
    .blur(if on { 0.0 } else { 4.0 * sc })
  let easing = @style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0)
  st.transition([
    @style.Transition::new("opacity", 220, easing=easing),
    @style.Transition::new("transform", 220, easing=easing),
    @style.Transition::new("filter", 220, easing=easing),
  ])
}

///|
fn play_pause(
  id_prefix : String,
  playing : Bool,
  color : Int,
  size : Double,
  sc : Double,
) -> @html.Html {
  @html.div(
    style=@style.Style::new()
      .relative()
      .width(size * sc)
      .height(size * sc)
      .pointer_events(false),
    [
      ico(id_prefix + "-play", Play, color, size, sc, extra=swap_ico_style(!playing, sc)),
      ico(id_prefix + "-pause", Pause, color, size, sc, extra=swap_ico_style(playing, sc)),
    ],
  )
}
