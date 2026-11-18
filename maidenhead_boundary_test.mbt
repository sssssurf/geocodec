///|
test "ten-character Maidenhead subdivides its parent by 24" {
  let point = @geocodec.LatLng::new(51.5074, -0.1278).unwrap()
  assert_eq(
    @geocodec.maidenhead_encode(point, precision=10),
    Some("IO91WM41PS"),
  )
  let parent = @geocodec.maidenhead_bounds("IO91WM41").unwrap()
  let child = @geocodec.maidenhead_bounds("IO91WM41PS").unwrap()
  assert_true((parent.width() / child.width() - 24.0).abs() < 1.0e-8)
  assert_true((parent.height() / child.height() - 24.0).abs() < 1.0e-8)
  assert_true(child.contains(point))
}

///|
test "Maidenhead polar rows and date-line edges remain valid at every precision" {
  for
    (lat, lng) in [
      (90.0, 179.99),
      (-90.0, -180.0),
      (89.999999, 179.999999),
      (-89.999999, -179.999999),
    ] {
    let point = @geocodec.LatLng::new(lat, lng).unwrap()
    for precision in [2, 4, 6, 8, 10] {
      let code = @geocodec.maidenhead_encode(point, precision~).unwrap()
      let bounds = @geocodec.maidenhead_bounds(code).unwrap()
      assert_true(bounds.contains(point))
      assert_true(bounds.north() <= 90.0 && bounds.south() >= -90.0)
      assert_true(bounds.width() > 0.0 && bounds.height() > 0.0)
      assert_eq(
        @geocodec.maidenhead_encode(bounds.center().unwrap(), precision~),
        Some(code),
      )
    }
  }
  let last = @geocodec.maidenhead_bounds("RR99XX99XX").unwrap()
  assert_eq(last.north(), 90.0)
  assert_eq(last.east(), 180.0)
}

///|
test "Maidenhead boundary quantization is consistent across parent prefixes" {
  let before = @geocodec.LatLng::new(-1.0e-15, -1.0e-15).unwrap()
  let after = @geocodec.LatLng::new(0.0, 0.0).unwrap()
  assert_eq(
    @geocodec.maidenhead_encode(before, precision=10),
    Some("II99XX99XX"),
  )
  assert_eq(
    @geocodec.maidenhead_encode(after, precision=10),
    Some("JJ00AA00AA"),
  )
  for precision in [2, 4, 6, 8] {
    let parent = @geocodec.maidenhead_encode(before, precision~).unwrap()
    assert_eq(parent, "II99XX99XX"[0:precision].to_owned())
  }
}
