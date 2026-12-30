// Typed @style.Style translations of every block in upstream `const CSS`.

fn sc(hex : Int) -> @style.Color {
  @demos.style_rgb(hex)
}

fn rgba_c(r : Int, g : Int, b : Int, a : Double) -> @style.Color {
  @style.Color::rgba(r, g, b, a)
}

fn box_rect_style(x : Double, y : Double, w : Double, h : Double) -> @style.Style {
  @style.Style::new().absolute().left(x).top(y).width(w).height(h)
}

// .scr
fn scr_style(w : Double, h : Double) -> @style.Style {
  @style.Style::new().relative().width(w).height(h).overflow(@style.Overflow::Hidden).bg(sc(0x161616))
}

// bui-region + bui-region[region=...]
fn bui_region_style(kind : String) -> @style.Style {
  let base = @style.Style::new().absolute().border_box().bg(sc(0x303030))
  match kind {
    "sidebar" =>
      base.bg(sc(0x2b2b2b))
        .border({ width: @style.Edge::trbl(0.0, 0.0, 0.0, 1.0), color: sc(0x1f1f1f), radius: 0.0 })
        .overflow_xy(@style.Overflow::Hidden, @style.Overflow::Auto)
    "footer" =>
      base.bg(sc(0x2e2e2e))
        .border({ width: @style.Edge::trbl(1.0, 0.0, 0.0, 0.0), color: sc(0x1f1f1f), radius: 0.0 })
        .overflow(@style.Overflow::Hidden)
    "tool_header" =>
      base.bg(sc(0x353535))
        .border({ width: @style.Edge::trbl(0.0, 0.0, 1.0, 0.0), color: sc(0x1f1f1f), radius: 0.0 })
        .overflow(@style.Overflow::Hidden)
    _ => base.overflow(@style.Overflow::Hidden)
  }
}

fn region_box_style(kind : String, r : Rect4, ax : Double, ay : Double) -> @style.Style {
  bui_region_style(kind).left(r.0 - ax).top(r.1 - ay).width(r.2).height(r.3)
}

// .hdr
fn hdr_style() -> @style.Style {
  @style.Style::new().flex_row().align(@style.Align::Center).gap(6.0).width_dim(@style.Dim::pct(100.0))
    .height_dim(@style.Dim::pct(100.0)).padding(@style.Edge::trbl(0.0, 8.0, 0.0, 8.0))
    .white_space(@style.WhiteSpace::NoWrap).border_box()
}

// .hdr .sep
fn hdr_sep_style() -> @style.Style {
  @style.Style::new().width(1.0).height(16.0).bg(sc(0x4a4a4a))
    .margin(@style.Edge::trbl(0.0, 2.0, 0.0, 2.0)).shrink(0.0)
}

// .hdr .lbl
fn hdr_lbl_style() -> @style.Style {
  @style.Style::new().color(sc(0x9a9a9a)).font_size(11.0).shrink(1.0).white_space(@style.WhiteSpace::NoWrap)
}

// .fx
fn fx_bar_style() -> @style.Style {
  @style.Style::new().flex_row().align(@style.Align::Center).gap(6.0).width_dim(@style.Dim::pct(100.0))
    .height_dim(@style.Dim::pct(100.0)).padding(@style.Edge::trbl(0.0, 8.0, 0.0, 8.0))
    .white_space(@style.WhiteSpace::NoWrap).border_box()
}

// .fx .fxl
fn fx_label_style() -> @style.Style {
  @style.Style::new().color(sc(0x8cb4ff)).italic().font_weight(700.0).width(18.0)
    .font_size(12.0).flex_row().justify(@style.Justify::Center).shrink(0.0)
}

// .wrap
fn wrap_style() -> @style.Style {
  @style.Style::new().relative().width_dim(@style.Dim::pct(100.0)).height_dim(@style.Dim::pct(100.0))
    .overflow(@style.Overflow::Hidden).bg(sc(0x262626))
}

// .grip and .grip:hover (Model hover field highlight)
fn grip_style(x : Double, y : Double, hover : Bool) -> @style.Style {
  let st = box_rect_style(x, y, 8.0, 24.0)
  if hover {
    st.bg(rgba_c(140, 180, 255, 0.35))
  } else {
    st.bg(@style.Color::transparent())
  }
}

// .box
fn box_overlay_style(x : Double, y : Double, w : Double, h : Double) -> @style.Style {
  box_rect_style(x, y, w, h).border_box().pointer_events(false)
}

// .selbox
fn selbox_style(x : Double, y : Double, w : Double, h : Double) -> @style.Style {
  box_overlay_style(x, y, w, h)
    .border({ width: @style.Edge::all(1.0), color: sc(0x6b96e6), radius: 0.0 })
    .bg(rgba_c(71, 114, 179, 0.10))
}

// .active
fn active_box_style(x : Double, y : Double, w : Double, h : Double) -> @style.Style {
  box_overlay_style(x, y, w, h)
    .border({ width: @style.Edge::all(2.0), color: sc(0x9cc0ff), radius: 0.0 })
    .bg(@style.Color::transparent())
}

// .fillbox
fn fillbox_style(x : Double, y : Double, w : Double, h : Double) -> @style.Style {
  box_overlay_style(x, y, w, h)
    .border({ width: @style.Edge::all(1.0), color: sc(0x9cc0ff), radius: 0.0 })
    .bg(rgba_c(156, 192, 255, 0.06))
}

// .flash and @keyframes flash
fn flash_anim(no : Int) -> @style.Animation {
  let kf = @style.Keyframes::new("flash-" + no.to_string(), [
    (0.0, @style.Style::new().opacity(1.0)),
    (1.0, @style.Style::new().opacity(0.0)),
  ])
  @style.Animation::new(
    kf,
    700,
    easing=@style.Easing::CubicBezier(0.2, 0.0, 0.0, 1.0),
    fill_mode=@style.FillMode::Forwards,
  )
}

fn flash_style(x : Double, y : Double, w : Double, h : Double, no : Int) -> @style.Style {
  box_overlay_style(x, y, w, h)
    .bg(rgba_c(140, 180, 255, 0.35))
    .animation(flash_anim(no))
}

// .handle
fn handle_style(x : Double, y : Double) -> @style.Style {
  box_rect_style(x, y, 9.0, 9.0)
    .border_box()
    .bg(sc(0x9cc0ff))
    .border({ width: @style.Edge::all(2.0), color: sc(0x262626), radius: 0.0 })
}

// .foot
fn foot_style() -> @style.Style {
  @style.Style::new().flex_row().align(@style.Align::Center).width_dim(@style.Dim::pct(100.0))
    .height_dim(@style.Dim::pct(100.0)).gap(2.0).padding(@style.Edge::trbl(0.0, 6.0, 0.0, 6.0))
    .font_size(12.0).border_box().white_space(@style.WhiteSpace::NoWrap)
}

// .tab, .tab:hover, .tab.on
fn tab_style(on : Bool) -> @style.Style {
  let base = @style.Style::new().height(22.0).flex_row().align(@style.Align::Center)
    .padding(@style.Edge::trbl(0.0, 14.0, 0.0, 14.0))
    .corner_radius(4.0, 4.0, 0.0, 0.0)
    .color(sc(0xa8a8a8)).bg(sc(0x333333))
    .shrink(0.0)
  let hover_st = if on {
    @style.Style::new().bg(sc(0x4a5a78)).color(sc(0xffffff))
  } else {
    @style.Style::new().bg(sc(0x3d3d3d)).color(sc(0xdddddd))
  }
  if on { base.hover(hover_st).bg(sc(0x4a5a78)).color(sc(0xffffff)) } else { base.hover(hover_st) }
}

// .stats
fn stats_style() -> @style.Style {
  @style.Style::new().margin({ ..@style.Edge::zero(), left: @style.Dim::auto_() })
    .color(sc(0xa8a8a8)).font_size(12.0).shrink(0.0)
}

// .status
fn status_style() -> @style.Style {
  @style.Style::new().color(sc(0x8cb4ff)).margin(@style.Edge::trbl(0.0, 0.0, 0.0, 12.0))
    .font_size(12.0).shrink(1.0).overflow(@style.Overflow::Hidden)
}

// .side
fn side_style() -> @style.Style {
  @style.Style::new().padding(@style.Edge::all(6.0)).font_size(12.0)
    .block().width_dim(@style.Dim::pct(100.0)).border_box()
}

// .side details
fn side_details_style() -> @style.Style {
  @style.Style::new().margin(@style.Edge::trbl(0.0, 0.0, 6.0, 0.0)).block()
}

// .row
fn row_style() -> @style.Style {
  @style.Style::new().flex_row().align(@style.Align::Center)
    .justify(@style.Justify::SpaceBetween).gap(8.0)
    .margin(@style.Edge::trbl(4.0, 0.0, 4.0, 0.0)).width_dim(@style.Dim::pct(100.0))
}

// .row .k
fn row_k_style() -> @style.Style {
  @style.Style::new().color(sc(0x9a9a9a)).font_size(12.0).shrink(0.0)
}

// .row .v
fn row_v_style() -> @style.Style {
  @style.Style::new().color(sc(0xe6e6e6)).text_align(@style.TextAlign::Right)
    .overflow(@style.Overflow::Hidden).text_overflow(@style.TextOverflow::Ellipsis)
    .white_space(@style.WhiteSpace::NoWrap).shrink(1.0).font_size(12.0)
}

// .chartwrap
fn chartwrap_style() -> @style.Style {
  @style.Style::new().relative().width_dim(@style.Dim::pct(100.0)).height_dim(@style.Dim::pct(100.0))
    .bg(sc(0x262626)).overflow(@style.Overflow::Hidden)
}

// .help
fn help_style(w : Double, h : Double) -> @style.Style {
  @style.Style::new().width(w).height(h).padding(@style.Edge::trbl(10.0, 12.0, 10.0, 12.0))
    .font_size(12.0).border_box().block().bg(sc(0x303030))
    .overflow_xy(@style.Overflow::Hidden, @style.Overflow::Auto)
}

// .help code
fn help_code_style() -> @style.Style {
  @style.Style::new().color(sc(0x8cb4ff)).font_size(12.0).font_family("monospace")
    .margin(@style.Edge::trbl(4.0, 0.0, 4.0, 6.0)).white_space(@style.WhiteSpace::PreWrap)
}

// .help .res
fn help_res_style() -> @style.Style {
  @style.Style::new().margin(@style.Edge::trbl(6.0, 0.0, 12.0, 0.0))
    .padding(@style.Edge::trbl(6.0, 8.0, 6.0, 8.0)).bg(sc(0x1f1f1f)).radius(4.0)
    .color(sc(0xe6e6e6)).font_size(12.0)
}

// .help p
fn help_p_style() -> @style.Style {
  @style.Style::new().margin(@style.Edge::trbl(4.0, 0.0, 8.0, 6.0)).color(sc(0xb8b8b8))
    .font_size(12.0).line_height(1.35)
}

// Native text/number input field style (kit bare control draws text over this box).
fn native_text_style(w : Double, h : Double) -> @style.Style {
  @style.Style::new().width(w).height(h).margin(@style.Edge::all(0.0)).border_box()
    .bg(sc(0x232323)).color(sc(0xe8e8e8)).font_size(12.0)
    .border({ width: @style.Edge::all(1.0), color: sc(0x1b1b1b), radius: 4.0 })
}

fn native_formula_style() -> @style.Style {
  @style.Style::new().grow(1.0).shrink(1.0).basis(@style.Dim::px(0.0)).height(22.0)
    .margin(@style.Edge::all(0.0)).border_box()
    .bg(sc(0x232323)).color(sc(0xe8e8e8)).font_size(12.0)
    .border({ width: @style.Edge::all(1.0), color: sc(0x1b1b1b), radius: 4.0 })
}

fn area_container_style(b : AreaBox) -> @style.Style {
  box_rect_style(b.x, b.y, b.w, b.h).bg(sc(0x303030)).overflow(@style.Overflow::Hidden)
}

fn tb_num_style(w : Double) -> @style.Style {
  @style.Style::new().width(w).height(20.0).shrink(1.0)
}
