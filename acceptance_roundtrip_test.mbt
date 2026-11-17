///|
test "grid conversion decodes the format it requested even for ambiguous codes" {
  let hash = @geocodec.describe_cell("dr", GeoHash).unwrap()
  let locator = @geocodec.describe_cell("dr", Maidenhead).unwrap()
  assert_true(hash.region == @geocodec.geohash_bounds("dr").unwrap())
  assert_true(locator.region == @geocodec.maidenhead_bounds("dr").unwrap())
  assert_false(hash.region.intersects(locator.region))
  assert_true(@geocodec.describe_cell("dr", PlusCode) is None)
  assert_true(@geocodec.describe_cell("dr", Decimal) is None)
  let known = @geocodec.parse_location("geo:40.77,-73.95;u=40").unwrap()
  let unknown = @geocodec.parse_location("40.77,-73.95").unwrap()
  for source in [known, unknown] {
    let result = source.convert_to_cell(GeoHash, 2).unwrap()
    assert_true(result.source == source)
    assert_eq(result.target.raw, "dr")
    assert_eq(result.target.format, GeoHash)
    assert_true(result.target.region == hash.region)
    assert_true(result.target.contains_point(source.point))
    assert_eq(result.target.uncertainty_known(), source.uncertainty_known())
  }
}

///|
test "geo URI WGS84 width and exact coordinate limits precede floating parsing" {
  for text in [
    "geo:090,0", "geo:0,0000", "geo:90.0000000000000001,0",
    "geo:-90.0000000000000001,0", "geo:0,180.0000000000000001",
    "geo:0,-180.0000000000000001",
  ] {
    assert_true(@geocodec.geouri_parse(text) is None)
    assert_true(@geocodec.parse_location(text) is None)
  }
  for text in ["geo:09,001", "geo:90.0000000000000000,180", "geo:-90,-180"] {
    assert_eq(@geocodec.geouri_parse(text).unwrap().raw, text)
  }
}

///|
test "a point rendered as geo URI keeps all representable digits" {
  let source = @geocodec.parse_location("1.123456789123,2.123456789123").unwrap()
  let uri = source.to_geouri()
  assert_eq(uri, "geo:1.123456789123,2.123456789123")
  let back = @geocodec.parse_location(uri).unwrap()
  assert_true(back.point == source.point)
  assert_eq(back.uncertainty_m, None)
}

///|
test "a converted URI with a near-limit uncertainty remains readable" {
  let input = "geo:0,0;u=8988465674300" + "0".repeat(295)
  let source = @geocodec.parse_location(input).unwrap()
  let cell = source.to_cell(PlusCode, 15).unwrap()
  let parsed = @geocodec.parse_location(cell.to_geouri()).unwrap()
  assert_true(parsed.point == cell.point)
  assert_eq(parsed.uncertainty_m, cell.uncertainty_m)
  assert_true(parsed.uncertainty_m.unwrap() >= source.uncertainty_m.unwrap())
}

///|
test "every Plus Code precision decodes the northern row and date-line edges" {
  for lng in [-180.0, 179.9999999] {
    let point = @geocodec.LatLng::new(90.0, lng).unwrap()
    for length in [2, 4, 6, 8, 10, 11, 12, 13, 14, 15] {
      let code = @geocodec.pluscode_encode(point, code_length=length).unwrap()
      let bounds = @geocodec.pluscode_bounds(code).unwrap()
      assert_eq(bounds.north(), 90.0)
      assert_true(bounds.height() > 0.0 && bounds.width() > 0.0)
      assert_true(bounds.contains(point))
      assert_false(bounds.crosses_antimeridian())
      if lng > 0.0 {
        assert_eq(bounds.east(), 180.0)
      }
      assert_eq(
        @geocodec.pluscode_encode(bounds.center().unwrap(), code_length=length),
        Some(code),
      )
    }
  }
}

///|
test "a one-point Geohash cover selects the point's canonical encoded key" {
  for (lat, lng) in [(-1.0e-15, -1.0e-15), (-1.0e-15, 0.0), (0.0, 180.0),
    (0.0, -180.0), (90.0, 180.0), (0.0, 179.99999999999997)] {
    let point = @geocodec.LatLng::new(lat, lng).unwrap()
    let bounds = @geocodec.BoundingBox::new(lat, lng, lat, lng).unwrap()
    for precision in 1..<=12 {
      let key = @geocodec.geohash_encode(point, precision).unwrap()
      assert_eq(@geocodec.geohash_cover(bounds, precision, max_cells=1), Some([key]))
    }
  }
  let east = @geocodec.BoundingBox::new(0.0, 179.0, 0.0, 180.0).unwrap()
  let cells = @geocodec.geohash_cover(east, 2, max_cells=2).unwrap()
  assert_eq(cells, ["80", "xb"])
  assert_true(@geocodec.geohash_cover(east, 2, max_cells=1) is None)
}
