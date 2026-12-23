// Typed `@style` view for the download tool — no CSS strings, no `<style>`.

///|
using @style {type Style, type Color, type Edge}

///|
using @html {div, span, button, input}

///|
#derive(Eq)
enum BtnKind {
  Primary
  Normal
  Danger
  Accent
}

///|
fn rgb(r : Int32, g : Int32, b : Int32) -> Color {
  Color::rgb(r, g, b)
}

///|
fn c_bg() -> Color {
  rgb(13, 18, 30)
}

///|
fn c_card() -> Color {
  rgb(24, 33, 52)
}

///|
fn c_input() -> Color {
  rgb(10, 15, 26)
}

///|
fn c_border() -> Color {
  rgb(45, 58, 86)
}

///|
fn c_text() -> Color {
  rgb(232, 237, 248)
}

///|
fn c_muted() -> Color {
  rgb(150, 163, 188)
}

///|
fn bdr(r : Double, c : Color) -> @style.Border {
  { width: Edge::all(1.0), color: c, radius: r, }
}

///|
fn status_colors(st : RowStatus) -> (Color, Color, Color) {
  match st {
    RowStatus::Downloading => (rgb(18, 48, 88), rgb(96, 165, 250), c_blue())
    RowStatus::Connecting | RowStatus::Queued =>
      (rgb(32, 44, 70), rgb(147, 197, 253), rgb(96, 165, 250))
    RowStatus::Paused => (rgb(72, 50, 14), rgb(251, 191, 36), rgb(245, 158, 11))
    RowStatus::Completed =>
      (rgb(16, 58, 40), rgb(74, 222, 128), rgb(34, 197, 94))
    RowStatus::Failed => (rgb(76, 24, 32), rgb(252, 129, 129), rgb(239, 68, 68))
    RowStatus::Canceled =>
      (rgb(40, 45, 58), rgb(160, 172, 194), rgb(120, 130, 150))
  }
}

///|
fn c_blue() -> Color {
  rgb(59, 130, 246)
}

///|
fn badge_view(st : RowStatus) -> @ui.Html {
  let (bgc, fgc, _) = status_colors(st)
  div(
    style=Style::new()
      .padding(Edge::xy(9.0, 3.0))
      .radius(10.0)
      .bg(bgc)
      .shrink(0.0),
    [span(style=Style::new().fg(fgc).font_size(11.0).bold(), status_label(st))],
  )
}

///|
fn btn_st(kind : BtnKind) -> Style {
  let base = Style::new()
    .padding(Edge::xy(12.0, 6.0))
    .radius(7.0)
    .font_size(12.0)
    .bold()
    .border_box()
    .shrink(0.0)
  match kind {
    BtnKind::Primary =>
      base
      .bg(c_blue())
      .fg(rgb(255, 255, 255))
      .border(bdr(7.0, rgb(37, 99, 235)))
      .hover(Style::new().bg(rgb(82, 152, 255)))
    BtnKind::Danger =>
      base
      .bg(rgb(68, 26, 36))
      .fg(rgb(252, 165, 165))
      .border(bdr(7.0, rgb(128, 45, 58)))
      .hover(Style::new().bg(rgb(92, 32, 44)))
    BtnKind::Accent =>
      base
      .bg(rgb(22, 58, 82))
      .fg(rgb(125, 211, 252))
      .border(bdr(7.0, rgb(38, 102, 138)))
      .hover(Style::new().bg(rgb(28, 78, 108)))
    BtnKind::Normal =>
      base
      .bg(rgb(38, 49, 74))
      .fg(c_text())
      .border(bdr(7.0, c_border()))
      .hover(Style::new().bg(rgb(50, 64, 96)))
  }
}

///|
fn btn(id : String, label : String, cmd : @cmd.Cmd, kind : BtnKind) -> @ui.Html {
  button(id~, on_click=cmd, style=btn_st(kind), label)
}

///|
fn input_st() -> Style {
  Style::new()
  .height(38.0)
  .padding(Edge::xy(11.0, 7.0))
  .bg(c_input())
  .fg(c_text())
  .font_size(13.0)
  .border(bdr(7.0, c_border()))
  .border_box()
  .shrink(0.0)
}

///|
fn task_info_text(t : TaskItem) -> String {
  match t.status {
    RowStatus::Downloading =>
      fmt_bytes(t.downloaded) +
      " / " +
      (if t.total > 0.0 { fmt_bytes(t.total) } else { "?" }) +
      "  ·  " +
      fmt_speed(t.speed_bps) +
      "  ·  ETA " +
      fmt_eta(t.downloaded, t.total, t.speed_bps)
    RowStatus::Connecting =>
      "Connecting to server...  (" + fmt_bytes(t.downloaded) + " so far)"
    RowStatus::Queued => "Waiting to start..."
    RowStatus::Paused =>
      fmt_bytes(t.downloaded) +
      " / " +
      (if t.total > 0.0 { fmt_bytes(t.total) } else { "?" }) +
      "  ·  Resume keeps partial bytes"
    RowStatus::Completed =>
      fmt_bytes(t.downloaded) + "  ·  Saved to " + t.filename
    RowStatus::Failed =>
      "Failed: " +
      error_text(t) +
      (if t.downloaded > 0.0 {
        " (" + fmt_bytes(t.downloaded) + " partial kept)"
      } else {
        ""
      })
    RowStatus::Canceled => "Canceled  ·  Press Retry to download again"
  }
}

///|
fn task_actions(t : TaskItem, emit : @cmd.Emit[Msg]) -> Array[@ui.Html] {
  let actions : Array[@ui.Html] = []
  let k = t.key
  match t.status {
    RowStatus::Downloading | RowStatus::Connecting | RowStatus::Queued => {
      actions.push(
        btn(
          "pause-" + k.to_string(),
          "Pause",
          emit(Msg::Pause(k)),
          BtnKind::Normal,
        ),
      )
      actions.push(
        btn(
          "cancel-" + k.to_string(),
          "Cancel",
          emit(Msg::Cancel(k)),
          BtnKind::Danger,
        ),
      )
    }
    RowStatus::Paused => {
      actions.push(
        btn(
          "resume-" + k.to_string(),
          "Resume",
          emit(Msg::Resume(k)),
          BtnKind::Primary,
        ),
      )
      actions.push(
        btn(
          "cancel-" + k.to_string(),
          "Cancel",
          emit(Msg::Cancel(k)),
          BtnKind::Danger,
        ),
      )
      actions.push(
        btn(
          "remove-" + k.to_string(),
          "Remove",
          emit(Msg::Remove(k)),
          BtnKind::Normal,
        ),
      )
    }
    RowStatus::Failed | RowStatus::Canceled => {
      actions.push(
        btn(
          "retry-" + k.to_string(),
          "Retry",
          emit(Msg::Retry(k)),
          BtnKind::Primary,
        ),
      )
      actions.push(
        btn(
          "remove-" + k.to_string(),
          "Remove",
          emit(Msg::Remove(k)),
          BtnKind::Normal,
        ),
      )
    }
    RowStatus::Completed =>
      actions.push(
        btn(
          "remove-" + k.to_string(),
          "Remove",
          emit(Msg::Remove(k)),
          BtnKind::Normal,
        ),
      )
  }
  actions
}

///|
fn task_card(t : TaskItem, emit : @cmd.Emit[Msg]) -> @ui.Html {
  let (_, _, bar_c) = status_colors(t.status)
  let pct = if t.status == RowStatus::Completed {
    100
  } else {
    progress_pct(t.downloaded, t.total)
  }
  let pct_text = if t.total > 0.0 { pct.to_string() + "%" } else { "--" }
  div(
    id="task-" + t.key.to_string(),
    style=Style::new()
      .flex_col()
      .gap(9.0)
      .padding(Edge::all(14.0))
      .bg(c_card())
      .border(bdr(10.0, c_border()))
      .shrink(0.0),
    [
      div(
        style=Style::new()
          .flex_row()
          .align(@style.Align::Center)
          .justify(@style.Justify::SpaceBetween)
          .gap(10.0),
        [
          span(
            style=Style::new().fg(c_text()).font_size(14.0).bold(),
            t.filename,
          ),
          badge_view(t.status),
        ],
      ),
      div(style=Style::new().flex_row().align(@style.Align::Center).gap(12.0), [
        div(
          style=Style::new()
            .grow(1.0)
            .height(8.0)
            .bg(c_input())
            .radius(4.0)
            .overflow(@style.Overflow::Hidden)
            .border_box(),
          [
            div(
              style=Style::new()
                .width_dim(@style.Dim::pct(pct.to_double()))
                .height(8.0)
                .bg(bar_c)
                .radius(4.0),
              [@html.nothing],
            ),
          ],
        ),
        span(
          style=Style::new()
            .width(44.0)
            .fg(c_muted())
            .font_size(12.0)
            .text_align(@style.TextAlign::Right),
          pct_text,
        ),
      ]),
      div(
        style=Style::new()
          .flex_row()
          .align(@style.Align::Center)
          .justify(@style.Justify::SpaceBetween)
          .gap(10.0),
        [
          span(
            style=Style::new().fg(c_muted()).font_size(12.0).grow(1.0),
            task_info_text(t),
          ),
          div(
            style=Style::new().flex_row().gap(6.0).shrink(0.0),
            task_actions(t, emit),
          ),
        ],
      ),
    ],
  )
}

///|
fn header_view(m : Model) -> @ui.Html {
  let mut active_n = 0
  let mut done_n = 0
  let mut total_speed = 0.0
  for t in m.tasks {
    match t.status {
      RowStatus::Downloading => {
        active_n = active_n + 1
        total_speed = total_speed + t.speed_bps
      }
      RowStatus::Queued | RowStatus::Connecting => active_n = active_n + 1
      RowStatus::Completed => done_n = done_n + 1
      _ => ()
    }
  }
  let summary = active_n.to_string() +
    " active  ·  " +
    done_n.to_string() +
    " done  ·  " +
    fmt_speed(total_speed)
  div(
    style=Style::new()
      .flex_row()
      .align(@style.Align::Center)
      .justify(@style.Justify::SpaceBetween)
      .gap(12.0),
    [
      div(style=Style::new().flex_col().gap(3.0), [
        span(
          style=Style::new().font_size(23.0).bold().fg(c_text()),
          "BUI Downloader",
        ),
        span(
          style=Style::new().font_size(12.0).fg(c_muted()),
          "Rabbita BUI TEA · pure MoonBit async engine · HTTP Range resume",
        ),
      ]),
      div(
        style=Style::new()
          .padding(Edge::xy(12.0, 8.0))
          .bg(rgb(20, 38, 64))
          .border(bdr(8.0, rgb(38, 74, 118)))
          .radius(8.0),
        span(
          style=Style::new().fg(rgb(147, 197, 253)).font_size(12.0).bold(),
          summary,
        ),
      ),
    ],
  )
}

///|
fn toolbar_card(m : Model, emit : @cmd.Emit[Msg]) -> @ui.Html {
  div(
    style=Style::new()
      .flex_col()
      .gap(10.0)
      .padding(Edge::all(14.0))
      .bg(c_card())
      .border(bdr(10.0, c_border()))
      .shrink(0.0),
    [
      div(style=Style::new().flex_row().gap(10.0).align(@style.Align::Center), [
        input(
          id="url-input",
          input_type=@html.InputType::Text,
          value=m.url_input,
          placeholder="https://example.com/path/to/archive.zip",
          on_input=@cmd.Emit(fn(s : String) -> @cmd.Cmd {
            emit(Msg::UrlInput(s))
          }),
          style=input_st()
            .width_dim(@style.Dim::px(0.0))
            .min_width(0.0)
            .grow(1.0)
            .shrink(1.0),
        ),
        btn("btn-add", "Add Download", emit(Msg::AddUrl), BtnKind::Primary),
      ]),
      div(style=Style::new().flex_row().gap(8.0).align(@style.Align::Center), [
        span(
          style=Style::new().fg(c_muted()).font_size(12.0).shrink(0.0),
          "Save to",
        ),
        input(
          id="dir-input",
          input_type=@html.InputType::Text,
          value=m.dir,
          on_input=@cmd.Emit(fn(s : String) -> @cmd.Cmd {
            emit(Msg::DirInput(s))
          }),
          style=input_st()
            .height(32.0)
            .width_dim(@style.Dim::px(0.0))
            .min_width(0.0)
            .grow(1.0)
            .shrink(1.0),
        ),
        span(
          style=Style::new().fg(c_muted()).font_size(12.0).shrink(0.0),
          "Limit MB/s",
        ),
        input(
          id="limit-input",
          input_type=@html.InputType::Text,
          value=m.limit_text,
          on_input=@cmd.Emit(fn(s : String) -> @cmd.Cmd {
            emit(Msg::LimitInput(s))
          }),
          style=input_st().height(32.0).width(64.0).min_width(64.0).shrink(0.0),
        ),
        btn(
          "btn-open-dir",
          "Open Folder",
          emit(Msg::OpenFolder),
          BtnKind::Normal,
        ),
        btn(
          "btn-samples",
          "Sample Preview",
          emit(Msg::LoadSamples),
          BtnKind::Accent,
        ),
      ]),
    ],
  )
}

///|
fn notice_bar(m : Model, emit : @cmd.Emit[Msg]) -> @ui.Html {
  div(
    style=Style::new()
      .flex_row()
      .justify(@style.Justify::SpaceBetween)
      .align(@style.Align::Center)
      .shrink(0.0),
    [
      span(style=Style::new().fg(c_muted()).font_size(12.0), m.notice),
      btn(
        "btn-clear-done",
        "Clear Done",
        emit(Msg::ClearCompleted),
        BtnKind::Normal,
      ),
    ],
  )
}

///|
fn task_list_view(m : Model, emit : @cmd.Emit[Msg]) -> @ui.Html {
  if m.tasks.is_empty() {
    div(
      style=Style::new()
        .flex_col()
        .align(@style.Align::Center)
        .gap(8.0)
        .padding(Edge::all(36.0))
        .bg(rgb(18, 25, 40))
        .border(bdr(10.0, c_border())),
      [
        span(
          style=Style::new().fg(c_text()).font_size(15.0).bold(),
          "No downloads yet",
        ),
        span(
          style=Style::new().fg(c_muted()).font_size(12.0),
          "Paste a URL above and click Add Download, or click Sample Preview to explore the UI.",
        ),
      ],
    )
  } else {
    div(
      style=Style::new().flex_col().gap(10.0),
      m.tasks.map(fn(t : TaskItem) { task_card(t, emit) }),
    )
  }
}

///|
fn view(m : Model, emit : @cmd.Emit[Msg]) -> @ui.Html {
  div(
    id="root",
    style=Style::new()
      .flex_col()
      .gap(14.0)
      .padding(Edge::all(20.0))
      .bg(c_bg())
      .fg(c_text())
      .font_size(13.0)
      .width_dim(@style.Dim::pct(100.0))
      .height_dim(@style.Dim::pct(100.0))
      .border_box()
      .overflow(@style.Overflow::Auto),
    [
      header_view(m),
      toolbar_card(m, emit),
      notice_bar(m, emit),
      task_list_view(m, emit),
    ],
  )
}
