// Whitebox tests for A11yRequest.text String? NULL vs non-NULL C marshalling.

///|
test "a11y request None text leaves C text NULL for numeric num fallback" {
  let r = A11yRequest::new(5UL, @bui.BK_A11Y_SET_VALUE, num=42.5)
  assert_true(r.text is None)
  assert_eq(r.num, 42.5)
  let b = a11y_request_to_bui(r)
  assert_true(b.get_text_opt() is None)
  assert_eq(b.get_num(), 42.5)
  assert_eq(b.get_id(), 5UL)
  assert_eq(b.get_action(), @bui.BK_A11Y_SET_VALUE)
}

///|
test "a11y request Some empty and non-empty text round-trip non-null C strings" {
  let re = A11yRequest::new(5UL, @bui.BK_A11Y_SET_VALUE, text="")
  match re.text {
    Some(t) => assert_eq(t, "")
    None => assert_true(false)
  }
  let be = a11y_request_to_bui(re)
  match be.get_text_opt() {
    Some(t) => assert_eq(t, "")
    None => assert_true(false)
  }
  let rh = A11yRequest::new(5UL, @bui.BK_A11Y_SET_VALUE, text="hello")
  let bh = a11y_request_to_bui(rh)
  assert_eq(bh.get_text_opt().unwrap(), "hello")
}

///|
test "a11y request of_bui preserves NULL text and empty string round trips" {
  let b0 = @bui.a11y_request_new_strings()
  b0.set_id(9UL)
  b0.set_action(@bui.BK_A11Y_SET_VALUE)
  b0.set_num(3.5)
  assert_true(b0.get_text_opt() is None)
  let m = a11y_request_of_bui(b0)
  assert_true(m.text is None)
  assert_eq(m.num, 3.5)
  assert_true(a11y_request_to_bui(m).get_text_opt() is None)

  b0.set_text("")
  let m2 = a11y_request_of_bui(b0)
  match m2.text {
    Some(t) => assert_eq(t, "")
    None => assert_true(false)
  }
  match a11y_request_to_bui(m2).get_text_opt() {
    Some(t) => assert_eq(t, "")
    None => assert_true(false)
  }
}
