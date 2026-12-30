// Rabbita TEA update and subscriptions for BUI Chat.

priv enum Msg {
  Frame
  KeyPress(@common.Keyboard)
  Resize(Double, Double)
  WEnter(String)
  WLeave(String)
  WDown(String)
  WUp
  LineEnter(Int)
  LineLeave(Int)
  AreaDown(Int)
  SplitArea(Axis, Int)
  JoinArea(Int)
  ToggleMaximize(Int)
  SetEditor(Int, EditorKind)
  ToggleEditorMenu(Int)
  DividerDown(Array[Int], Double, Double, Double)
  DividerMove(Double)
  DividerUp
  SelectServer(Int)
  OpenChannel(Int, Int)
  ToggleCat(Int, String)
  ToggleGear
  ReactLine(Int, (Int, Int), Int, String)
  TogglePicker(Int, Int)
  ReplyTo(Int, Int)
  CancelReply
  OpenThread(Int, Int)
  CloseThread
  ComposerFocus(Int, String)
  TextFieldFocus(String)
  TextFieldBlur(String)
  ComposerInput(Int, String, String)
  ComposerSubmit(Int, String, String)
  ComposerSendClick(Int)
  FilterInput(String, String)
  FilterCommit(String, String)
  NameInput(String, String)
  NameCommit(String, String)
  SetMyColor(String)
  SetStatus(Status)
  SetAccent(Int)
  SetCompact(Bool)
  SetAvatars(Bool)
  SetShowIds(Bool)
  SetScale(Double)
  ToggleSetShut(Int)
  DoneSettings
  SetVolume(Int, Double)
  ToggleMute
  ToggleDeafen
  ToggleJoinVoice((Int, Int))
  ChatWheel(Int, Double)
  ScaleDragStart(Double, Double)
  ScaleDragMove(Double)
  ScaleDragEnd
}

fn composer_field_key(area_key : Int) -> String {
  "composer-" + area_key.to_string()
}

fn replace_member(
  members : Array[Member],
  idx : Int,
  f : (Member) -> Member
) -> Array[Member] {
  if idx < 0 || idx >= members.length() {
    return members
  }
  let out = members.copy()
  out[idx] = f(members[idx])
  out
}

fn submit_composer(
  m : Model,
  area_key : Int,
  field_key : String,
  text : String,
  now_s : Double
) -> Model {
  let m1 = take_area(m, area_key)
  let at = channel_of_area(m1, Some(area_key))
  let m2 = post_message(m1, at, text, now_s)
  let drafts = upsert_int_str(m2.drafts, area_key, "")
  let ef = if m2.editing_field == field_key { "" } else { m2.editing_field }
  { ..m2, drafts, editing_field: ef, scroll_up: upsert_int_int(m2.scroll_up, area_key, 0) }
}

fn update(m : Model, msg : Msg, now_s : Double) -> (Model, @cmd.Cmd) {
  let m2 : Model = match msg {
    Msg::Frame => tick_to(m, now_s)
    Msg::KeyPress(k) => handle_key(m, k, now_s)
    Msg::Resize(w, h) =>
      if w > 0.0 && h > 0.0 {
        { ..m, win_w: w, win_h: h }
      } else {
        m
      }
    Msg::WEnter(id) => { ..m, hover_w: id }
    Msg::WLeave(id) =>
      if m.hover_w == id {
        { ..m, hover_w: "" }
      } else {
        m
      }
    Msg::WDown(id) => { ..m, press_w: id }
    Msg::WUp => if m.press_w != "" { { ..m, press_w: "" } } else { m }
    Msg::LineEnter(id) => { ..m, hover_line: Some(id) }
    Msg::LineLeave(id) =>
      if m.hover_line == Some(id) {
        { ..m, hover_line: None }
      } else {
        m
      }
    Msg::AreaDown(area_key) => take_area(m, area_key)
    Msg::SplitArea(axis, area_key) => split_area(m, area_key, axis)
    Msg::JoinArea(area_key) => join_area(m, area_key)
    Msg::ToggleMaximize(area_key) => toggle_maximize(m, area_key)
    Msg::SetEditor(area_key, ed) => set_area_editor(m, area_key, ed)
    Msg::ToggleEditorMenu(area_key) =>
      {
        ..m,
        editor_menu_for: if m.editor_menu_for == Some(area_key) {
          None
        } else {
          Some(area_key)
        },
      }
    Msg::DividerDown(path, pos, factor, span) =>
      {
        ..m,
        drag_split: Some({
          path,
          start_pos: pos,
          start_factor: factor,
          span,
        }),
      }
    Msg::DividerMove(pos) =>
      match m.drag_split {
        Some(d) => {
          if d.span <= 1.0 {
            m
          } else {
            let df = (pos - d.start_pos) / d.span
            set_factor_global(m, d.path, d.start_factor + df)
          }
        }
        None => m
      }
    Msg::DividerUp => if m.drag_split is Some(_) { { ..m, drag_split: None } } else { m }
    Msg::SelectServer(i) => {
      if i < 0 || i >= m.servers.length() {
        m
      } else {
        let chs = m.servers[i].channels
        let mut first = 0
        for k = 0; k < chs.length(); k = k + 1 {
          if chs[k].kind == ChanKind::TextKind {
            first = k
            break
          }
        }
        open_channel(m, (i, first))
      }
    }
    Msg::OpenChannel(s, c) => open_channel(m, (s, c))
    Msg::ToggleCat(s, cat) => toggle_cat_fold(m, s, cat)
    Msg::ToggleGear =>
      {
        ..m,
        show_settings: !m.show_settings,
        name_draft: m.members[0].name,
        editor_menu_for: None,
      }
    Msg::ReactLine(area_key, at, line_id, emoji) =>
      react_at(take_area(m, area_key), at, line_id, emoji)
    Msg::TogglePicker(area_key, line_id) =>
      toggle_picker(take_area(m, area_key), line_id)
    Msg::ReplyTo(area_key, line_id) =>
      { ..take_area(m, area_key), replying: Some(line_id) }
    Msg::CancelReply => { ..m, replying: None }
    Msg::OpenThread(area_key, line_id) => {
      let m1 = take_area(m, area_key)
      let st = area_state_of(m1, area_key)
      let m2 = update_area_state(m1, area_key, { ..st, sidebar_hidden: false })
      { ..m2, thread: Some(line_id), picker: None }
    }
    Msg::CloseThread => { ..m, thread: None }
    Msg::ComposerFocus(area_key, field_key) =>
      { ..take_area(m, area_key), editing_field: field_key }
    Msg::TextFieldFocus(field_key) => { ..m, editing_field: field_key }
    Msg::TextFieldBlur(field_key) =>
      if m.editing_field == field_key {
        { ..m, editing_field: "" }
      } else {
        m
      }
    Msg::ComposerInput(area_key, field_key, text) =>
      if m.editing_field == field_key {
        { ..m, drafts: upsert_int_str(m.drafts, area_key, text) }
      } else {
        m
      }
    Msg::ComposerSubmit(area_key, field_key, text) =>
      submit_composer(m, area_key, field_key, text, now_s)
    Msg::ComposerSendClick(area_key) => {
      let fk = composer_field_key(area_key)
      submit_composer(m, area_key, fk, lookup_int_str(m.drafts, area_key), now_s)
    }
    Msg::FilterInput(field_key, text) =>
      if m.editing_field == field_key {
        { ..m, member_filter: text }
      } else {
        m
      }
    Msg::FilterCommit(field_key, text) =>
      {
        ..m,
        member_filter: text,
        editing_field: if m.editing_field == field_key {
          ""
        } else {
          m.editing_field
        },
      }
    Msg::NameInput(field_key, text) =>
      if m.editing_field == field_key {
        { ..m, name_draft: text }
      } else {
        m
      }
    Msg::NameCommit(field_key, text) => {
      let v = text.trim().to_owned()
      let members = if v.length() > 0 {
        replace_member(m.members, 0, fn(mb) { { ..mb, name: v } })
      } else {
        m.members
      }
      {
        ..m,
        members,
        name_draft: if v.length() > 0 { v } else { m.members[0].name },
        editing_field: if m.editing_field == field_key {
          ""
        } else {
          m.editing_field
        },
      }
    }
    Msg::SetMyColor(hex) =>
      {
        ..m,
        members: replace_member(m.members, 0, fn(mb) { { ..mb, color: hex } }),
      }
    Msg::SetStatus(st) =>
      {
        ..m,
        members: replace_member(m.members, 0, fn(mb) { { ..mb, status: st } }),
      }
    Msg::SetAccent(i) => {
      let a = m.settings
      if i >= 0 && i < accents().length() {
        { ..m, settings: { ..a, accent: i } }
      } else {
        m
      }
    }
    Msg::SetCompact(b) => { ..m, settings: { ..m.settings, compact: b } }
    Msg::SetAvatars(b) => { ..m, settings: { ..m.settings, avatars: b } }
    Msg::SetShowIds(b) => { ..m, settings: { ..m.settings, show_ids: b } }
    Msg::SetScale(v) =>
      { ..m, settings: { ..m.settings, scale: v.clamp(min=0.8, max=1.4) } }
    Msg::ToggleSetShut(idx) => {
      let arr = m.settings_shut.copy()
      if idx >= 0 && idx < arr.length() {
        arr[idx] = !arr[idx]
        { ..m, settings_shut: arr }
      } else {
        m
      }
    }
    Msg::DoneSettings => { ..m, show_settings: false }
    Msg::SetVolume(idx, v) =>
      {
        ..m,
        members: replace_member(m.members, idx, fn(mb) {
          { ..mb, volume: v.clamp(min=0.0, max=2.0) }
        }),
      }
    Msg::ToggleMute => { ..m, muted: !m.muted }
    Msg::ToggleDeafen => { ..m, deafened: !m.deafened }
    Msg::ToggleJoinVoice(at) =>
      { ..m, in_voice: if m.in_voice == Some(at) { None } else { Some(at) } }
    Msg::ChatWheel(area_key, dy) => {
      if dy == 0.0 {
        m
      } else {
        let at = channel_of_area(m, Some(area_key))
        let n = get_channel(m, at.0, at.1).lines.length()
        let cur = pair_lookup(m.scroll_up, area_key, 0)
        let nxt = if dy < 0.0 { cur + 1 } else { cur - 1 }
        let v = nxt.clamp(min=0, max=(n - 1).max(0))
        if v == cur {
          m
        } else {
          { ..m, scroll_up: upsert_int_int(m.scroll_up, area_key, v) }
        }
      }
    }
    Msg::ScaleDragStart(x, v) => { ..m, scale_drag: Some((x, v)) }
    Msg::ScaleDragMove(x) =>
      match m.scale_drag {
        Some(sd) => {
          let raw = sd.1 + (x - sd.0) / 220.0 * 0.6
          let snapped = @math.floor(raw / 0.05 + 0.5) * 0.05
          let v = (snapped.clamp(min=0.8, max=1.4) * 100.0 + 0.5).to_int().to_double() / 100.0
          if v != m.settings.scale {
            let (m3, _) = update(m, Msg::SetScale(v), now_s)
            m3
          } else {
            m
          }
        }
        None => m
      }
    Msg::ScaleDragEnd => if m.scale_drag is Some(_) { { ..m, scale_drag: None } } else { m }
  }
  (m2, @cmd.none)
}

fn update_tea(m : Model, msg : Msg, _emit : @cmd.Emit[Msg]) -> (Model, @cmd.Cmd) {
  update(m, msg, @demos.now())
}

fn subscriptions(_m : Model, emit : @cmd.Emit[Msg]) -> @sub.Sub {
  @sub.batch([
    @sub.on_animation_frame(@cmd.Emit(fn(_ts : Double) { emit(Msg::Frame) })),
    @sub.on_key_down(@cmd.Emit(fn(k : @common.Keyboard) { emit(Msg::KeyPress(k)) })),
    @sub.on_resize(
      @cmd.Emit(fn(vp : @common.Viewport) { emit(Msg::Resize(vp.width, vp.height)) }),
    ),
  ])
}
