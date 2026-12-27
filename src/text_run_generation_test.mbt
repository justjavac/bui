// TextRun box generation guard tests: stale runs from a previous text cache
// generation are rejected safely by mask reads and drawing.

///|
test "stale TextRun rejected after generation bump while fresh run works" {
  @bui.text_sync()
  let w0 : FixedArray[Float] = [0.0]
  match @bui.text_prepare("", 0, 20.0, "Ag", 2, w0) {
    Some(old_run) => {
      assert_true(@bui.text_run_mask(old_run) is Some(_))
      let gen_before = @bui.text_generation()
      @bui.text_rescan_fonts()
      let gen_after = @bui.text_generation()
      assert_true(gen_after != gen_before)

      // prepare a fresh string into the flushed run cache (reusing cache slots)
      let w1 : FixedArray[Float] = [0.0]
      match @bui.text_prepare("", 0, 20.0, "B", 1, w1) {
        Some(new_run) => {
          assert_true(@bui.text_run_mask(old_run) is None)
          match @bui.text_run_mask(new_run) {
            Some((mask, dims)) => {
              assert_true(dims[0] > 0)
              assert_true(dims[1] > 0)
              assert_eq(mask.length(), dims[0] * dims[1])
            }
            None => assert_true(false)
          }

          let r = @bui.raster_create(64, 64).unwrap()
          @bui.raster_clear(r, 0, 0, 64, 64)
          let before = @bui.raster_pixels(r).unwrap()
          let white : FixedArray[Float] = [1.0, 1.0, 1.0, 1.0]
          @bui.raster_text_run(r, 4.0, 30.0, old_run, white)
          let after_stale = @bui.raster_pixels(r).unwrap()
          assert_eq(before.length(), after_stale.length())
          let mut stale_diff = 0
          for i = 0; i < before.length(); i = i + 1 {
            if before[i] != after_stale[i] {
              stale_diff = stale_diff + 1
            }
          }
          assert_eq(stale_diff, 0)

          // positive control: fresh run draws changed pixels on the same raster
          @bui.raster_text_run(r, 4.0, 30.0, new_run, white)
          let after_new = @bui.raster_pixels(r).unwrap()
          let mut new_diff = 0
          for i = 0; i < after_stale.length(); i = i + 1 {
            if after_stale[i] != after_new[i] {
              new_diff = new_diff + 1
            }
          }
          assert_true(new_diff > 0)
          @bui.raster_free(r)
        }
        None => assert_true(false)
      }
    }
    None => assert_true(false)
  }
  @bui.text_sync()
}
