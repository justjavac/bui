///|
test "kit version" {
  inspect(@kit.version(), content="600")
  inspect(@kit.version_string().length() > 0, content="true")
  if @kit.require_version(0, 6, 0) is Ok(_) {
    inspect("ok", content="ok")
  } else {
    inspect("err", content="ok")
  }
  if @kit.require_version(0, 7, 0) is Err(_) {
    inspect("err", content="err")
  } else {
    inspect("ok", content="err")
  }
}
