// Aurora Flow (download_tool) — a Rabbita BUI TEA application (`@ui.elmish` +
// `view`) with a pure MoonBit coroutine download engine (`moonbitlang/core/async`
// HTTP streaming + async fs on IOCP, zero `.c` stub in this package).
//
// Run modes:
//   (no args)          open the native window via `@async_window.run_window`
//   --screenshot FILE  render one headless PNG frame (`App::run_cli`)
//   --storyboard DIR   capture a storyboard (sample preview rows, no network)
//   --size WxH         override window / frame size
// Extra flags:
//   --dir DIR          initial save directory (default: downloads)
//   --url URL          prefill URL input
//   --limit-mbps N     initial speed limit in MB/s (0 = unlimited)
//   --self-test DIR    run real download E2E against `--server URL` (local test)
//   --self-test-ifrange DIR  run If-Range payload-swap E2E against `--server URL`

///|
using @style {type Theme}

///|
fn demo_theme() -> Theme {
  {
    ..@style.Theme::dark(),
    bg: @style.Color::rgb(9, 16, 29),
    fg: @style.Color::rgb(238, 244, 255),
    font_size: 13.0,
    font_family: SANS_FONT,
  }
}

///|
fn shot_frame(s : @ui.Session, dir : String, name : String) -> Unit {
  s.flush()
  let _ = s.save_png(dir + "/" + name + ".png")
}

///|
fn story(s : @ui.Session, dir : String) -> Unit {
  shot_frame(s, dir, "00-empty")
  let steps = [
    ("btn-samples", "01-overview"),
    ("pause-1", "02-paused-one"),
    ("resume-1", "03-resumed"),
    ("detail-1", "04-detail-expanded"),
    ("filter-paused", "05-filter-paused"),
    ("filter-all", "06-all-view"),
  ]
  for (target, name) in steps {
    let _ = s.click_id(target)
    s.tick(40)
    shot_frame(s, dir, name)
  }
}

///|
async fn main {
  let dir = normalize_dir(@ui.arg("--dir").unwrap_or(default_dir()))
  let pre_url = @ui.arg("--url").unwrap_or("")
  let limit_text = @ui.arg("--limit-mbps").unwrap_or("0")
  match parse_limit_kbps(limit_text) {
    Some(kbps) => dl_set_limit_kbps(kbps)
    None => ()
  }

  if @ui.arg("--self-test-ifrange") is Some(_) ||
    @ui.arg("--self-test") is Some(_) {
    let server = @ui.arg("--server").unwrap_or("http://127.0.0.1:18080")
    @async.with_task_group(async fn(group : @async.TaskGroup) -> Unit {
      dl_attach_group(group)
      match @ui.arg("--self-test-ifrange") {
        Some(work_dir) => run_ifrange_test(server, work_dir)
        None =>
          match @ui.arg("--self-test") {
            Some(work_dir) =>
              run_self_test(server, work_dir, pre_url, limit_text)
            None => ()
          }
      }
      dl_shutdown()
    })
    dl_detach_group()
    return
  }

  let m0 = { ..init_model(), dir, url_input: pre_url, limit_text, }
  let app = @ui.elmish(model=m0, view~, update~, subscriptions~)
  let title = "Aurora Flow"
  let theme = demo_theme()

  if @ui.arg("--screenshot") is Some(_) || @ui.arg("--storyboard") is Some(_) {
    app.run_cli(title=title, width=1040, height=780, theme=theme, story~)
    return
  }

  // Native window + coroutines: `run_window` sets the external event loop
  // synchronously before any async work runs on this branch (the self-test
  // branch above already returned and never ran coroutines on default loop).
  let (w, h) = @ui.size_arg(1040, 780)
  @async_window.run_window(
    app,
    title=title,
    width=w,
    height=h,
    theme=theme,
    on_start=fn(group) { dl_attach_group(group) },
    on_close=fn() { dl_shutdown() },
  )
  dl_detach_group()
}
