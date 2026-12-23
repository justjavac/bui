// Functions editor: live formula probe ("Try a formula") and function manual.

fn help_fun_data() -> Array[(String, String, String)] {
  [
    ("SUM", "=SUM(B3:G3, 100)", "Adds numbers and ranges; text is skipped."),
    ("AVERAGE", "=AVERAGE(B9:G9)", "The mean of the numbers; #DIV/0! when there are none."),
    ("MIN / MAX", "=MAX(Sales!B3:E7)", "Smallest or largest number. Other sheets by name."),
    ("COUNT", "=COUNT(A1:Z200)", "How many cells hold numbers."),
    ("IF", "=IF(H9<40000, \"ok\", \"over\")", "One of two values by a test (= <> < > <= >=)."),
    ("AND / OR", "=AND(B5>0, B6>0.5)", "Logic over tests."),
    ("ROUND / ABS / SQRT", "=ROUND(B6*100, 1)", "Number helpers; PI() too."),
    ("Text", "=\"Total: \" & H9", "& joins text; 15% is 0.15."),
    ("Errors", "=1/0  =A1+  =NOPE(1)  =C5 in C5", "#DIV/0!, #ERROR!, #NAME?, #CYCLE!, #REF!"),
  ]
}

fn help_example_src(idx : Int) -> String {
  match idx {
    8 => "=NOPE(1)"
    _ =>
      if idx >= 0 && idx < help_fun_data().length() {
        help_fun_data()[idx].1
      } else {
        "=1+1"
      }
  }
}

fn help_body_view(m : Model, emit : @cmd.Emit[Msg], b : AreaBox, w : Double, h : Double) -> @ui.Html {
  let inner_w = (w - 32.0).max(80.0)
  let kids : Array[@ui.Html] = []
  kids.push(
    @html.div(
      style=@style.Style::new().font_size(15.0).font_weight(700.0).color(sc(0xe8e8e8))
        .margin(@style.Edge::trbl(0.0, 0.0, 8.0, 0.0)),
      "Try a formula",
    ),
  )
  let try_ed = m.text_edit == "try"
  let try_txt = if try_ed { m.text_draft + "|" } else { m.ui.try_src }
  kids.push(
    bl_text_field(if b.id == 3 { "try" } else { "try-a" + b.id.to_string() }, "try", try_txt, try_ed, @style.Style::new().width(inner_w).height(24.0), m.hover_w, emit),
  )
  kids.push(@html.div(style=help_res_style().width(inner_w), m.try_res))

  let funs = help_fun_data()
  for i = 0; i < funs.length(); i = i + 1 {
    let name = funs[i].0
    let sig = funs[i].1
    let what = funs[i].2
    let open = m.help_open[i]
    let hid = "fn-h-" + b.id.to_string() + "-" + i.to_string()
    let card_style = @style.Style::new()
      .width_dim(@style.Dim::pct(100.0))
      .margin(@style.Edge::trbl(0.0, 0.0, 5.0, 0.0))
      .bg(if m.help_sel == i { sc(0x353535) } else { sc(0x303030) })
    let card_kids : Array[@ui.Html] = [
      bl_panel_header(
        hid,
        name,
        open,
        @style.Style::new().width_dim(@style.Dim::pct(100.0)).height(24.0),
        m.hover_w,
        emit(HelpToggle(i)),
        emit,
      ),
    ]
    if open {
      card_kids.push(@html.div(style=help_code_style(), sig))
      card_kids.push(@html.div(style=help_p_style(), what))
      card_kids.push(
        bl_button(
          "fn-try-" + b.id.to_string() + "-" + i.to_string(),
          "Try this formula",
          @style.Style::new().width(130.0).height(20.0)
            .margin(@style.Edge::trbl(0.0, 0.0, 6.0, 6.0)),
          0,
          m.hover_w,
          emit(HelpTryLoad(help_example_src(i))),
          emit,
        ),
      )
    }
    kids.push(@html.div(style=card_style, card_kids))
  }
  @html.div(style=help_style(w, h), kids)
}
