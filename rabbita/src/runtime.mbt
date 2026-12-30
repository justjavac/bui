// Rendering runtime: HTML tree -> computed styles -> crater layout ->
// immediate-mode painting with `@kit.Raster`, plus hit testing / event bubbling.

///|
priv struct UiNode {
  layout_id : String
  id : String
  tag : String
  attrs : Attrs
  flags : @style.StateFlags
  style : @style.ComputedStyle
  children : Array[UiNode]
  text : String?
  laid : LaidOutText?
}

///|
priv struct RNode {
  id : String
  path : String
  tag : String
  attrs : Attrs
  flags : @style.StateFlags
  style : @style.ComputedStyle
  x : Double
  y : Double
  w : Double
  h : Double
  parent : Int32
  text : String?
  laid : LaidOutText?
  focusable : Bool
  scroll_x : Double
  scroll_y : Double
}

///|
fn to_rgba(c : @style.Color) -> @kit.Rgba {
  {
    r: c.r.to_double() / 255.0,
    g: c.g.to_double() / 255.0,
    b: c.b.to_double() / 255.0,
    a: c.a,
  }
}

///|
fn dim_px(d : @style.Dim, base : Double) -> Double {
  match d {
    @style.Px(v) => v
    @style.Percent(v) => base * v / 100.0
    @style.Auto => 0.0
  }
}

///|
fn font_flags(cs : @style.ComputedStyle) -> Int32 {
  let mut f = 0
  if cs.font_weight >= 600.0 {
    f = f | @kit.FONT_BOLD
  }
  if cs.italic {
    f = f | @kit.FONT_ITALIC
  }
  if cs.underline {
    f = f | @kit.FONT_UNDERLINE
  }
  f
}

///|
/// Default (user-agent-like) style for common HTML tags; author `style` is
/// merged on top of this.
fn tag_default_style(tag : String) -> @style.Style {
  match tag {
    "h1" =>
      @style.Style::new()
      .font_size(28.0)
      .bold()
      .line_height(1.25)
      .margin(@style.Edge::trbl(8.0, 0.0, 8.0, 0.0))
    "h2" =>
      @style.Style::new()
      .font_size(22.0)
      .bold()
      .line_height(1.25)
      .margin(@style.Edge::trbl(8.0, 0.0, 4.0, 0.0))
    "h3" =>
      @style.Style::new()
      .font_size(18.0)
      .bold()
      .line_height(1.25)
      .margin(@style.Edge::trbl(6.0, 0.0, 4.0, 0.0))
    "p" =>
      @style.Style::new()
      .line_height(1.4)
      .margin(@style.Edge::trbl(4.0, 0.0, 4.0, 0.0))
    "button" =>
      @style.Style::new()
      .padding(@style.Edge::xy(12.0, 6.0))
      .margin(@style.Edge::all(4.0))
      .bg(@style.Color::rgb(69, 71, 90))
      .fg(@style.Color::rgb(230, 232, 245))
      .radius(4.0)
      .line_height(1.2)
    "input" =>
      @style.Style::new()
      .height(26.0)
      .min_width(120.0)
      .padding(@style.Edge::xy(6.0, 2.0))
      .bg(@style.Color::rgb(24, 24, 37))
      .border(
        @style.Border::new(1.0, @style.Color::rgb(69, 71, 90)).radius(4.0),
      )
    "textarea" =>
      @style.Style::new()
      .height(60.0)
      .min_width(120.0)
      .padding(@style.Edge::xy(6.0, 4.0))
      .bg(@style.Color::rgb(24, 24, 37))
      .border(
        @style.Border::new(1.0, @style.Color::rgb(69, 71, 90)).radius(4.0),
      )
    "select" => @style.Style::new().width(120.0).height(21.0)
    "option" | "optgroup" => @style.Style::new().display_none().visible(false)
    "span" => @style.Style::new()
    _ => @style.Style::new()
  }
}

///|
/// Converts an `Html` forest into a `UiNode` forest, resolving styles against
/// the parent element and measuring text leaves with the kit text engine.
///|
/// Author `Style` merged over the UA/tag default style (before interaction
/// `flags` and parent inheritance are resolved).
fn elem_style_patch(tag : String, attrs : @html.Attrs) -> @style.Style {
  let author = attrs.style.unwrap_or(@style.Style::new())
  let mut base = tag_default_style(tag)
  let input_hidden = tag == "input" && attrs.get("type") == Some("hidden")
  if tag == "input" && !input_hidden {
    match attrs.get("type") {
      Some("checkbox") | Some("radio") =>
        base = @style.Style::new().width(20.0).height(19.0)
      Some("range") => base = @style.Style::new().width(129.0).height(16.0)
      _ => ()
    }
  }
  // HTML `hidden` is a UA `display: none` rule (explicit author `display`
  // may override it); `<input type="hidden">` is never displayed. Applying
  // `visible(false)` alongside `display_none` matches the `option` default.
  let hidden_css = @style.Style::new().display_none().visible(false)
  if attrs.hidden {
    base = base.merge(hidden_css)
  }
  if input_hidden {
    base.merge(author).merge(hidden_css)
  } else {
    base.merge(author)
  }
}


fn build_nodes(
  html : Html,
  parent_style : @style.ComputedStyle,
  theme : @style.Theme,
  path : String,
  flags_map : Map[String, @style.StateFlags],
  wrap_widths : Map[String, Double],
  overrides : Map[String, @style.ComputedStyle],
  style_sink : Map[String, @style.ComputedStyle]?,
) -> Array[UiNode] {
  match html {
    HNothing => []
    HFragment(kids) => {
      let out : Array[UiNode] = []
      for i = 0; i < kids.length(); i = i + 1 {
        let sub = build_nodes(
          kids[i],
          parent_style,
          theme,
          path + "_" + i.to_string(),
          flags_map,
          wrap_widths,
          overrides,
          style_sink,
        )
        for j = 0; j < sub.length(); j = j + 1 {
          out.push(sub[j])
        }
      }
      out
    }
    HText(s) => {
      let max_w = match wrap_widths.get(path) {
        Some(v) => v
        None => 0.0
      }
      let laid = layout_text(s, parent_style, max_width=max_w)
      let natural = measure_line_width(s, parent_style)
      let box_w = if max_w > 0.0 && natural > max_w + 0.0001 {
        max_w
      } else {
        laid.width
      }
      // Text leaves inherit typography, colour and element opacity from the
      // parent, but never box/position/transform/margin/padding properties:
      // copying those would double-position text and break shrink-to-fit boxes.
      let zero_b = parent_style.border
      let leaf_style : @style.ComputedStyle = {
        ..parent_style,
        display: @style.Block,
        position: @style.Static,
        left: @style.Auto,
        right: @style.Auto,
        top: @style.Auto,
        bottom: @style.Auto,
        z_index: 0,
        width: @style.Px(box_w),
        height: @style.Px(laid.height),
        min_width: @style.Auto,
        max_width: @style.Auto,
        min_height: @style.Auto,
        max_height: @style.Auto,
        margin: @style.Edge::zero(),
        padding: @style.Edge::zero(),
        box_sizing: @style.ContentBox,
        border: { ..zero_b, width: @style.Edge::zero(), radius: 0.0, },
        corners: None,
        shadow: [],
        bg_paint: @style.Solid(@style.Color::transparent()),
        transform: @style.Transform::new(),
        transform_origin: @style.Origin::center(),
        filter: [],
        backdrop: [],
        clip_path: None,
        overflow_x: @style.Visible,
        overflow_y: @style.Visible,
      }
      [
        {
          layout_id: path,
          id: path,
          tag: "#text",
          attrs: @html.Attrs::build(),
          flags: @style.StateFlags::none(),
          style: leaf_style,
          children: [],
          text: Some(s),
          laid: Some(laid),
        },
      ]
    }
    HElement(tag, attrs, kids) => {
      let patch = elem_style_patch(tag, attrs)
      let flags = elem_node_flags(attrs, path, flags_map)
      let cs = @style.resolve(patch, parent=parent_style, theme~, flags~)
      match style_sink {
        Some(sink) => sink[path] = cs
        None => ()
      }
      let eff_cs = match overrides.get(path) {
        Some(o) => o
        None => cs
      }
      let children : Array[UiNode] = []
      for i = 0; i < kids.length(); i = i + 1 {
        let sub = build_nodes(
          kids[i],
          eff_cs,
          theme,
          path + "_" + i.to_string(),
          flags_map,
          wrap_widths,
          overrides,
          style_sink,
        )
        for j = 0; j < sub.length(); j = j + 1 {
          children.push(sub[j])
        }
      }
      let node_id = match attrs.id {
        Some(v) => v
        None => path
      }
      [
        {
          layout_id: path,
          id: node_id,
          tag,
          attrs,
          flags,
          style: eff_cs,
          children,
          text: None,
          laid: None,
        },
      ]
    }
  }
}

///|
fn node_to_spec(n : UiNode) -> @style.LayoutSpec {
  let kids = n.children.map(node_to_spec)
  @style.LayoutSpec::new(n.layout_id, n.style, children=kids)
}

///|
fn zero_box(id : String) -> @style.LayoutBox {
  { id, x: 0.0, y: 0.0, width: 0.0, height: 0.0, children: [], }
}

///|
fn is_focusable_tag(tag : String) -> Bool {
  match tag {
    "input" | "textarea" | "select" | "button" | "a" => true
    _ => false
  }
}

///|
fn flatten_nodes(
  n : UiNode,
  box : @style.LayoutBox,
  parent : Int32,
  ox : Double,
  oy : Double,
  scroll_map : Map[String, (Double, Double)],
  out : Array[RNode],
) -> Unit {
  let ax = ox + box.x
  let ay = oy + box.y
  let idx = out.length()
  let focusable = n.tag != "#text" &&
    (is_focusable_tag(n.tag) || n.attrs.get("tabindex") is Some(_))
  let sc = match scroll_map.get(n.layout_id) {
    Some(v) => v
    None => (0.0, 0.0)
  }
  out.push({
    id: n.id,
    path: n.layout_id,
    tag: n.tag,
    attrs: n.attrs,
    flags: n.flags,
    style: n.style,
    x: ax,
    y: ay,
    w: box.width,
    h: box.height,
    parent,
    text: n.text,
    laid: n.laid,
    focusable,
    scroll_x: sc.0,
    scroll_y: sc.1,
  })
  for i = 0; i < n.children.length(); i = i + 1 {
    let child_box = if i < box.children.length() {
      box.children[i]
    } else {
      zero_box(n.children[i].layout_id)
    }
    flatten_nodes(n.children[i], child_box, idx, ax, ay, scroll_map, out)
  }
}

///|
/// Computes the render node array for an `Html` tree in a `w` x `h` viewport.

///|
/// Inner width available to a child's content box of `parent`.
fn parent_inner_width(parent : RNode) -> Double {
  let cs = parent.style
  let pl = dim_px(cs.padding.left, parent.w)
  let pr = dim_px(cs.padding.right, parent.w)
  let bl = dim_px(cs.border.width.left, parent.w)
  let br = dim_px(cs.border.width.right, parent.w)
  let v = parent.w - pl - pr - bl - br
  if v < 0.0 {
    0.0
  } else {
    v
  }
}

///|
/// Runs up to 4 layout passes starting from `start_wraps`, iterating text wrap
/// widths until they stabilize. Returns `(nodes, converged, last_wraps)`.
fn layout_pass_loop(
  html : Html,
  w : Int32,
  h : Int32,
  theme : @style.Theme,
  flags_map : Map[String, @style.StateFlags],
  overrides : Map[String, @style.ComputedStyle],
  style_sink : Map[String, @style.ComputedStyle]?,
  scroll_map : Map[String, (Double, Double)],
  start_wraps : Map[String, Double],
) -> (Array[RNode], Bool, Map[String, Double]) {
  let root_style = @style.resolve(
    @style.Style::new()
    .flex_col()
    .size(width=w.to_double(), height=h.to_double()),
    theme~,
  )
  let mut wraps = start_wraps.copy()
  let mut out : Array[RNode] = []
  for _iter = 0; _iter < 4; _iter = _iter + 1 {
    let top = build_nodes(
      html, root_style, theme, "n", flags_map, wraps, overrides, style_sink,
    )
    let root_node : UiNode = {
      layout_id: "__root",
      id: "__root",
      tag: "__root",
      attrs: @html.Attrs::build(),
      flags: @style.StateFlags::none(),
      style: root_style,
      children: top,
      text: None,
      laid: None,
    }
    let spec = node_to_spec(root_node)
    let lb = @style.compute_layout(spec, w.to_double(), h.to_double())
    let nodes : Array[RNode] = []
    flatten_nodes(root_node, lb, -1, 0.0, 0.0, scroll_map, nodes)
    out = nodes
    let next_wraps : Map[String, Double] = Map([])
    let mut changed = false
    for i = 0; i < nodes.length(); i = i + 1 {
      let n = nodes[i]
      if n.tag == "#text" && n.parent >= 0 {
        let avail = parent_inner_width(nodes[n.parent])
        next_wraps[n.path] = avail
        match wraps.get(n.path) {
          Some(old) => if (old - avail).abs() > 0.01 { changed = true }
          None => changed = true
        }
      }
    }
    if !changed {
      return (out, true, next_wraps)
    }
    wraps = next_wraps
  }
  (out, false, wraps)
}


///|
/// Computes the laid-out render tree by running `layout_pass_loop` from an
/// empty `wraps` map so the text-wrap convergence trajectory and fixed point
/// match the uncached reference layout exactly (warm seeds can lock
/// shrink-to-fit boxes into a narrower wrapped fixed point). Returns
/// `(nodes, converged)`; geometry is only cacheable when `converged`.
fn layout_html_iter(
  html : Html,
  w : Int32,
  h : Int32,
  theme : @style.Theme,
  flags_map : Map[String, @style.StateFlags],
  overrides : Map[String, @style.ComputedStyle],
  style_sink : Map[String, @style.ComputedStyle]?,
  scroll_map : Map[String, (Double, Double)],
) -> (Array[RNode], Bool) {
  let (out, conv, _nw) = layout_pass_loop(
    html, w, h, theme, flags_map, overrides, style_sink, scroll_map, Map([]),
  )
  (out, conv)
}


///|
fn overflow_clips(cs : @style.ComputedStyle) -> Bool {
  cs.overflow_x != @style.Visible || cs.overflow_y != @style.Visible
}

///|
fn intersect_clip(
  parent : (Int32, Int32, Int32, Int32)?,
  child : (Int32, Int32, Int32, Int32),
) -> (Int32, Int32, Int32, Int32) {
  match parent {
    None => child
    Some(p) => {
      let x0 = if p.0 > child.0 { p.0 } else { child.0 }
      let y0 = if p.1 > child.1 { p.1 } else { child.1 }
      let x1 = if p.0 + p.2 < child.0 + child.2 {
        p.0 + p.2
      } else {
        child.0 + child.2
      }
      let y1 = if p.1 + p.3 < child.1 + child.3 {
        p.1 + p.3
      } else {
        child.1 + child.3
      }
      let w = x1 - x0
      let h = y1 - y0
      (x0, y0, if w < 0 { 0 } else { w }, if h < 0 { 0 } else { h })
    }
  }
}

///|
/// Walks descendants of `nodes[idx]` collecting the maximum right/bottom
/// extent relative to `(nx, ny)` (used for scroll ranges and scrollbars).
fn scroll_extent_walk(
  nodes : Array[RNode],
  children : Array[Array[Int32]],
  idx : Int32,
  nx : Double,
  ny : Double,
  acc : FixedArray[Double],
) -> Unit {
  let kids = children[idx]
  for k = 0; k < kids.length(); k = k + 1 {
    let ci = kids[k]
    let c = nodes[ci]
    let rw = c.x + c.w - nx
    let rh = c.y + c.h - ny
    if rw > acc[0] {
      acc[0] = rw
    }
    if rh > acc[1] {
      acc[1] = rh
    }
    scroll_extent_walk(nodes, children, ci, nx, ny, acc)
  }
}

///|
fn scroll_content_extent(
  nodes : Array[RNode],
  children : Array[Array[Int32]],
  idx : Int32,
) -> (Double, Double) {
  let n = nodes[idx]
  let acc : FixedArray[Double] = FixedArray::make(2, 0.0)
  acc[0] = n.w
  acc[1] = n.h
  scroll_extent_walk(nodes, children, idx, n.x, n.y, acc)
  (acc[0], acc[1])
}

///|
/// Paints scrollbars (6 px rounded track + thumb) for `overflow: scroll/auto`
/// containers whose content overflows on each axis.
fn paint_scrollbars(
  raster : @kit.Raster,
  nodes : Array[RNode],
  children : Array[Array[Int32]],
  ci : Int32,
  ox : Double,
  oy : Double,
) -> Unit {
  let n = nodes[ci]
  let cs = n.style
  let can_x = cs.overflow_x == @style.Scroll || cs.overflow_x == @style.Auto
  let can_y = cs.overflow_y == @style.Scroll || cs.overflow_y == @style.Auto
  if !can_x && !can_y {
    return
  }
  let (ext_w, ext_h) = scroll_content_extent(nodes, children, ci)
  let show_x = can_x && (cs.overflow_x == @style.Scroll || ext_w > n.w + 0.5)
  let show_y = can_y && (cs.overflow_y == @style.Scroll || ext_h > n.h + 0.5)
  if !show_x && !show_y {
    return
  }
  let nx = n.x + ox
  let ny = n.y + oy
  let track_col : @kit.Rgba = { r: 1.0, g: 1.0, b: 1.0, a: 0.08, }
  let thumb_col : @kit.Rgba = { r: 0.65, g: 0.7, b: 0.8, a: 0.55, }
  let bar = 6.0
  if show_y {
    let tx = nx + n.w - bar - 2.0
    let ty = ny + 2.0
    let th = n.h - 4.0
    if th > 0.0 {
      raster.round_rect(tx, ty, bar, th, 3.0, track_col)
      if ext_h > n.h + 0.5 {
        let mut thumb_h = th * n.h / ext_h
        if thumb_h < 12.0 {
          thumb_h = 12.0
        }
        if thumb_h > th {
          thumb_h = th
        }
        let max_scroll = ext_h - n.h
        let frac = if max_scroll > 0.0 {
          fx_clamp01(n.scroll_y / max_scroll)
        } else {
          0.0
        }
        let ty2 = ty + (th - thumb_h) * frac
        raster.round_rect(tx, ty2, bar, thumb_h, 3.0, thumb_col)
      }
    }
  }
  if show_x {
    let tx = nx + 2.0
    let ty = ny + n.h - bar - 2.0
    let tw = n.w - 4.0
    if tw > 0.0 {
      raster.round_rect(tx, ty, tw, bar, 3.0, track_col)
      if ext_w > n.w + 0.5 {
        let mut thumb_w = tw * n.w / ext_w
        if thumb_w < 12.0 {
          thumb_w = 12.0
        }
        if thumb_w > tw {
          thumb_w = tw
        }
        let max_scroll = ext_w - n.w
        let frac = if max_scroll > 0.0 {
          fx_clamp01(n.scroll_x / max_scroll)
        } else {
          0.0
        }
        let tx2 = tx + (tw - thumb_w) * frac
        raster.round_rect(tx2, ty, thumb_w, bar, 3.0, thumb_col)
      }
    }
  }
}

///|
/// Paints the children of an overflow-clipping node with rounded corners into
/// a pooled offscreen layer masked by the rounded border box, then composites
/// it back at the node's box (so `overflow: hidden` + `border-radius` clips
/// children to the rounded shape). Child painting and C rounded-mask blit are
/// restricted to `dmg` (already included in `raster`'s main clip) when given.
fn paint_children_rounded_clip(
  raster : @kit.Raster,
  nodes : Array[RNode],
  children : Array[Array[Int32]],
  ci : Int32,
  clip : (Int32, Int32, Int32, Int32)?,
  ox : Double,
  oy : Double,
  n : RNode,
  cull~ : Bool = false,
  dmg? : (Int32, Int32, Int32, Int32),
) -> Unit {
  let lx = fx_floor_int(n.x + ox)
  let ly = fx_floor_int(n.y + oy)
  let full_lw = fx_ceil_int(n.x + ox + n.w) - lx
  let full_lh = fx_ceil_int(n.y + oy + n.h) - ly
  let mut lw = full_lw
  let mut lh = full_lh
  if lw > 32768 {
    lw = 32768
  }
  if lh > 32768 {
    lh = 32768
  }
  if lw <= 0 || lh <= 0 {
    return
  }
  while lw.to_int64() * lh.to_int64() > MAX_FX_PIXELS {
    lw = lw / 2
    lh = lh / 2
  }
  let off = match lease_off_raster(lw, lh) {
    Some(r) => r
    None => return
  }
  let c_base = match clip {
    Some(c) => intersect_clip(Some((0, 0, lw, lh)), (c.0 - lx, c.1 - ly, c.2, c.3))
    None => (0, 0, lw, lh)
  }
  let mut c_use = c_base
  let mut dmg_local : (Int32, Int32, Int32, Int32)? = None
  match dmg {
    Some(d) if d.2 > 0 && d.3 > 0 => {
      let dl = (d.0 - lx, d.1 - ly, d.2, d.3)
      c_use = intersect_clip(Some(c_base), dl)
      dmg_local = Some(dl)
    }
    _ => ()
  }
  if c_use.2 <= 0 || c_use.3 <= 0 {
    return_off_raster(lw, lh, off)
    return
  }
  apply_raster_clip(off, c_use)
  let sox = ox - lx.to_double() - n.scroll_x
  let soy = oy - ly.to_double() - n.scroll_y
  paint_children(off, nodes, children, ci, Some(c_use), sox, soy, cull~, dmg?=dmg_local)
  let corners = n.style.corners4()
  if lw == full_lw && lh == full_lh {
    let p = FixedArray::make(16, 0.0)
    p[0] = lx.to_double()
    p[1] = ly.to_double()
    p[2] = lw.to_double()
    p[3] = lh.to_double()
    p[4] = 2.0
    p[5] = n.x + ox - lx.to_double()
    p[6] = n.y + oy - ly.to_double()
    p[7] = n.w
    p[8] = n.h
    p[9] = corners.top_left
    p[10] = corners.top_right
    p[11] = corners.bottom_right
    p[12] = corners.bottom_left
    if ui_layer_comp_c_ffi(off.raw(), raster.raw(), p, g_empty_fspec) != 0 {
      return_off_raster(lw, lh, off)
      return
    }
  }
  let off_px = match off.pixels() {
    Some(px) => px
    None => {
      return_off_raster(lw, lh, off)
      return
    }
  }
  let buf = off_px.to_fixedarray()
  return_off_raster(lw, lh, off)
  fx_mask_rounded_layer(
    buf,
    lw,
    lh,
    n.x + ox - lx.to_double(),
    n.y + oy - ly.to_double(),
    n.w,
    n.h,
    corners,
  )
  let bytes = fx_bytes(buf)
  raster.image(
    lx.to_double(),
    ly.to_double(),
    lw.to_double(),
    lh.to_double(),
    bytes,
    lw,
    lh,
  )
}

///|
/// Paints one node without creating a layer (plain elements and text).
fn paint_node_direct(
  raster : @kit.Raster,
  nodes : Array[RNode],
  children : Array[Array[Int32]],
  ci : Int32,
  clip : (Int32, Int32, Int32, Int32)?,
  ox : Double,
  oy : Double,
  cull~ : Bool = false,
  dmg? : (Int32, Int32, Int32, Int32),
) -> Unit {
  let n = nodes[ci]
  if n.tag == "#text" {
    paint_text(raster, n, ox, oy)
    return
  }
  paint_element(raster, n, ox, oy)
  let corners = n.style.corners4()
  let mut new_clip = clip
  let mut changed = false
  let mut rounded_clip = false
  if overflow_clips(n.style) && n.w > 0.0 && n.h > 0.0 {
    let rx = fx_floor_int(n.x + ox)
    let ry = fx_floor_int(n.y + oy)
    let r = (
      rx,
      ry,
      fx_ceil_int(n.x + ox + n.w) - rx,
      fx_ceil_int(n.y + oy + n.h) - ry,
    )
    new_clip = Some(intersect_clip(clip, r))
    if corners.any() {
      rounded_clip = true
    } else {
      set_main_clip(raster, combine_dmg_clip(dmg, new_clip))
      changed = true
    }
  }
  if rounded_clip {
    paint_children_rounded_clip(raster, nodes, children, ci, clip, ox, oy, n, cull~, dmg?)
  } else {
    paint_children(
      raster,
      nodes,
      children,
      ci,
      new_clip,
      ox - n.scroll_x,
      oy - n.scroll_y,
      cull~,
      dmg?,
    )
  }
  if changed {
    set_main_clip(raster, combine_dmg_clip(dmg, clip))
  }
  paint_scrollbars(raster, nodes, children, ci, ox, oy)
}

///|
/// Builds the effective transform homography of a node in its own local
/// coordinates: a parent's `perspective` value is prepended, then the node's
/// own `transform` list is applied around its `transform-origin`.
fn node_homography(nodes : Array[RNode], n : RNode) -> @style.Homography {
  let funcs : Array[@style.TransformFunc] = []
  if n.parent >= 0 && n.parent < nodes.length() {
    match nodes[n.parent].style.perspective {
      Some(d) => if d > 0.0 { funcs.push(@style.Perspective(d)) }
      None => ()
    }
  }
  for i = 0; i < n.style.transform.funcs.length(); i = i + 1 {
    funcs.push(n.style.transform.funcs[i])
  }
  @style.Transform::from_funcs(funcs).to_homography_origin(
    n.w,
    n.h,
    n.style.transform_origin,
  )
}

///|
/// Sets a raster clip rectangle, using kit's offscreen 1x1 rectangle for an
/// empty intersection (`BUI_raster_set_clip` treats `w <= 0` as "reset clip").
fn apply_raster_clip(
  raster : @kit.Raster,
  c : (Int32, Int32, Int32, Int32),
) -> Unit {
  if c.2 <= 0 || c.3 <= 0 {
    raster.set_clip(-10, -10, 1, 1)
  } else {
    raster.set_clip(c.0, c.1, c.2, c.3)
  }
}

///|
fn set_main_clip(
  raster : @kit.Raster,
  c : (Int32, Int32, Int32, Int32)?,
) -> Unit {
  match c {
    Some(cc) => apply_raster_clip(raster, cc)
    None => raster.set_clip_none()
  }
}

///|
fn combine_dmg_clip(
  dmg : (Int32, Int32, Int32, Int32)?,
  c : (Int32, Int32, Int32, Int32)?,
) -> (Int32, Int32, Int32, Int32)? {
  match (dmg, c) {
    (Some(d), Some(lc)) => Some(intersect_clip(Some(d), lc))
    (Some(d), None) => Some(d)
    (None, Some(lc)) => Some(lc)
    (None, None) => None
  }
}

///|
/// Visual reach (shadows, filters, safety margin) beyond a node's border box
/// when sizing an offscreen layer.
fn layer_node_pad(cs : @style.ComputedStyle) -> Double {
  let mut pad = filter_pad(cs.filter)
  for si = 0; si < cs.shadow.length(); si = si + 1 {
    let sh = cs.shadow[si]
    if !sh.inset && sh.color.a > 0.0 {
      let blur_reach = if sh.blur > 0.0 {
        @math.ceil(sh.blur * 3.0) + 1.0
      } else {
        0.0
      }
      let off_m = if sh.x.abs() > sh.y.abs() { sh.x.abs() } else { sh.y.abs() }
      let reach = blur_reach + sh.spread.abs() + off_m + 4.0
      if reach > pad {
        pad = reach
      }
    }
  }
  if pad < 4.0 {
    4.0
  } else {
    pad
  }
}

///|
/// Accumulates the subtree's painted bounds (in `ci`'s untransformed local
/// coordinate space plus `(ox, oy)` page offset) so an offscreen layer covers
/// overflowing children and `0x0` transform wrappers instead of clipping them.
fn layer_extent_walk(
  nodes : Array[RNode],
  children : Array[Array[Int32]],
  ci : Int32,
  ox : Double,
  oy : Double,
  root : Bool,
  acc : FixedArray[Double],
) -> Unit {
  let n = nodes[ci]
  if !n.style.visible {
    return
  }
  let bx = n.x + ox
  let by = n.y + oy
  let cs = n.style
  let p = layer_node_pad(cs)
  if root || cs.transform.is_empty() {
    let x0 = bx - p
    let y0 = by - p
    let x1 = bx + n.w + p
    let y1 = by + n.h + p
    if x0 < acc[0] {
      acc[0] = x0
    }
    if y0 < acc[1] {
      acc[1] = y0
    }
    if x1 > acc[2] {
      acc[2] = x1
    }
    if y1 > acc[3] {
      acc[3] = y1
    }
  } else {
    let h = @style.Homography::translate(bx, by).mul(node_homography(nodes, n))
    let corners = [(-p, -p), (n.w + p, -p), (n.w + p, n.h + p), (-p, n.h + p)]
    for k = 0; k < 4; k = k + 1 {
      match h.apply(corners[k].0, corners[k].1) {
        Some((px, py)) => {
          if px < acc[0] {
            acc[0] = px
          }
          if py < acc[1] {
            acc[1] = py
          }
          if px > acc[2] {
            acc[2] = px
          }
          if py > acc[3] {
            acc[3] = py
          }
        }
        None => ()
      }
    }
  }
  let cox = ox - n.scroll_x
  let coy = oy - n.scroll_y
  let kids = children[ci]
  for k = 0; k < kids.length(); k = k + 1 {
    layer_extent_walk(nodes, children, kids[k], cox, coy, false, acc)
  }
}

///|
/// Paints a node with a `transform`, `filter`, `clip-path` and/or non-normal
/// `mix-blend-mode` into an offscreen premultiplied layer, post-processes it
/// and composites the result onto `raster`. Ancestor overflow clips apply on
/// `raster` at composite time (after the layer's own transform), never to the
/// pre-transform layer contents.
fn paint_layer_node(
  raster : @kit.Raster,
  nodes : Array[RNode],
  children : Array[Array[Int32]],
  ci : Int32,
  clip : (Int32, Int32, Int32, Int32)?,
  ox : Double,
  oy : Double,
  dmg? : (Int32, Int32, Int32, Int32),
) -> Unit {
  let n = nodes[ci]
  let cs = n.style
  if cs.opacity <= 0.0 {
    return
  }
  let pad = layer_node_pad(cs)
  let base_x = n.x + ox
  let base_y = n.y + oy
  let acc : FixedArray[Double] = match g_paint_bounds.val {
    Some(b) =>
      if ci < b.lminx.length() && b.lsok[ci] {
        [
          base_x + b.lminx[ci],
          base_y + b.lminy[ci],
          base_x + b.lmaxx[ci],
          base_y + b.lmaxy[ci],
        ]
      } else {
        let a : FixedArray[Double] = [
          base_x - pad,
          base_y - pad,
          base_x + n.w + pad,
          base_y + n.h + pad,
        ]
        layer_extent_walk(nodes, children, ci, ox, oy, true, a)
        a
      }
    None => {
      let a : FixedArray[Double] = [
        base_x - pad,
        base_y - pad,
        base_x + n.w + pad,
        base_y + n.h + pad,
      ]
      layer_extent_walk(nodes, children, ci, ox, oy, true, a)
      a
    }
  }
  // Restrict the layer buffer to the preimage of the visible page rect
  // (viewport ∩ ancestor clip) under this layer's own transform, plus `pad`
  // for filter/shadow sampling. Ancestor overflow clipping itself is applied
  // by `raster` (which carries that clip) when compositing after the
  // transform — so children translated into view render, off-screen
  // carousel/list items outside view do not bloat the layer buffer.
  let vw = raster.width()
  let vh = raster.height()
  let vis = match clip {
    Some(c) => intersect_clip(Some((0, 0, vw, vh)), c)
    None => (0, 0, vw, vh)
  }
  if vis.2 <= 0 || vis.3 <= 0 {
    return
  }
  let h_local = node_homography(nodes, n)
  let mut vx0 = acc[0]
  let mut vy0 = acc[1]
  let mut vx1 = acc[2]
  let mut vy1 = acc[3]
  match
    (if h_local.g == 0.0 && h_local.h == 0.0 { h_local.invert() } else { None }) {
    Some(inv) => {
      let corners = [
        (vis.0.to_double(), vis.1.to_double()),
        ((vis.0 + vis.2).to_double(), vis.1.to_double()),
        ((vis.0 + vis.2).to_double(), (vis.1 + vis.3).to_double()),
        (vis.0.to_double(), (vis.1 + vis.3).to_double()),
      ]
      let mut x0 = 1000000000.0
      let mut y0 = 1000000000.0
      let mut x1 = -1000000000.0
      let mut y1 = -1000000000.0
      let mut any = false
      for k = 0; k < 4; k = k + 1 {
        match inv.apply(corners[k].0 - base_x, corners[k].1 - base_y) {
          Some((qx, qy)) => {
            let ax = base_x + qx
            let ay = base_y + qy
            if ax < x0 {
              x0 = ax
            }
            if ay < y0 {
              y0 = ay
            }
            if ax > x1 {
              x1 = ax
            }
            if ay > y1 {
              y1 = ay
            }
            any = true
          }
          None => ()
        }
      }
      if any {
        vx0 = x0 - pad
        vy0 = y0 - pad
        vx1 = x1 + pad
        vy1 = y1 + pad
      }
    }
    None => ()
  }
  if vx0 > acc[0] {
    acc[0] = vx0
  }
  if vy0 > acc[1] {
    acc[1] = vy0
  }
  if vx1 < acc[2] {
    acc[2] = vx1
  }
  if vy1 < acc[3] {
    acc[3] = vy1
  }
  let lx = fx_floor_int(acc[0])
  let ly = fx_floor_int(acc[1])
  let mut lw = fx_ceil_int(acc[2]) - lx
  let mut lh = fx_ceil_int(acc[3]) - ly
  if lw > 32768 {
    lw = 32768
  }
  if lh > 32768 {
    lh = 32768
  }
  if lw <= 0 || lh <= 0 {
    return
  }
  // Bound total layer pixels (not just per-side length) so `w * h * 4` never
  // overflows Int32 in pixel buffers or allocates multi-gigabyte buffers.
  while lw.to_int64() * lh.to_int64() > MAX_FX_PIXELS {
    lw = lw / 2
    lh = lh / 2
  }
  let off = match lease_off_raster(lw, lh) {
    Some(r) => r
    None => return
  }
  let sox = ox - lx.to_double()
  let soy = oy - ly.to_double()
  // CSS group opacity: paint the element's own box at full alpha inside the
  // offscreen layer, then multiply the whole layer by `cs.opacity` once when
  // compositing (so child backgrounds/text fade together, once).
  let layer_nodes = if cs.opacity < 1.0 {
    let arr = nodes.copy()
    arr[ci] = { ..n, style: { ..cs, opacity: 1.0, }, }
    arr
  } else {
    nodes
  }
  paint_node_direct(off, layer_nodes, children, ci, None, sox, soy)
  let hmap = if cs.transform.is_empty() {
    @style.Homography::translate(lx.to_double(), ly.to_double())
  } else {
    // The homography is in element-local coordinates around transform-origin;
    // conjugate it into the layer's coordinate space (layer origin = lx/ly,
    // source coordinates = layer pixel coords).
    let h_local = node_homography(nodes, n)
    let olx = base_x - lx.to_double()
    let oly = base_y - ly.to_double()
    @style.Homography::translate(base_x, base_y)
    .mul(h_local)
    .mul(@style.Homography::translate(0.0 - olx, 0.0 - oly))
  }
  if cs.clip_path is None && cs.mix_blend_mode == @style.Normal && hmap_pure_translation(hmap) {
    match c_filter_specs(cs.filter) {
      Some(fs) => {
        let p = FixedArray::make(16, 0.0)
        p[0] = hmap.c
        p[1] = hmap.f
        p[2] = lw.to_double()
        p[3] = lh.to_double()
        p[4] = 0.0
        p[13] = cs.opacity
        p[14] = if cs.opacity < 1.0 { 1.0 } else { 0.0 }
        if ui_layer_comp_c_ffi(off.raw(), raster.raw(), p, fs) != 0 {
          return_off_raster(lw, lh, off)
          return
        }
      }
      None => ()
    }
  }
  // Non-translation transform layers without extra filters/opacity go straight
  // from pooled offscreen pixels through the C homography compositor, with loop
  // bounds cropped to the optional main-raster damage rectangle (`dmg`).
  if cs.clip_path is None &&
    cs.mix_blend_mode == @style.Normal &&
    cs.filter.length() == 0 &&
    cs.opacity >= 1.0 {
    match hmap.invert() {
      Some(inv) => {
        let m = normal_comp_params(hmap, inv, false, dmg)
        if ui_composite_normal_c_ffi(
            off.raw(),
            raster.raw(),
            b"",
            lw,
            lh,
            m,
          ) !=
          0 {
          return_off_raster(lw, lh, off)
          return
        }
      }
      None => {
        return_off_raster(lw, lh, off)
        return
      }
    }
  }
  let off_px = match off.pixels() {
    Some(px) => px
    None => {
      return_off_raster(lw, lh, off)
      return
    }
  }
  let buf = off_px.to_fixedarray()
  return_off_raster(lw, lh, off)
  if cs.opacity < 1.0 {
    let np = lw * lh
    for pi = 0; pi < np; pi = pi + 1 {
      fx_scale_px(buf, pi * 4, cs.opacity)
    }
  }
  if cs.filter.length() > 0 {
    apply_filters(buf, lw, lh, cs.filter)
  }
  match cs.clip_path {
    Some(cp) =>
      fx_mask_clip_path_layer(
        buf,
        lw,
        lh,
        base_x - lx.to_double(),
        base_y - ly.to_double(),
        n.w,
        n.h,
        cp,
      )
    None => ()
  }
  fx_composite_layer(raster, buf, lw, lh, hmap, cs.mix_blend_mode, dmg?)
}

///|
/// Paints a node's child list in stable z-index order. Children with a
/// transform, filter, clip-path or blend mode go through an offscreen layer;
/// `backdrop-filter` is applied to the backdrop before the child is painted.
/// Ancestors may shift the painted coordinate system by `(ox, oy)`.
priv struct PaintBounds {
  lminx : FixedArray[Double]
  lminy : FixedArray[Double]
  lmaxx : FixedArray[Double]
  lmaxy : FixedArray[Double]
  lsok : FixedArray[Bool]
  rminx : FixedArray[Double]
  rminy : FixedArray[Double]
  rmaxx : FixedArray[Double]
  rmaxy : FixedArray[Double]
  rsafe : FixedArray[Bool]
}

///|
let g_paint_bounds : Ref[PaintBounds?] = Ref(None)

///|
/// Computes O(N) local (`L`) and parent-surface (`R`) painted subtree bounds.
/// `L[i]` bounds what lands inside `i`'s offscreen layer in `i`'s local
/// pre-transform coordinates relative to `i`'s box origin; `R[i]` bounds
/// `i`'s rendered subtree on its parent's surface relative to `i`'s
/// untransformed origin. Perspective subtrees are never used for page culling.
fn compute_paint_bounds(
  nodes : Array[RNode],
  children : Array[Array[Int32]],
) -> PaintBounds {
  let ncount = nodes.length()
  let lminx : FixedArray[Double] = FixedArray::make(ncount, 0.0)
  let lminy : FixedArray[Double] = FixedArray::make(ncount, 0.0)
  let lmaxx : FixedArray[Double] = FixedArray::make(ncount, 0.0)
  let lmaxy : FixedArray[Double] = FixedArray::make(ncount, 0.0)
  let lsok : FixedArray[Bool] = FixedArray::make(ncount, true)
  let rminx : FixedArray[Double] = FixedArray::make(ncount, 0.0)
  let rminy : FixedArray[Double] = FixedArray::make(ncount, 0.0)
  let rmaxx : FixedArray[Double] = FixedArray::make(ncount, 0.0)
  let rmaxy : FixedArray[Double] = FixedArray::make(ncount, 0.0)
  let rsafe : FixedArray[Bool] = FixedArray::make(ncount, true)
  for ii = ncount - 1; ii >= 0; ii = ii - 1 {
    let i = ii
    let n = nodes[i]
    let cs = n.style
    let p = layer_node_pad(cs)
    let mut lx0 = 0.0 - p
    let mut ly0 = 0.0 - p
    let mut lx1 = n.w + p
    let mut ly1 = n.h + p
    let mut lok = true
    let mut rok = true
    let kids = children[i]
    for k = 0; k < kids.length(); k = k + 1 {
      let c = kids[k]
      if !nodes[c].style.visible || nodes[c].style.opacity <= 0.0 {
        continue
      }
      let dx = nodes[c].x - n.x - n.scroll_x
      let dy = nodes[c].y - n.y - n.scroll_y
      let cx0 = dx + rminx[c]
      let cy0 = dy + rminy[c]
      let cx1 = dx + rmaxx[c]
      let cy1 = dy + rmaxy[c]
      if cx0 < lx0 {
        lx0 = cx0
      }
      if cy0 < ly0 {
        ly0 = cy0
      }
      if cx1 > lx1 {
        lx1 = cx1
      }
      if cy1 > ly1 {
        ly1 = cy1
      }
      if !lsok[c] {
        lok = false
      }
      if !rsafe[c] {
        rok = false
      }
    }
    lminx[i] = lx0
    lminy[i] = ly0
    lmaxx[i] = lx1
    lmaxy[i] = ly1
    lsok[i] = lok
    if cs.transform.is_empty() {
      rminx[i] = lx0
      rminy[i] = ly0
      rmaxx[i] = lx1
      rmaxy[i] = ly1
      rsafe[i] = rok
    } else {
      let h_local = node_homography(nodes, n)
      if h_local.g != 0.0 || h_local.h != 0.0 {
        // Perspective / non-affine: keep a conservative box (never cull it).
        rminx[i] = lx0.min(0.0 - p)
        rminy[i] = ly0.min(0.0 - p)
        rmaxx[i] = lx1.max(n.w + p)
        rmaxy[i] = ly1.max(n.h + p)
        rsafe[i] = false
      } else {
        let corners = [(lx0, ly0), (lx1, ly0), (lx1, ly1), (lx0, ly1)]
        let mut mx0 = 1000000000.0
        let mut my0 = 1000000000.0
        let mut mx1 = -1000000000.0
        let mut my1 = -1000000000.0
        let mut ok = true
        for k = 0; k < 4; k = k + 1 {
          match h_local.apply(corners[k].0, corners[k].1) {
            Some((ux, uy)) => {
              if ux < mx0 {
                mx0 = ux
              }
              if uy < my0 {
                my0 = uy
              }
              if ux > mx1 {
                mx1 = ux
              }
              if uy > my1 {
                my1 = uy
              }
            }
            None => ok = false
          }
        }
        if ok {
          rminx[i] = mx0 - 4.0
          rminy[i] = my0 - 4.0
          rmaxx[i] = mx1 + 4.0
          rmaxy[i] = my1 + 4.0
          rsafe[i] = rok
        } else {
          rminx[i] = lx0
          rminy[i] = ly0
          rmaxx[i] = lx1
          rmaxy[i] = ly1
          rsafe[i] = false
        }
      }
    }
  }
  { lminx, lminy, lmaxx, lmaxy, lsok, rminx, rminy, rmaxx, rmaxy, rsafe, }
}

///|
///|
/// Builds the parent->children adjacency list sorted once per node list in
/// stable `(z_index, original_index)` order (shared by paint and hit-testing).
fn build_paint_children(nodes : Array[RNode]) -> Array[Array[Int32]] {
  let n = nodes.length()
  let children : Array[Array[Int32]] = Array(capacity=n)
  for i = 0; i < n; i = i + 1 {
    children.push([])
  }
  for i = 1; i < n; i = i + 1 {
    let p = nodes[i].parent
    if p >= 0 && p < children.length() {
      children[p].push(i)
    }
  }
  for i = 0; i < n; i = i + 1 {
    let kids = children[i]
    if kids.length() > 1 {
      kids.sort_by(fn(a : Int32, b : Int32) -> Int32 {
        let za = nodes[a].style.z_index
        let zb = nodes[b].style.z_index
        if za < zb {
          -1
        } else if za > zb {
          1
        } else if a < b {
          -1
        } else if a > b {
          1
        } else {
          0
        }
      })
    }
  }
  children
}

fn paint_children(
  raster : @kit.Raster,
  nodes : Array[RNode],
  children : Array[Array[Int32]],
  idx : Int32,
  clip : (Int32, Int32, Int32, Int32)?,
  ox : Double,
  oy : Double,
  cull~ : Bool = false,
  dmg? : (Int32, Int32, Int32, Int32),
) -> Unit {
  // `children` is already in stable `(z_index, original_index)` order.
  let kids = children[idx]
  let vis_clip = match clip {
    Some(c) => intersect_clip(Some((0, 0, raster.width(), raster.height())), c)
    None => (0, 0, raster.width(), raster.height())
  }
  if cull && (vis_clip.2 <= 0 || vis_clip.3 <= 0) {
    return
  }
  let bnds = match g_paint_bounds.val {
    Some(b) => b
    None => {
      let empty_d = FixedArray::make(0, 0.0)
      let empty_b = FixedArray::make(0, false)
      {
        lminx: empty_d,
        lminy: FixedArray::make(0, 0.0),
        lmaxx: FixedArray::make(0, 0.0),
        lmaxy: FixedArray::make(0, 0.0),
        lsok: empty_b,
        rminx: FixedArray::make(0, 0.0),
        rminy: FixedArray::make(0, 0.0),
        rmaxx: FixedArray::make(0, 0.0),
        rmaxy: FixedArray::make(0, 0.0),
        rsafe: empty_b,
      }
    }
  }
  for k = 0; k < kids.length(); k = k + 1 {
    let ci = kids[k]
    let n = nodes[ci]
    if !n.style.visible || n.style.opacity <= 0.0 {
      continue
    }
    if cull && ci < bnds.rsafe.length() && bnds.rsafe[ci] {
      let vx1 = (vis_clip.0 + vis_clip.2).to_double()
      let vy1 = (vis_clip.1 + vis_clip.3).to_double()
      if bnds.rmaxx[ci] + n.x + ox < vis_clip.0.to_double() ||
        bnds.rminx[ci] + n.x + ox > vx1 ||
        bnds.rmaxy[ci] + n.y + oy < vis_clip.1.to_double() ||
        bnds.rminy[ci] + n.y + oy > vy1 {
        continue
      }
    }
    // Damage clip culling (main raster only): skip subtrees whose painted
    // footprint plus safety margin cannot touch the damage rectangle.
    match dmg {
      Some(d) =>
        if ci < bnds.rsafe.length() && bnds.rsafe[ci] {
          let dx0 = bnds.rminx[ci] + n.x + ox - 24.0
          let dy0 = bnds.rminy[ci] + n.y + oy - 24.0
          let dx1 = bnds.rmaxx[ci] + n.x + ox + 24.0
          let dy1 = bnds.rmaxy[ci] + n.y + oy + 24.0
          if dx1 < d.0.to_double() ||
            dy1 < d.1.to_double() ||
            dx0 > (d.0 + d.2).to_double() ||
            dy0 > (d.1 + d.3).to_double() {
            continue
          }
        }
      None => ()
    }
    let cs = n.style
    if cs.backdrop.length() > 0 {
      fx_apply_backdrop(
        raster,
        n.x + ox,
        n.y + oy,
        n.w,
        n.h,
        cs.backdrop,
        cs.corners4(),
        cs.clip_path,
        clip,
      )
    }
    if !cs.transform.is_empty() ||
      cs.filter.length() > 0 ||
      cs.mix_blend_mode != @style.Normal ||
      cs.clip_path is Some(_) {
      paint_layer_node(raster, nodes, children, ci, clip, ox, oy, dmg?)
    } else {
      paint_node_direct(raster, nodes, children, ci, clip, ox, oy, cull~, dmg?)
    }
  }
}

///|
/// Paints the render list onto `raster` (background filled with the theme
/// background first). Children are painted per parent in stable `z-index`
/// order; elements with non-visible overflow clip their subtree. When
/// `paint_clip` is `Some` with positive size, pixel writes on `raster` are
/// clipped to that rectangle (via the C raster clip) while offscreen layers and
/// backdrop regions are still computed as in a full paint; pixels outside it
/// are left untouched (callers supply them on a persistent raster).
fn paint_nodes(
  raster : @kit.Raster,
  nodes : Array[RNode],
  w : Int32,
  h : Int32,
  theme : @style.Theme,
  children : Array[Array[Int32]],
  pbounds : PaintBounds,
  paint_clip? : (Int32, Int32, Int32, Int32),
) -> Unit {
  let root_dmg : (Int32, Int32, Int32, Int32)? = match paint_clip {
    Some(pc) if pc.2 > 0 && pc.3 > 0 => Some(pc)
    _ => None
  }
  set_main_clip(raster, root_dmg)
  raster.fill_rect(0.0, 0.0, w.to_double(), h.to_double(), to_rgba(theme.bg))
  g_paint_bounds.val = Some(pbounds)
  if nodes.length() > 0 {
    paint_children(raster, nodes, children, 0, None, 0.0, 0.0, cull=true, dmg?=root_dmg)
  }
  g_paint_bounds.val = None
  set_main_clip(raster, root_dmg)
  paint_native_popups(raster)
}

///|
fn rgba_with_alpha(c : @style.Color, opacity : Double) -> @kit.Rgba {
  let r = to_rgba(c)
  { ..r, a: (r.a * opacity).clamp(min=0.0, max=1.0), }
}

///|
/// Projects a corner of the unit box onto a CSS linear-gradient direction
/// (0deg = to top, 90deg = to right) and samples the stops.
fn gradient_corner_color(
  cs : @style.ComputedStyle,
  angle_deg : Double,
  cx : Double,
  cy : Double,
) -> @kit.Rgba {
  let rad = angle_deg * @math.PI / 180.0
  let dx = @math.sin(rad)
  let dy = 0.0 - @math.cos(rad)
  let denom = dx.abs() + dy.abs()
  let t = if denom <= 0.0 { 0.5 } else { 0.5 + (cx * dx + cy * dy) / denom }
  rgba_with_alpha(cs.bg_paint.sample(t), cs.opacity)
}

///|
fn paint_text(
  raster : @kit.Raster,
  n : RNode,
  ox : Double,
  oy : Double,
) -> Unit {
  let cs = n.style
  if cs.color.a <= 0.0 {
    return
  }
  let laid = match n.laid {
    Some(l) => l
    None => return
  }
  let nx = n.x + ox
  let ny = n.y + oy
  let flags = font_flags(cs)
  let metrics = @kit.text_vmetrics(family=cs.font_family, flags~)
  let ascent = match metrics {
    Some(m) => m.ascent
    None => 0.8
  }
  let descent = match metrics {
    Some(m) => m.descent
    None => 0.2
  }
  let line_px = cs.font_size * cs.line_height
  for i = 0; i < laid.lines.length(); i = i + 1 {
    let line = laid.lines[i]
    if line.text.length() == 0 {
      continue
    }
    let mut x = nx
    match cs.text_align {
      @style.Center => x = nx + (n.w - line.width) / 2.0
      @style.Right => x = nx + n.w - line.width
      _ => ()
    }
    let baseline = ny +
      i.to_double() * line_px +
      (line_px - cs.font_size * (ascent + descent)) / 2.0 +
      cs.font_size * ascent
    if cs.letter_spacing == 0.0 {
      let _ = raster.text(
        line.text,
        x,
        baseline,
        cs.font_size,
        rgba_with_alpha(cs.color, cs.opacity),
        flags~,
        family=cs.font_family,
      )
    } else {
      let mut cx = x
      for c in line.text {
        let ch = c.to_string()
        let _ = raster.text(
          ch,
          cx,
          baseline,
          cs.font_size,
          rgba_with_alpha(cs.color, cs.opacity),
          flags~,
          family=cs.font_family,
        )
        cx += measure_line_width(ch, cs) + cs.letter_spacing
      }
    }
  }
}

///|
priv struct CachedShadow {
  px : Bytes
  w : Int32
  h : Int32
  dx : Double
  dy : Double
}

///|
let g_shadow_cache : Ref[Map[String, CachedShadow]] = Ref(Map([]))

///|
let g_shadow_cache_bytes : Ref[Int32] = Ref(0)

///|
/// Renders a blurred outer box-shadow once per geometry/colour key into a
/// transparent premultiplied buffer and blits it with `raster.image`
/// (`alpha=op`). Blurred shadow evaluation runs `expf` per pixel in C; caching
/// turns repeated per-frame shadow paints into a single C 1:1 blit.
fn draw_cached_box_shadow(
  raster : @kit.Raster,
  n : RNode,
  nx : Double,
  ny : Double,
  sh : @style.Shadow,
  radius : Double,
  op : Double,
) -> Unit {
  let bx0 = nx.to_int()
  let by0 = ny.to_int()
  let shx = (nx + sh.x - sh.spread).to_int() - bx0
  let shy = (ny + sh.y - sh.spread).to_int() - by0
  let shw = (n.w + 2.0 * sh.spread).to_int()
  let shh = (n.h + 2.0 * sh.spread).to_int()
  let bw = n.w.to_int()
  let bh = n.h.to_int()
  let reach = @math.ceil(sh.blur * 1.5).to_int() + 4
  let min_lx = if shx < 0 { shx } else { 0 }
  let min_ly = if shy < 0 { shy } else { 0 }
  let max_rx = if shx + shw > bw { shx + shw } else { bw }
  let max_ry = if shy + shh > bh { shy + shh } else { bh }
  let ox0 = min_lx - reach
  let oy0 = min_ly - reach
  let lw = max_rx + reach - ox0
  let lh = max_ry + reach - oy0
  if lw <= 0 || lh <= 0 || lw > 8192 || lh > 8192 {
    return
  }
  let rad_r = (radius * 1000.0).to_int()
  let blur_r = (sh.blur * 1000.0).to_int()
  let key = shw.to_string() +
    "," +
    shh.to_string() +
    "," +
    bw.to_string() +
    "," +
    bh.to_string() +
    "," +
    shx.to_string() +
    "," +
    shy.to_string() +
    "," +
    rad_r.to_string() +
    "," +
    blur_r.to_string() +
    "," +
    sh.color.r.to_string() +
    "," +
    sh.color.g.to_string() +
    "," +
    sh.color.b.to_string() +
    "," +
    (sh.color.a * 10000.0).to_int().to_string()
  match g_shadow_cache.val.get(key) {
    Some(c) =>
      raster.image(
        (bx0 + c.dx.to_int()).to_double(),
        (by0 + c.dy.to_int()).to_double(),
        c.w.to_double(),
        c.h.to_double(),
        c.px,
        c.w,
        c.h,
        alpha=op,
      )
    None => {
      let off = match @kit.Raster::new(lw, lh) {
        Some(r) => r
        None => return
      }
      off.set_alpha(true)
      off.clear(0, 0, lw, lh)
      let shape : @kit.Rect = { x: shx - ox0, y: shy - oy0, w: shw, h: shh, }
      let box : @kit.Rect = { x: 0 - ox0, y: 0 - oy0, w: bw, h: bh, }
      off.box_shadow(
        shape,
        radius,
        sh.blur / 2.0,
        rgba_with_alpha(sh.color, 1.0),
        box,
        radius,
      )
      let px_opt = off.pixels()
      let _ = off.free()
      match px_opt {
        Some(px) => {
          let entry = {
            px,
            w: lw,
            h: lh,
            dx: ox0.to_double(),
            dy: oy0.to_double(),
          }
          let nbytes = lw * lh * 4
          if g_shadow_cache.val.length() > 64 ||
            g_shadow_cache_bytes.val + nbytes > 32000000 {
            g_shadow_cache.val = Map([])
            g_shadow_cache_bytes.val = 0
          }
          g_shadow_cache.val[key] = entry
          g_shadow_cache_bytes.val += nbytes
          raster.image(
            (bx0 + ox0).to_double(),
            (by0 + oy0).to_double(),
            lw.to_double(),
            lh.to_double(),
            entry.px,
            lw,
            lh,
            alpha=op,
          )
        }
        None => ()
      }
    }
  }
}

///|
let g_inset_shadow_cache : Ref[Map[String, CachedShadow]] = Ref(Map([]))

///|
let g_inset_shadow_cache_bytes : Ref[Int32] = Ref(0)

///|
/// Renders CSS `inset` box-shadows above the element background and below
/// borders/content, matching upstream `blenderui` `paint_box`'s multi-ring
/// model: each shadow paints `steps = clamp(ceil(blur/2), 1, 8)` rounded
/// outline rings of width `ring` via `widget_base` (the same C primitive
/// upstream's `p.quad` emits as `BK_ITEM_ROUNDRECT`), clipped to the padding
/// box. The composited layer is cached by geometry and shadow style and
/// blitted with `alpha=op` so opacity animations reuse the cache.
fn draw_cached_inset_shadows(
  raster : @kit.Raster,
  n : RNode,
  nx : Double,
  ny : Double,
  cs : @style.ComputedStyle,
  op : Double,
) -> Unit {
  let mut has_inset = false
  for sh in cs.shadow {
    if sh.inset && sh.color.a > 0.0 {
      has_inset = true
      break
    }
  }
  if !has_inset || op <= 0.0 {
    return
  }
  let bt = dim_px(cs.border.width.top, n.h)
  let br = dim_px(cs.border.width.right, n.w)
  let bb = dim_px(cs.border.width.bottom, n.h)
  let bl = dim_px(cs.border.width.left, n.w)
  let px0 = nx + bl
  let py0 = ny + bt
  let pw = fx_max2(n.w - bl - br, 0.0)
  let ph = fx_max2(n.h - bt - bb, 0.0)
  if pw <= 0.0 || ph <= 0.0 {
    return
  }
  let corners = cs.corners4()
  let base_r = match cs.corners {
    None => cs.border.radius
    Some(_) => corners.max()
  }
  let pad_r = fx_max2(base_r - fx_max2(bt, bl), 0.0)
  let ox0 = fx_floor_int(px0)
  let oy0 = fx_floor_int(py0)
  let iw = fx_ceil_int(px0 + pw) - ox0
  let ih = fx_ceil_int(py0 + ph) - oy0
  if iw <= 0 || ih <= 0 || iw > 8192 || ih > 8192 {
    return
  }
  let area = iw.to_int64() * ih.to_int64()
  if area <= 0L || area > 33554432L {
    return
  }

  let key_sb = StringBuilder()
  key_sb.write_string("inset|")
  key_sb.write_string(iw.to_string() + "," + ih.to_string())
  key_sb.write_string("," + ((px0 - ox0.to_double()) * 1000.0).to_int().to_string())
  key_sb.write_string("," + ((py0 - oy0.to_double()) * 1000.0).to_int().to_string())
  key_sb.write_string("," + (pw * 1000.0).to_int().to_string() + "," + (ph * 1000.0).to_int().to_string())
  key_sb.write_string("," + (corners.top_left * 1000.0).to_int().to_string())
  key_sb.write_string("," + (corners.top_right * 1000.0).to_int().to_string())
  key_sb.write_string("," + (corners.bottom_right * 1000.0).to_int().to_string())
  key_sb.write_string("," + (corners.bottom_left * 1000.0).to_int().to_string())
  key_sb.write_string("," + (bt * 1000.0).to_int().to_string() + "," + (br * 1000.0).to_int().to_string())
  key_sb.write_string("," + (bb * 1000.0).to_int().to_string() + "," + (bl * 1000.0).to_int().to_string())
  for sh in cs.shadow {
    if sh.inset {
      key_sb.write_string(";" + (sh.x * 1000.0).to_int().to_string())
      key_sb.write_string("," + (sh.y * 1000.0).to_int().to_string())
      key_sb.write_string("," + (sh.blur * 1000.0).to_int().to_string())
      key_sb.write_string("," + (sh.spread * 1000.0).to_int().to_string())
      key_sb.write_string("," + sh.color.r.to_string() + "," + sh.color.g.to_string() + "," + sh.color.b.to_string())
      key_sb.write_string("," + (sh.color.a * 10000.0).to_int().to_string())
    }
  }
  let key = key_sb.to_string()
  match g_inset_shadow_cache.val.get(key) {
    Some(c) =>
      raster.image(nx + c.dx, ny + c.dy, c.w.to_double(), c.h.to_double(), c.px, c.w, c.h, alpha=op)
    None => {
      let off = match @kit.Raster::new(iw, ih) {
        Some(r) => r
        None => return
      }
      off.set_alpha(true)
      off.clear(0, 0, iw, ih)
      off.set_clip(0, 0, iw, ih)
      let ox_d = ox0.to_double()
      let oy_d = oy0.to_double()
      let wb = @bui.WidgetBase::new()
      wb.set_corners(15)
      let count = cs.shadow.length()
      let mut idx = count - 1
      while idx >= 0 {
        let sh = cs.shadow[idx]
        if sh.inset && sh.color.a > 0.0 {
          let ring = n.w + n.h + sh.x.abs() + sh.y.abs() + sh.spread.abs() + sh.blur
          let steps_d = @math.ceil(sh.blur / 2.0).clamp(min=1.0, max=8.0)
          let steps = steps_d.to_int()
          let lw = fx_max2(ring, 1.0)
          let base_c = to_rgba(sh.color)
          wb.set_outline(0, Float::from_double(base_c.r))
          wb.set_outline(1, Float::from_double(base_c.g))
          wb.set_outline(2, Float::from_double(base_c.b))
          for k = 0; k < steps; k = k + 1 {
            let shrink = sh.spread + sh.blur * ((k.to_double() + 1.0) / (steps_d + 1.0) - 0.5)
            let a = sh.color.a / steps_d * (if sh.blur > 0.0 { 1.0 } else { steps_d })
            let hole_w = fx_max2(pw - 2.0 * shrink, 0.0)
            let hole_h = fx_max2(ph - 2.0 * shrink, 0.0)
            let outer_x = px0 + sh.x + shrink - ring
            let outer_y = py0 + sh.y + shrink - ring
            let outer_w = hole_w + 2.0 * ring
            let outer_h = hole_h + 2.0 * ring
            let hr = if pad_r > 0.0 { fx_max2(pad_r - shrink, 0.0) } else { 0.0 }
            let rad = fx_max2(hr + ring, 0.0)
            wb.set_rect(0, Float::from_double(outer_x - ox_d))
            wb.set_rect(1, Float::from_double(outer_y - oy_d))
            wb.set_rect(2, Float::from_double(outer_w))
            wb.set_rect(3, Float::from_double(outer_h))
            wb.set_rad(Float::from_double(rad))
            wb.set_radi(Float::from_double(fx_max2(rad - lw, 0.0)))
            wb.set_pixelsize(Float::from_double(lw))
            wb.set_outline(3, Float::from_double(a.clamp(min=0.0, max=1.0)))
            off.widget_base(wb)
          }
        }
        idx = idx - 1
      }
      let px_opt = off.pixels()
      let _ = off.free()
      match px_opt {
        Some(px) => {
          let out_px = if pad_r > 0.0 {
            let buf = px.to_fixedarray()
            let pad_corners = @style.Corners::new(
              fx_max2(corners.top_left - fx_max2(bl, bt), 0.0),
              fx_max2(corners.top_right - fx_max2(br, bt), 0.0),
              fx_max2(corners.bottom_right - fx_max2(br, bb), 0.0),
              fx_max2(corners.bottom_left - fx_max2(bl, bb), 0.0),
            )
            fx_mask_rounded_layer(
              buf,
              iw,
              ih,
              px0 - ox_d,
              py0 - oy_d,
              pw,
              ph,
              pad_corners,
            )
            fx_bytes(buf)
          } else {
            px
          }
          let entry : CachedShadow = {
            px: out_px,
            w: iw,
            h: ih,
            dx: ox_d - nx,
            dy: oy_d - ny,
          }
          let nbytes = iw * ih * 4
          if g_inset_shadow_cache.val.length() > 64 ||
            g_inset_shadow_cache_bytes.val + nbytes > 32000000 {
            g_inset_shadow_cache.val = Map([])
            g_inset_shadow_cache_bytes.val = 0
          }
          g_inset_shadow_cache.val[key] = entry
          g_inset_shadow_cache_bytes.val += nbytes
          raster.image(nx + entry.dx, ny + entry.dy, iw.to_double(), ih.to_double(), entry.px, iw, ih, alpha=op)
        }
        None => ()
      }
    }
  }
}

///|
fn paint_element(
  raster : @kit.Raster,
  n : RNode,
  ox : Double,
  oy : Double,
) -> Unit {
  let cs = n.style
  if n.w <= 0.0 || n.h <= 0.0 || cs.opacity <= 0.0 {
    return
  }
  let nx = n.x + ox
  let ny = n.y + oy
  let op = cs.opacity
  let corners = cs.corners4()
  let radius = match cs.corners {
    None => cs.border.radius
    Some(_) => corners.max()
  }
  let any_corner = corners.any()
  // outer shadows (behind background; inset shadows are painted over background below)
  for i = 0; i < cs.shadow.length(); i = i + 1 {
    let sh = cs.shadow[i]
    if !sh.inset && sh.color.a > 0.0 {
      if sh.blur >= 3.0 {
        draw_cached_box_shadow(raster, n, nx, ny, sh, radius, op)
      } else {
        let shape : @kit.Rect = {
          x: (nx + sh.x - sh.spread).to_int(),
          y: (ny + sh.y - sh.spread).to_int(),
          w: (n.w + 2.0 * sh.spread).to_int(),
          h: (n.h + 2.0 * sh.spread).to_int(),
        }
        let box : @kit.Rect = {
          x: nx.to_int(),
          y: ny.to_int(),
          w: n.w.to_int(),
          h: n.h.to_int(),
        }
        raster.box_shadow(
          shape,
          radius,
          if sh.blur > 0.0 {
            sh.blur / 2.0
          } else {
            0.0
          },
          rgba_with_alpha(sh.color, op),
          box,
          radius,
        )
      }
    }
  }
  // background
  match cs.bg_paint {
    @style.Solid(c0) => {
      let c = { ..c0, a: (c0.a * op).clamp(min=0.0, max=1.0), }
      if c.a > 0.0 {
        if !any_corner {
          raster.fill_rect(nx, ny, n.w, n.h, to_rgba(c))
        } else if corners.is_uniform() {
          raster.round_rect(nx, ny, n.w, n.h, corners.top_left, to_rgba(c))
        } else {
          fx_fill_rounded(raster, nx, ny, n.w, n.h, corners, c0, op)
        }
      }
    }
    @style.LinearGradient(angle, stops) =>
      if stops.length() > 0 {
        if any_corner {
          fx_fill_shaped_paint(raster, nx, ny, n.w, n.h, corners, cs)
        } else {
          let tl = gradient_corner_color(cs, angle, -0.5, -0.5)
          let tr = gradient_corner_color(cs, angle, 0.5, -0.5)
          let br = gradient_corner_color(cs, angle, 0.5, 0.5)
          let bl = gradient_corner_color(cs, angle, -0.5, 0.5)
          raster.gradient(nx, ny, n.w, n.h, tl, tr, br, bl)
        }
      }
    @style.RadialGradient(_, _, _, stops) =>
      if stops.length() > 0 {
        fx_fill_shaped_paint(raster, nx, ny, n.w, n.h, corners, cs)
      }
  }
  // inset box shadows (above background, below borders and child content, per CSS)
  draw_cached_inset_shadows(raster, n, nx, ny, cs, op)
  // native canvas content (between background and border)
  if n.tag == "canvas" {
    paint_canvas(raster, n, nx, ny)
  }
  // native form control pixels (input/textarea/select/checkbox/radio/range)
  paint_native_control(raster, n, nx, ny)
  // border
  let bt = dim_px(cs.border.width.top, n.h)
  let br = dim_px(cs.border.width.right, n.w)
  let bb = dim_px(cs.border.width.bottom, n.h)
  let bl = dim_px(cs.border.width.left, n.w)
  let uniform_w = bt == br && br == bb && bb == bl
  if cs.border.color.a > 0.0 && (bt > 0.0 || br > 0.0 || bb > 0.0 || bl > 0.0) {
    if !any_corner && uniform_w {
      raster.frame_rect(
        nx,
        ny,
        n.w,
        n.h,
        bt,
        rgba_with_alpha(cs.border.color, op),
      )
    } else {
      fx_paint_border_rounded(raster, nx, ny, n.w, n.h, corners, cs.border, op)
    }
  }
}

///|
fn contains(n : RNode, x : Double, y : Double) -> Bool {
  x >= n.x && y >= n.y && x < n.x + n.w && y < n.y + n.h
}

///|
/// Maps a point in the (untransformed) coordinate space of `nodes[idx]`
/// through the inverse transforms and scroll offsets of the node and its
/// ancestors, so hit testing follows transformed and scrolled elements.
fn hit_local_point(
  nodes : Array[RNode],
  idx : Int32,
  x : Double,
  y : Double,
) -> (Double, Double) {
  let chain : Array[Int32] = []
  let mut cur = idx
  while cur >= 0 {
    chain.push(cur)
    cur = nodes[cur].parent
  }
  let mut px = x
  let mut py = y
  for i = chain.length() - 1; i >= 0; i = i - 1 {
    let n = nodes[chain[i]]
    if !n.style.transform.is_empty() {
      let h = node_homography(nodes, n)
      match h.invert() {
        Some(inv) =>
          match inv.apply(px - n.x, py - n.y) {
            Some((lx, ly)) => {
              px = n.x + lx
              py = n.y + ly
            }
            None => return (0.0 - 1000000.0, 0.0 - 1000000.0)
          }
        None => return (0.0 - 1000000.0, 0.0 - 1000000.0)
      }
    }
    if i > 0 {
      px += n.scroll_x
      py += n.scroll_y
    }
  }
  (px, py)
}

///|
/// Maps a point in the layout coordinate space of `nodes[idx]` back to viewport
/// coordinates: the exact inverse of `hit_local_point`, walking from target to
/// root and subtracting each ancestor's scroll offset before applying that
/// node's forward homography. Returns `None` when a homography application
/// fails (e.g. a non-invertible projection).
fn layout_point_to_viewport(
  nodes : Array[RNode],
  idx : Int32,
  lx : Double,
  ly : Double,
) -> (Double, Double)? {
  let chain : Array[Int32] = []
  let mut cur = idx
  while cur >= 0 {
    chain.push(cur)
    cur = nodes[cur].parent
  }
  let mut px = lx
  let mut py = ly
  for i = 0; i < chain.length(); i = i + 1 {
    let n = nodes[chain[i]]
    if i > 0 {
      px -= n.scroll_x
      py -= n.scroll_y
    }
    if !n.style.transform.is_empty() {
      let h = node_homography(nodes, n)
      match h.apply(px - n.x, py - n.y) {
        Some((tx, ty)) => {
          px = n.x + tx
          py = n.y + ty
        }
        None => return None
      }
    }
  }
  Some((px, py))
}

///|
/// Deepest hit node at `(x, y)` (ignoring text nodes and `pointer-events: none`).
fn hit_test(
  nodes : Array[RNode],
  x : Double,
  y : Double,
  kids_map? : Array[Array[Int32]],
  pbounds? : PaintBounds,
) -> Int32 {
  if nodes.length() == 0 {
    return 0
  }
  let ch = match kids_map {
    Some(km) => km
    None => build_paint_children(nodes)
  }
  let hit = hit_test_subtree(nodes, ch, 0, x, y, 0.0, 0.0, pbounds)
  if hit >= 0 {
    hit
  } else {
    0
  }
}

///|
/// Reverse paint-order hit test over pre-sorted `children` (stable
/// `(z_index, original_index)` ascending, visited from the end). Mirrors
/// `paint_children` exactly without allocating per-node child arrays.
/// `(ox, oy)` is the same accumulated offset `paint_children` receives for
/// these children; when `pb` is given, subtrees whose `rsafe` painted bounds
/// (the same bounds `paint_children` culls with) cannot reach `(x, y)` skip
/// recursion entirely.
fn hit_test_subtree(
  nodes : Array[RNode],
  children : Array[Array[Int32]],
  idx : Int32,
  x : Double,
  y : Double,
  ox : Double,
  oy : Double,
  pb : PaintBounds?,
) -> Int32 {
  let ci = idx.to_int()
  if ci < 0 || ci >= children.length() {
    return -1
  }
  let kids = children[ci]
  let mut k = kids.length() - 1
  while k >= 0 {
    let child = kids[k]
    let node = nodes[child]
    let mut outside = false
    match pb {
      Some(b) =>
        if child < b.rsafe.length() && b.rsafe[child] {
          let bx0 = node.x + ox + b.rminx[child]
          let by0 = node.y + oy + b.rminy[child]
          let bx1 = node.x + ox + b.rmaxx[child]
          let by1 = node.y + oy + b.rmaxy[child]
          if x < bx0 || y < by0 || x > bx1 || y > by1 {
            outside = true
          }
        }
      None => ()
    }
    if !outside {
      // Effect layers and rounded overflow layers paint children into an
      // offscreen raster with its own offset frame (`sox`/`soy` or homography),
      // so only prune this child itself here and disable `bnds` pruning below.
      let cs = node.style
      let child_offscreen = !cs.transform.is_empty() ||
        cs.filter.length() > 0 ||
        cs.mix_blend_mode != @style.Normal ||
        cs.clip_path is Some(_) ||
        (overflow_clips(cs) && cs.corners4().any())
      let sub = if child_offscreen {
        hit_test_subtree(nodes, children, child, x, y, 0.0, 0.0, None)
      } else {
        hit_test_subtree(
          nodes,
          children,
          child,
          x,
          y,
          ox - node.scroll_x,
          oy - node.scroll_y,
          pb,
        )
      }
      if sub >= 0 {
        return sub
      }
      if node.tag != "#text" && node.style.visible && node.style.pointer_events {
        let (px, py) = hit_local_point(nodes, child, x, y)
        if contains(node, px, py) {
          let mut ok = true
          match node.style.clip_path {
            Some(cp) =>
              if !fx_clip_contains(cp, px - node.x, py - node.y, node.w, node.h) {
                ok = false
              }
            None => ()
          }
          if ok {
            return child
          }
        }
      }
    }
    k = k - 1
  }
  -1
}
