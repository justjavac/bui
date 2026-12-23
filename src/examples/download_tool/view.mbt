// Aurora Flow — high-craft download studio UI built with typed `@style` and
// `@html` (no CSS strings, no `<style>`). Fixed hero/input/filter/footer chrome
// with a scrollable task queue in between, so all controls stay reachable.

///|
using @style {type Style, type Color, type Edge}

///|
using @html {div, span, button, input}

///|
const SANS_FONT : String = "Segoe UI"

///|
const MONO_FONT : String = "Consolas"

///|
#derive(Eq)
enum BtnKind {
  Primary
  Neutral
  DangerSoft
  Ghost
  SegActive
  SegIdle
}

///|
fn rgb(r : Int32, g : Int32, b : Int32) -> Color {
  Color::rgb(r, g, b)
}

///|
fn rgba(r : Int32, g : Int32, b : Int32, a : Double) -> Color {
  Color::rgba(r, g, b, a)
}

///|
fn c_bg0() -> Color {
  rgb(9, 16, 29)
}

///|
fn c_bg1() -> Color {
  rgb(13, 24, 42)
}

///|
fn c_card() -> Color {
  rgb(17, 28, 47)
}

///|
fn c_card_hover() -> Color {
  rgb(22, 35, 58)
}

///|
fn c_well() -> Color {
  rgb(10, 18, 32)
}

///|
fn c_text() -> Color {
  rgb(238, 244, 255)
}

///|
fn c_text2() -> Color {
  rgb(167, 184, 212)
}

///|
fn c_muted() -> Color {
  rgb(112, 132, 165)
}

///|
fn c_cyan() -> Color {
  rgb(56, 189, 248)
}

///|
fn c_sky() -> Color {
  rgb(14, 165, 233)
}

///|
fn c_violet() -> Color {
  rgb(129, 140, 248)
}

///|
fn c_mint() -> Color {
  rgb(52, 211, 153)
}

///|
fn c_amber() -> Color {
  rgb(251, 191, 36)
}

///|
fn c_coral() -> Color {
  rgb(251, 113, 133)
}

///|
fn line_c() -> Color {
  rgba(118, 162, 230, 0.14)
}

///|
fn bdr(w : Double, c : Color) -> @style.Border {
  @style.Border::new(w, c)
}

///|
fn lin_grad(c0 : Color, c1 : Color) -> @style.Paint {
  @style.Paint::LinearGradient(90.0, [
    { offset: 0.0, color: c0 },
    { offset: 1.0, color: c1 },
  ])
}

///|
fn card_shadow() -> @style.Shadow {
  @style.Shadow::new(
    x=0.0,
    y=8.0,
    blur=24.0,
    spread=0.0,
    color=rgba(0, 0, 0, 0.32),
  )
}

// ---- Buttons ---------------------------------------------------------------

///|
fn btn_st(kind : BtnKind) -> Style {
  let base = Style::new()
    .height(32.0)
    .padding(Edge::xy(11.0, 0.0))
    .radius(9.0)
    .font_size(12.0)
    .bold()
    .font_family(SANS_FONT)
    .border_box()
    .shrink(0.0)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .white_space(@style.WhiteSpace::NoWrap)
    .disabled(Style::new().opacity(0.38))
    .transition([
      @style.Transition::new("background-color", 120),
      @style.Transition::new("border-color", 120),
    ])
  match kind {
    BtnKind::Primary =>
      base
      .bg_paint(lin_grad(c_sky(), c_cyan()))
      .fg(rgb(255, 255, 255))
      .border(bdr(1.0, rgba(56, 189, 248, 0.55)))
      .hover(Style::new().bg(c_cyan()))
    BtnKind::Neutral =>
      base
      .bg(rgb(28, 43, 68))
      .fg(c_text())
      .border(bdr(1.0, rgba(118, 162, 230, 0.24)))
      .hover(Style::new().bg(rgb(38, 58, 90)))
    BtnKind::DangerSoft =>
      base
      .bg(rgba(251, 113, 133, 0.09))
      .fg(rgb(253, 164, 175))
      .border(bdr(1.0, rgba(251, 113, 133, 0.24)))
      .hover(Style::new().bg(rgba(251, 113, 133, 0.2)))
    BtnKind::Ghost =>
      base
      .bg(rgba(0, 0, 0, 0.0))
      .fg(c_text2())
      .border(bdr(1.0, rgba(0, 0, 0, 0.0)))
      .hover(Style::new().bg(rgba(118, 162, 230, 0.1)).fg(c_text()))
    BtnKind::SegActive =>
      base
      .height(26.0)
      .bg(rgba(56, 189, 248, 0.16))
      .fg(c_cyan())
      .border(bdr(1.0, rgba(56, 189, 248, 0.32)))
      .hover(Style::new().bg(rgba(56, 189, 248, 0.22)))
    BtnKind::SegIdle =>
      base
      .height(26.0)
      .bg(rgba(0, 0, 0, 0.0))
      .fg(c_muted())
      .border(bdr(1.0, rgba(0, 0, 0, 0.0)))
      .hover(Style::new().fg(c_text()).bg(rgba(118, 162, 230, 0.08)))
  }
}

///|
fn btn(
  id : String,
  label : String,
  cmd : @cmd.Cmd,
  kind : BtnKind,
  enabled? : Bool,
) -> @ui.Html {
  button(
    id=id,
    on_click=cmd,
    disabled=!(enabled.unwrap_or(true)),
    style=btn_st(kind),
    label,
  )
}

///|
fn big_cta_st() -> Style {
  Style::new()
    .height(40.0)
    .padding(Edge::xy(20.0, 0.0))
    .radius(11.0)
    .font_size(13.0)
    .bold()
    .font_family(SANS_FONT)
    .bg_paint(lin_grad(c_sky(), c_cyan()))
    .fg(rgb(255, 255, 255))
    .border(bdr(1.0, rgba(56, 189, 248, 0.6)))
    .shadow(@style.Shadow::new(x=0.0, y=4.0, blur=18.0, spread=0.0, color=rgba(14, 165, 233, 0.28)))
    .border_box()
    .shrink(0.0)
    .flex_row()
    .align(@style.Align::Center)
    .justify(@style.Justify::Center)
    .white_space(@style.WhiteSpace::NoWrap)
    .hover(Style::new().bg(c_cyan()))
    .transition([@style.Transition::new("background-color", 120)])
}

// ---- Input styles ----------------------------------------------------------

///|
fn input_base_st() -> Style {
  Style::new()
    .bg(c_well())
    .fg(c_text())
    .font_size(12.0)
    .font_family(SANS_FONT)
    .border(bdr(1.0, rgba(118, 162, 230, 0.2)))
    .radius(10.0)
    .padding(Edge::xy(10.0, 5.0))
    .border_box()
    .focus(Style::new().border(bdr(1.5, rgba(56, 189, 248, 0.85))))
    .transition([@style.Transition::new("border-color", 150)])
}

// ---- Hero header -----------------------------------------------------------

///|
fn speed_parts(bps : Double) -> (String, String) {
  if bps < 1024.0 {
    return (bps.to_int().to_string(), "B/s")
  }
  let kb = bps / 1024.0
  if kb < 1024.0 {
    return (fmt_fixed1(kb), "KB/s")
  }
  let mb = kb / 1024.0
  if mb < 1024.0 {
    return (fmt_fixed1(mb), "MB/s")
  }
  (fmt_fixed1(mb / 1024.0), "GB/s")
}

///|
fn draw_sparkline(
  r : @kit.Raster,
  x : Double,
  y : Double,
  w : Double,
  h : Double,
  hist : Array[Double],
  area_c : @kit.Rgba,
  line_c : @kit.Rgba,
  draw_bg : Bool,
) -> Unit {
  if draw_bg {
    r.fill_rect(x, y, w, h, @kit.Rgba::rgb(0.04, 0.07, 0.12))
  }
  // Faint horizontal guide lines (25%, 50%, 75%).
  for k in 1..<4 {
    let gy = y + h * k.to_double() / 4.0
    r.line(x + 2.0, gy, x + w - 2.0, gy, 1.0, @kit.Rgba::new(0.4, 0.6, 0.85, 0.14))
  }
  let n = hist.length()
  if n >= 2 {
    let mut peak = 0.0
    for v in hist {
      if v > peak {
        peak = v
      }
    }
    let scale_max = if peak > 0.0 { peak * 1.18 } else { 1.0 }
    let pts : Array[(Double, Double)] = []
    for i = 0; i < n; i = i + 1 {
      let px = x + i.to_double() / (n - 1).to_double() * (w - 6.0) + 3.0
      let py = y + h - 4.0 - (hist[i] / scale_max) * (h - 8.0)
      pts.push((px, py))
    }
    let poly = pts.copy()
    let last_pt = pts[pts.length() - 1]
    poly.push((last_pt.0, y + h - 2.0))
    poly.push((pts[0].0, y + h - 2.0))
    r.polygon(poly, area_c)
    for i = 0; i < pts.length() - 1; i = i + 1 {
      let (x0, y0) = pts[i]
      let (x1, y1) = pts[i + 1]
      r.line(x0, y0, x1, y1, 2.0, line_c)
    }
    r.circle(last_pt.0, last_pt.1, 2.6, 0.0, line_c)
  }
}

///|
fn brand_mark() -> @ui.Html {
  div(
    style=Style::new()
      .width(40.0)
      .height(40.0)
      .radius(12.0)
      .bg_paint(@style.Paint::LinearGradient(135.0, [
        { offset: 0.0, color: c_cyan() },
        { offset: 1.0, color: c_violet() },
      ]))
      .overflow(@style.Overflow::Hidden)
      .shrink(0.0),
    [
      @ui.canvas(
        "brand-arrow",
        fn(r : @kit.Raster, x : Double, y : Double, w : Double, h : Double) {
          let cx = x + w / 2.0
          let col = @kit.Rgba::rgb(1.0, 1.0, 1.0)
          r.line(cx, y + h * 0.24, cx, y + h * 0.64, 2.6, col)
          r.line(cx - w * 0.17, y + h * 0.47, cx, y + h * 0.64, 2.6, col)
          r.line(cx + w * 0.17, y + h * 0.47, cx, y + h * 0.64, 2.6, col)
          r.line(cx - w * 0.21, y + h * 0.77, cx + w * 0.21, y + h * 0.77, 2.6, col)
        },
        style=Style::new().width(40.0).height(40.0),
      ),
    ],
  )
}

///|
fn hero_view(m : Model) -> @ui.Html {
  let mut total_speed = 0.0
  let mut active_n = 0
  for t in m.tasks {
    if t.status == RowStatus::Downloading {
      total_speed = total_speed + t.speed_bps
      active_n = active_n + 1
    } else if row_can_pause(t.status) {
      active_n = active_n + 1
    }
  }
  let (num_s, unit_s) = speed_parts(total_speed)
  div(
    style=Style::new()
      .flex_row()
      .align(@style.Align::Center)
      .justify(@style.Justify::SpaceBetween)
      .height(58.0)
      .shrink(0.0)
      .gap(12.0),
    [
      div(
        style=Style::new().flex_row().align(@style.Align::Center).gap(12.0).min_width(0.0),
        [
          brand_mark(),
          div(style=Style::new().flex_col().gap(3.0), [
            span(
              style=Style::new().font_size(21.0).bold().fg(c_text()).letter_spacing(0.2),
              "Aurora Flow",
            ),
            span(
              style=Style::new().font_size(11.0).fg(c_muted()).white_space(@style.WhiteSpace::NoWrap),
              "Pure MoonBit coroutine engine  ·  HTTP Range & If-Range  ·  " +
              active_n.to_string() +
              " active",
            ),
          ]),
        ],
      ),
      div(
        style=Style::new()
          .flex_row()
          .align(@style.Align::Center)
          .gap(12.0)
          .padding(Edge::xy(14.0, 6.0))
          .bg(rgba(14, 25, 44, 0.9))
          .border(bdr(1.0, rgba(56, 189, 248, 0.24)))
          .radius(14.0)
          .shrink(0.0)
          .height(58.0)
          .border_box(),
        [
          div(style=Style::new().flex_col().gap(1.0), [
            span(
              style=Style::new().font_size(9.0).bold().fg(c_muted()).letter_spacing(1.2),
              "AGGREGATE SPEED",
            ),
            div(style=Style::new().flex_row().align(@style.Align::Center).gap(5.0), [
              span(
                style=Style::new().font_family(MONO_FONT).font_size(23.0).bold().fg(c_cyan()),
                num_s,
              ),
              span(
                style=Style::new().font_family(MONO_FONT).font_size(11.0).fg(c_text2()),
                unit_s,
              ),
            ]),
          ]),
          @ui.canvas(
            "hero-sparkline",
            fn(r : @kit.Raster, x : Double, y : Double, w : Double, h : Double) {
              draw_sparkline(
                r,
                x,
                y,
                w,
                h,
                m.global_hist,
                @kit.Rgba::rgb(0.11, 0.3, 0.42),
                @kit.Rgba::rgb(0.22, 0.74, 0.97),
                false,
              )
            },
            style=Style::new().width(132.0).height(40.0),
          ),
        ],
      ),
    ],
  )
}

// ---- Capture and settings card ---------------------------------------------

///|
fn capture_card(m : Model, emit : @cmd.Emit[Msg]) -> @ui.Html {
  div(
    style=Style::new()
      .flex_col()
      .gap(10.0)
      .padding(Edge::all(12.0))
      .bg(c_card())
      .border(bdr(1.0, line_c()))
      .radius(15.0)
      .shadow(card_shadow())
      .shrink(0.0),
    [
      div(style=Style::new().flex_row().align(@style.Align::Center).gap(10.0), [
        input(
          id="url-input",
          input_type=@html.InputType::Text,
          value=m.url_input,
          placeholder="Paste http:// or https:// link, press Enter to add (Ctrl+V to paste)",
          on_input=@cmd.Emit(fn(s : String) -> @cmd.Cmd { emit(Msg::UrlInput(s)) }),
          attrs=@html.Attrs::build()
            .on_focus(fn(_ev) { emit(Msg::InputFocus(Some("url"))) })
            .on_blur(fn(_ev) { emit(Msg::InputFocus(None)) })
            .on_key("keydown", @cmd.Emit(fn(k : @common.Keyboard) -> @cmd.Cmd {
              if k.key() == "Enter" || k.key() == "Return" {
                emit(Msg::UrlKey(k.key()))
              } else {
                @cmd.none
              }
            })),
          style=input_base_st()
            .font_family(MONO_FONT)
            .font_size(12.5)
            .height(40.0)
            .width_dim(@style.Dim::px(0.0))
            .min_width(0.0)
            .grow(1.0)
            .shrink(1.0),
        ),
        button(
          id="btn-add",
          on_click=emit(Msg::AddUrl),
          style=big_cta_st(),
          "Add Download",
        ),
      ]),
      div(style=Style::new().flex_row().align(@style.Align::Center).gap(8.0), [
        span(
          style=Style::new().fg(c_muted()).font_size(10.0).bold().letter_spacing(0.8).shrink(0.0),
          "SAVE TO",
        ),
        input(
          id="dir-input",
          input_type=@html.InputType::Text,
          value=m.dir,
          on_input=@cmd.Emit(fn(s : String) -> @cmd.Cmd { emit(Msg::DirInput(s)) }),
          attrs=@html.Attrs::build()
            .on_focus(fn(_ev) { emit(Msg::InputFocus(Some("dir"))) })
            .on_blur(fn(_ev) { emit(Msg::InputFocus(None)) }),
          style=input_base_st()
            .height(30.0)
            .font_size(11.5)
            .width_dim(@style.Dim::px(0.0))
            .min_width(0.0)
            .grow(1.0)
            .shrink(1.0),
        ),
        span(
          style=Style::new().fg(c_muted()).font_size(10.0).bold().letter_spacing(0.8).shrink(0.0).margin(Edge::trbl(0.0, 4.0, 0.0, 4.0)),
          "LIMIT",
        ),
        input(
          id="limit-input",
          input_type=@html.InputType::Text,
          value=m.limit_text,
          on_input=@cmd.Emit(fn(s : String) -> @cmd.Cmd { emit(Msg::LimitInput(s)) }),
          attrs=@html.Attrs::build()
            .on_focus(fn(_ev) { emit(Msg::InputFocus(Some("limit"))) })
            .on_blur(fn(_ev) { emit(Msg::InputFocus(None)) }),
          style=input_base_st()
            .height(30.0)
            .font_family(MONO_FONT)
            .font_size(12.0)
            .text_align(@style.TextAlign::Center)
            .width(54.0)
            .min_width(54.0)
            .shrink(0.0),
        ),
        span(
          style=Style::new().fg(c_muted()).font_size(11.0).shrink(0.0),
          "MB/s",
        ),
        btn("btn-open-dir", "Open Folder", emit(Msg::OpenFolder), BtnKind::Neutral),
        btn("btn-samples", "Sample Preview", emit(Msg::LoadSamples), BtnKind::Neutral),
      ]),
    ],
  )
}

// ---- Filter bar ------------------------------------------------------------

///|
fn filter_id(f : FilterTab) -> String {
  match f {
    FilterTab::All => "filter-all"
    FilterTab::Active => "filter-active"
    FilterTab::Paused => "filter-paused"
    FilterTab::Done => "filter-done"
    FilterTab::Failed => "filter-failed"
  }
}

///|
fn filter_bar(m : Model, emit : @cmd.Emit[Msg]) -> @ui.Html {
  let mut active_n = 0
  let mut paused_n = 0
  let mut done_n = 0
  let mut failed_n = 0
  for t in m.tasks {
    if task_matches_filter(t, FilterTab::Active) {
      active_n = active_n + 1
    }
    if t.status == RowStatus::Paused {
      paused_n = paused_n + 1
    }
    if t.status == RowStatus::Completed {
      done_n = done_n + 1
    }
    if task_matches_filter(t, FilterTab::Failed) {
      failed_n = failed_n + 1
    }
  }
  let tabs : Array[(FilterTab, String, Int)] = [
    (FilterTab::All, "All", m.tasks.length()),
    (FilterTab::Active, "Active", active_n),
    (FilterTab::Paused, "Paused", paused_n),
    (FilterTab::Done, "Done", done_n),
    (FilterTab::Failed, "Failed", failed_n),
  ]
  div(
    style=Style::new()
      .flex_row()
      .align(@style.Align::Center)
      .justify(@style.Justify::SpaceBetween)
      .height(32.0)
      .shrink(0.0)
      .gap(10.0),
    [
      div(
        style=Style::new()
          .flex_row()
          .align(@style.Align::Center)
          .gap(2.0)
          .padding(Edge::all(3.0))
          .bg(rgba(9, 15, 27, 0.85))
          .border(bdr(1.0, line_c()))
          .radius(11.0)
          .height(32.0)
          .border_box()
          .shrink(0.0),
        tabs.map(fn(item) {
          let (f, label, n) = item
          let kind = if m.filter == f {
            BtnKind::SegActive
          } else {
            BtnKind::SegIdle
          }
          btn(
            filter_id(f),
            label + " (" + n.to_string() + ")",
            emit(Msg::SetFilter(f)),
            kind,
          )
        }),
      ),
      div(style=Style::new().flex_row().align(@style.Align::Center).gap(6.0).shrink(0.0), [
        btn(
          "btn-pause-all",
          if active_n > 0 { "Pause All" } else if paused_n > 0 { "Resume All" } else { "Pause All" },
          emit(Msg::TogglePauseAll),
          BtnKind::Ghost,
          enabled=active_n > 0 || paused_n > 0,
        ),
        btn(
          "btn-clear-done",
          "Clear Done",
          emit(Msg::ClearCompleted),
          BtnKind::Neutral,
          enabled=done_n > 0,
        ),
      ]),
    ],
  )
}

// ---- Task rows -------------------------------------------------------------

///|
fn file_badge_spec(t : TaskItem) -> (String, Color, Color) {
  let name = lower_ascii(t.filename)
  let parts = name.split(".")
  let mut ext = ""
  // last segment is extension (split collects array)
  let arr : Array[String] = []
  for p in parts {
    arr.push(p.to_owned())
  }
  if arr.length() >= 2 {
    ext = arr[arr.length() - 1]
  }
  if name.has_suffix(".tar.zst") || ext == "zst" || ext == "tar" || ext == "gz" {
    return ("ZST", rgba(129, 140, 248, 0.16), rgb(165, 180, 252))
  }
  if ext == "zip" || ext == "7z" || ext == "rar" || ext == "xz" {
    return ("ZIP", rgba(129, 140, 248, 0.16), rgb(165, 180, 252))
  }
  if ext == "iso" || ext == "img" || ext == "dmg" {
    return ("ISO", rgba(56, 189, 248, 0.16), rgb(125, 211, 252))
  }
  if ext == "exe" || ext == "msi" || ext == "bin" || ext == "appimage" {
    return ("APP", rgba(251, 191, 36, 0.15), rgb(252, 211, 77))
  }
  if ext == "mp4" || ext == "mkv" || ext == "mov" || ext == "webm" {
    return ("VID", rgba(244, 114, 182, 0.15), rgb(249, 168, 212))
  }
  ("FILE", rgba(52, 211, 153, 0.14), rgb(110, 231, 183))
}

///|
fn pill_spec(st : RowStatus) -> (Color, Color, Color) {
  match st {
    RowStatus::Downloading => (rgba(56, 189, 248, 0.13), c_cyan(), c_cyan())
    RowStatus::Connecting | RowStatus::Queued =>
      (rgba(165, 180, 252, 0.12), rgb(165, 180, 252), rgb(165, 180, 252))
    RowStatus::Paused => (rgba(251, 191, 36, 0.13), c_amber(), c_amber())
    RowStatus::Completed => (rgba(52, 211, 153, 0.13), c_mint(), c_mint())
    RowStatus::Failed => (rgba(251, 113, 133, 0.14), c_coral(), c_coral())
    RowStatus::Canceled => (rgba(112, 132, 165, 0.16), c_text2(), c_muted())
  }
}

///|
fn status_pill(st : RowStatus) -> @ui.Html {
  let (bgc, fgc, dotc) = pill_spec(st)
  div(
    style=Style::new()
      .flex_row()
      .align(@style.Align::Center)
      .gap(6.0)
      .padding(Edge::xy(8.0, 3.0))
      .radius(9.0)
      .bg(bgc)
      .shrink(0.0),
    [
      div(style=Style::new().width(5.0).height(5.0).radius(3.0).bg(dotc).shrink(0.0), [
        @html.nothing,
      ]),
      span(
        style=Style::new().fg(fgc).font_size(10.0).bold().letter_spacing(0.5).white_space(@style.WhiteSpace::NoWrap),
        status_label(st),
      ),
    ],
  )
}

///|
fn bar_paint_for(st : RowStatus) -> @style.Paint {
  match st {
    RowStatus::Downloading => lin_grad(c_sky(), c_violet())
    RowStatus::Connecting | RowStatus::Queued => lin_grad(rgb(59, 130, 246), c_cyan())
    RowStatus::Paused => lin_grad(rgb(245, 158, 11), c_amber())
    RowStatus::Completed => lin_grad(rgb(16, 185, 129), c_mint())
    RowStatus::Failed => lin_grad(rgb(225, 29, 72), c_coral())
    RowStatus::Canceled => lin_grad(c_muted(), c_text2())
  }
}

///|
fn task_info_spans(
  t : TaskItem,
  dir : String,
) -> Array[@ui.Html] {
  let total_str = if t.total > 0.0 { fmt_bytes(t.total) } else { "?" }
  match t.status {
    RowStatus::Downloading =>
      [
        span(
          style=Style::new().fg(c_cyan()).font_size(11.5).bold().font_family(MONO_FONT).shrink(0.0),
          fmt_speed(t.speed_bps),
        ),
        span(
          style=Style::new().fg(c_text2()).font_size(11.0).font_family(MONO_FONT).shrink(0.0),
          fmt_bytes(t.downloaded) + " / " + total_str,
        ),
        span(
          style=Style::new().fg(c_muted()).font_size(11.0).shrink(0.0),
          "ETA " + fmt_eta(t.downloaded, t.total, t.speed_bps),
        ),
      ]
    RowStatus::Connecting | RowStatus::Queued =>
      [
        span(
          style=Style::new().fg(c_muted()).font_size(11.0),
          if t.status == RowStatus::Connecting {
            "Connecting to server...  " + fmt_bytes(t.downloaded)
          } else {
            "Queued to start..."
          },
        ),
      ]
    RowStatus::Paused =>
      [
        span(
          style=Style::new().fg(c_text2()).font_size(11.0).font_family(MONO_FONT).shrink(0.0),
          fmt_bytes(t.downloaded) + " / " + total_str,
        ),
        span(
          style=Style::new().fg(c_muted()).font_size(11.0).shrink(0.0),
          "Paused  ·  resume keeps partial bytes",
        ),
      ]
    RowStatus::Completed =>
      [
        span(
          style=Style::new().fg(c_text2()).font_size(11.0).font_family(MONO_FONT).shrink(0.0),
          fmt_bytes(t.downloaded),
        ),
        span(
          style=Style::new()
            .fg(c_muted())
            .font_size(11.0)
            .white_space(@style.WhiteSpace::NoWrap)
            .text_overflow(@style.TextOverflow::Ellipsis)
            .min_width(0.0)
            .grow(1.0),
          "Saved to " + dir,
        ),
      ]
    RowStatus::Failed =>
      [
        span(
          style=Style::new().fg(c_coral()).font_size(11.5).bold().font_family(MONO_FONT).shrink(0.0),
          error_text(t),
        ),
        span(
          style=Style::new().fg(c_muted()).font_size(11.0).shrink(0.0),
          if t.downloaded > 0.0 {
            "· " + fmt_bytes(t.downloaded) + " partial kept"
          } else {
            "· press Retry to try again"
          },
        ),
      ]
    RowStatus::Canceled =>
      [
        span(
          style=Style::new().fg(c_muted()).font_size(11.0),
          ".part removed  ·  press Retry to download again",
        ),
      ]
  }
}

///|
fn slot_cell(w : Double, child : @ui.Html) -> @ui.Html {
  div(
    style=Style::new()
      .width(w)
      .flex_row()
      .justify(@style.Justify::Center)
      .align(@style.Align::Center)
      .shrink(0.0),
    [child],
  )
}

///|
fn spacer_cell(w : Double) -> @ui.Html {
  div(style=Style::new().width(w).height(32.0).shrink(0.0), [@html.nothing])
}

///|
fn slot_btn(
  slot_w : Double,
  id : String,
  label : String,
  cmd : @cmd.Cmd,
  kind : BtnKind,
) -> @ui.Html {
  slot_cell(
    slot_w,
    button(
      id=id,
      on_click=cmd,
      style=btn_st(kind).width(slot_w - 6.0).padding(Edge::xy(2.0, 0.0)),
      label,
    ),
  )
}

///|
/// Four fixed-width action slots so buttons align in vertical columns and
/// every card's progress track and status pill share the same right edge.
fn task_actions(t : TaskItem, m : Model, emit : @cmd.Emit[Msg]) -> Array[@ui.Html] {
  let k = t.key
  let ks = k.to_string()
  let w1 = match t.status {
    RowStatus::Downloading | RowStatus::Connecting | RowStatus::Queued =>
      slot_btn(74.0, "pause-" + ks, "Pause", emit(Msg::Pause(k)), BtnKind::Neutral)
    RowStatus::Paused =>
      slot_btn(74.0, "resume-" + ks, "Resume", emit(Msg::Resume(k)), BtnKind::Primary)
    RowStatus::Failed | RowStatus::Canceled =>
      slot_btn(74.0, "retry-" + ks, "Retry", emit(Msg::Retry(k)), BtnKind::Primary)
    RowStatus::Completed => spacer_cell(74.0)
  }
  let w2 = match t.status {
    RowStatus::Downloading | RowStatus::Connecting | RowStatus::Queued |
    RowStatus::Paused =>
      slot_btn(
        70.0, "cancel-" + ks, "Cancel", emit(Msg::Cancel(k)), BtnKind::DangerSoft,
      )
    _ => spacer_cell(70.0)
  }
  let w3 = match t.status {
    RowStatus::Completed | RowStatus::Failed | RowStatus::Canceled |
    RowStatus::Paused =>
      slot_btn(74.0, "remove-" + ks, "Remove", emit(Msg::Remove(k)), BtnKind::Ghost)
    _ => spacer_cell(74.0)
  }
  let expanded = m.expanded_key == Some(k)
  let w4 = slot_btn(
    62.0,
    "detail-" + ks,
    if expanded {
      "Hide"
    } else {
      "Details"
    },
    emit(Msg::ToggleDetail(k)),
    BtnKind::Ghost,
  )
  [w1, w2, w3, w4]
}

///|
fn meta_cell(label : String, value : String, value_c : Color, mono? : Bool) -> @ui.Html {
  div(
    style=Style::new().flex_row().align(@style.Align::Center).gap(6.0).grow(1.0).min_width(0.0),
    [
      span(
        style=Style::new().width(34.0).fg(c_muted()).font_size(10.0).bold().letter_spacing(0.6).shrink(0.0),
        label,
      ),
      span(
        style=Style::new()
          .fg(value_c)
          .font_size(11.0)
          .font_family(if mono.unwrap_or(true) { MONO_FONT } else { SANS_FONT })
          .white_space(@style.WhiteSpace::NoWrap)
          .text_overflow(@style.TextOverflow::Ellipsis)
          .min_width(0.0)
          .grow(1.0),
        value,
      ),
    ],
  )
}

///|
fn detail_drawer(t : TaskItem, m : Model) -> @ui.Html {
  let h0 = hist_for(m.task_hists, t.key)
  let hist = if h0.is_empty() { synth_hist(t.speed_bps, t.key.to_double()) } else { h0 }
  let http_s = if t.http_status > 0 { t.http_status.to_string() } else { "n/a" }
  let engine_s = if t.simulated {
    "Preview"
  } else {
    "Range/If-Range · slot " + t.slot.to_string()
  }
  div(
    style=Style::new()
      .flex_col()
      .gap(10.0)
      .padding(Edge::trbl(11.0, 0.0, 1.0, 0.0))
      .margin(Edge::trbl(11.0, 0.0, 0.0, 0.0))
      .border(bdr(1.0, rgba(118, 162, 230, 0.08)))
      .width_dim(@style.Dim::pct(100.0))
      .overflow(@style.Overflow::Hidden),
    [
      div(style=Style::new().flex_row().gap(14.0).align(@style.Align::Center).width_dim(@style.Dim::pct(100.0)), [
        div(
          style=Style::new()
            .width(210.0)
            .height(62.0)
            .radius(10.0)
            .overflow(@style.Overflow::Hidden)
            .border(bdr(1.0, line_c()))
            .shrink(0.0),
          [
            @ui.canvas(
              "spark-" + t.key.to_string(),
              fn(r : @kit.Raster, x : Double, y : Double, w : Double, h : Double) {
                draw_sparkline(
                  r,
                  x,
                  y,
                  w,
                  h,
                  hist,
                  @kit.Rgba::rgb(0.09, 0.28, 0.39),
                  @kit.Rgba::rgb(0.22, 0.74, 0.97),
                  true,
                )
              },
              style=Style::new().width(210.0).height(62.0),
            ),
          ],
        ),
        div(style=Style::new().flex_col().gap(8.0).grow(1.0).min_width(0.0), [
          div(style=Style::new().flex_row().gap(14.0).width_dim(@style.Dim::pct(100.0)), [
            meta_cell("URL", t.url, c_text2()),
            meta_cell("HTTP", http_s, c_cyan()),
          ]),
          div(style=Style::new().flex_row().gap(14.0).width_dim(@style.Dim::pct(100.0)), [
            meta_cell("DIR", m.dir, c_text2()),
            meta_cell("MODE", engine_s, c_text2(), mono=false),
          ]),
        ]),
      ]),
    ],
  )
}

///|
fn task_card(t : TaskItem, m : Model, emit : @cmd.Emit[Msg]) -> @ui.Html {
  let pct_f = if t.status == RowStatus::Completed {
    100.0
  } else if t.total > 0.0 {
    (t.downloaded * 100.0 / t.total).clamp(min=0.0, max=100.0)
  } else {
    0.0
  }
  let pct_text = if t.total > 0.0 { progress_pct(t.downloaded, t.total).to_string() + "%" } else { "--" }
  let (tile_lbl, tile_bg, tile_fg) = file_badge_spec(t)
  let expanded = m.expanded_key == Some(t.key)
  let main_row = div(
    style=Style::new().flex_row().align(@style.Align::Center).gap(13.0).width_dim(@style.Dim::pct(100.0)),
    [
      div(
        style=Style::new()
          .width(44.0)
          .height(44.0)
          .radius(12.0)
          .bg(tile_bg)
          .border(bdr(1.0, rgba(118, 162, 230, 0.12)))
          .flex_row()
          .justify(@style.Justify::Center)
          .align(@style.Align::Center)
          .shrink(0.0),
        [
          span(
            style=Style::new().font_family(MONO_FONT).font_size(11.0).bold().fg(tile_fg),
            tile_lbl,
          ),
        ],
      ),
      div(
        style=Style::new().flex_col().gap(5.0).grow(1.0).min_width(0.0),
        [
          div(style=Style::new().flex_row().align(@style.Align::Center).gap(10.0), [
            span(
              style=Style::new()
                .fg(c_text())
                .font_size(13.5)
                .bold()
                .white_space(@style.WhiteSpace::NoWrap)
                .text_overflow(@style.TextOverflow::Ellipsis)
                .min_width(0.0)
                .grow(1.0),
              t.filename,
            ),
            status_pill(t.status),
          ]),
          div(style=Style::new().flex_row().align(@style.Align::Center).gap(10.0).width_dim(@style.Dim::pct(100.0)), [
            div(
              style=Style::new()
                .height(7.0)
                .grow(1.0)
                .min_width(0.0)
                .bg(rgba(8, 14, 25, 0.95))
                .radius(4.0)
                .overflow(@style.Overflow::Hidden)
                .shrink(1.0),
              [
                div(
                  style=Style::new()
                    .width_dim(@style.Dim::pct(pct_f))
                    .height(7.0)
                    .radius(4.0)
                    .bg_paint(bar_paint_for(t.status))
                    .transition([@style.Transition::new("width", 200)])
                    .shrink(0.0),
                  [@html.nothing],
                ),
              ],
            ),
            span(
              style=Style::new()
                .width(38.0)
                .fg(c_text2())
                .font_size(11.0)
                .font_family(MONO_FONT)
                .text_align(@style.TextAlign::Right)
                .shrink(0.0),
              pct_text,
            ),
          ]),
          div(
            style=Style::new().flex_row().align(@style.Align::Center).gap(8.0).min_width(0.0).grow(1.0),
            task_info_spans(t, m.dir),
          ),
        ],
      ),
      div(
        style=Style::new().flex_row().align(@style.Align::Center).gap(4.0).shrink(0.0),
        task_actions(t, m, emit),
      ),
    ],
  )
  let children : Array[@ui.Html] = [main_row]
  if expanded {
    children.push(detail_drawer(t, m))
  }
  div(
    id="task-" + t.key.to_string(),
    style=Style::new()
      .flex_col()
      .padding(Edge::xy(13.0, 10.0))
      .bg(c_card())
      .border(bdr(1.0, line_c()))
      .radius(14.0)
      .shadow(card_shadow())
      .hover(
        Style::new()
          .bg(c_card_hover())
          .border(bdr(1.0, rgba(56, 189, 248, 0.26))),
      )
      .transition([
        @style.Transition::new("background-color", 150),
        @style.Transition::new("border-color", 150),
      ])
      .shrink(0.0)
      .width_dim(@style.Dim::pct(100.0))
      .border_box(),
    children,
  )
}

// ---- Empty and queue views -------------------------------------------------

///|
fn empty_art() -> @ui.Html {
  @ui.canvas(
    "empty-art",
    fn(r : @kit.Raster, x : Double, y : Double, w : Double, h : Double) {
      let cx = x + w / 2.0
      let cy = y + h / 2.0
      r.circle(cx, cy, 44.0, 1.5, @kit.Rgba::new(0.22, 0.74, 0.97, 0.12))
      r.circle(cx, cy, 32.0, 1.5, @kit.Rgba::new(0.22, 0.74, 0.97, 0.22))
      r.circle(cx, cy, 20.0, 1.6, @kit.Rgba::new(0.22, 0.74, 0.97, 0.42))
      let col = @kit.Rgba::rgb(0.22, 0.74, 0.97)
      r.line(cx, cy - 10.0, cx, cy + 5.0, 2.4, col)
      r.line(cx - 6.0, cy - 1.0, cx, cy + 5.0, 2.4, col)
      r.line(cx + 6.0, cy - 1.0, cx, cy + 5.0, 2.4, col)
    },
    style=Style::new().width(120.0).height(96.0),
  )
}

///|
fn empty_view(emit : @cmd.Emit[Msg]) -> @ui.Html {
  div(
    style=Style::new()
      .flex_row()
      .justify(@style.Justify::Center)
      .padding(Edge::trbl(34.0, 0.0, 0.0, 0.0))
      .width_dim(@style.Dim::pct(100.0)),
    [
      div(
        style=Style::new()
          .flex_col()
          .align(@style.Align::Center)
          .gap(10.0)
          .padding(Edge::all(28.0))
          .bg(rgba(15, 25, 43, 0.85))
          .border(bdr(1.0, rgba(118, 162, 230, 0.12)))
          .radius(18.0)
          .width(520.0),
        [
          empty_art(),
          span(style=Style::new().font_size(17.0).bold().fg(c_text()), "No downloads yet"),
          span(
            style=Style::new().font_size(12.0).fg(c_muted()),
            "Paste a download link above and press Enter, or explore with sample rows.",
          ),
          div(style=Style::new().margin(Edge::trbl(6.0, 0.0, 0.0, 0.0)), [
            btn("btn-empty-samples", "Load Sample Preview", emit(Msg::LoadSamples), BtnKind::Neutral),
          ]),
        ],
      ),
    ],
  )
}

///|
fn queue_view(m : Model, emit : @cmd.Emit[Msg]) -> @ui.Html {
  if m.tasks.is_empty() {
    return div(
      style=Style::new()
        .flex_col()
        .grow(1.0)
        .min_height(0.0)
        .overflow(@style.Overflow::Auto),
      [empty_view(emit)],
    )
  }
  let rows = filtered_tasks(m)
  if rows.is_empty() {
    return div(
      style=Style::new()
        .flex_col()
        .grow(1.0)
        .min_height(0.0)
        .overflow(@style.Overflow::Auto),
      [
        div(
          style=Style::new()
            .flex_col()
            .align(@style.Align::Center)
            .gap(8.0)
            .padding(Edge::all(32.0))
            .margin(Edge::trbl(24.0, 0.0, 0.0, 0.0))
            .bg(rgba(15, 25, 43, 0.7))
            .radius(16.0)
            .width_dim(@style.Dim::pct(100.0)),
          [
            span(style=Style::new().font_size(14.0).bold().fg(c_text2()), "No downloads match this filter"),
            span(style=Style::new().font_size(12.0).fg(c_muted()), "Switch back to All to see your full transfer queue."),
          ],
        ),
      ],
    )
  }
  div(
    id="queue-scroll",
    style=Style::new()
      .flex_col()
      .grow(1.0)
      .min_height(0.0)
      .shrink(1.0)
      .width_dim(@style.Dim::pct(100.0))
      .overflow(@style.Overflow::Auto),
    [
      div(
        style=Style::new().flex_col().gap(10.0).width_dim(@style.Dim::pct(100.0)).padding(Edge::trbl(1.0, 2.0, 2.0, 0.0)),
        rows.map(fn(t) { task_card(t, m, emit) }),
      ),
    ],
  )
}

// ---- Footer status bar -----------------------------------------------------

///|
fn footer_bar(m : Model) -> @ui.Html {
  div(
    style=Style::new()
      .flex_row()
      .align(@style.Align::Center)
      .justify(@style.Justify::SpaceBetween)
      .height(28.0)
      .shrink(0.0)
      .gap(12.0),
    [
      div(style=Style::new().flex_row().align(@style.Align::Center).gap(8.0).min_width(0.0).grow(1.0), [
        div(
          style=Style::new()
            .width(6.0)
            .height(6.0)
            .radius(3.0)
            .bg(if has_active_work(m) { c_cyan() } else { c_mint() })
            .shrink(0.0),
          [@html.nothing],
        ),
        span(
          style=Style::new()
            .fg(c_text2())
            .font_size(11.5)
            .white_space(@style.WhiteSpace::NoWrap)
            .text_overflow(@style.TextOverflow::Ellipsis)
            .min_width(0.0)
            .grow(1.0),
          m.notice,
        ),
      ]),
      span(
        style=Style::new().font_family(MONO_FONT).font_size(10.5).fg(c_muted()).shrink(0.0),
        "Pure MoonBit async · Zero Rust",
      ),
    ],
  )
}

// ---- Root view -------------------------------------------------------------

///|
fn view(m : Model, emit : @cmd.Emit[Msg]) -> @ui.Html {
  div(
    id="root",
    style=Style::new()
      .flex_col()
      .gap(11.0)
      .padding(Edge::all(18.0))
      .bg_paint(@style.Paint::LinearGradient(115.0, [
        { offset: 0.0, color: c_bg0() },
        { offset: 1.0, color: c_bg1() },
      ]))
      .fg(c_text())
      .font_family(SANS_FONT)
      .font_size(13.0)
      .width_dim(@style.Dim::pct(100.0))
      .height_dim(@style.Dim::pct(100.0))
      .border_box()
      .overflow(@style.Overflow::Hidden),
    on_keydown=@cmd.Emit(fn(k : @common.Keyboard) -> @cmd.Cmd {
      if (k.key() == "p" || k.key() == "P") &&
        !k.ctrl_key() &&
        !k.alt_key() &&
        !k.meta_key() &&
        !k.repeat() {
        emit(Msg::HotKey(k.key()))
      } else {
        @cmd.none
      }
    }),
    attrs=@html.Attrs::build().tabindex(0),
    [
      hero_view(m),
      capture_card(m, emit),
      filter_bar(m, emit),
      queue_view(m, emit),
      footer_bar(m),
    ],
  )
}
