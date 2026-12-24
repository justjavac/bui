///|
test "min_timeout picks earliest bounded deadline" {
  assert_eq(min_timeout(None, None), None)
  assert_eq(min_timeout(Some(20), None), Some(20))
  assert_eq(min_timeout(None, Some(30)), Some(30))
  assert_eq(min_timeout(Some(50), Some(20)), Some(20))
  assert_eq(min_timeout(Some(10), Some(90)), Some(10))
  assert_eq(min_timeout(Some(0), Some(40)), Some(0))
  assert_eq(min_timeout(Some(-5), Some(40)), Some(-5))
}

///|
test "WindowEventLoop without host never blocks in poll and terminates idempotently" {
  let l = WindowEventLoop::new()
  l.poll(timeout=0)
  l.poll(timeout=50)
  l.poll()
  l.terminate()
  l.terminate()
  assert_true(l.host is None)
}
