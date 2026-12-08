///|
test "each grid returns the expected keys and exactly exhausts its date-line budget" {
  let box = @geocodec.BoundingBox::new(-1.0, 179.0, 1.0, -179.0).unwrap()
  let cases : Array[(@geocodec.LocationFormat, Int32, Array[String])] = [
    (GeoHash, 1, ["2", "r", "8", "x"]),
    (PlusCode, 2, ["62000000+", "6V000000+"]),
    (Maidenhead, 2, ["AI", "RI", "AJ", "RJ"]),
  ]
  for (format, precision, expected) in cases {
    let count = expected.length()
    assert_eq(
      @geocodec.cell_cover(box, format, precision, max_cells=count),
      Ok(expected),
    )
    assert_eq(
      @geocodec.cell_cover(box, format, precision, max_cells=count - 1),
      Err(CellBudgetExceeded),
    )
    for key in expected {
      assert_true(
        @geocodec.describe_cell(key, format).unwrap().region.intersects(box),
      )
    }
  }
  assert_eq(@geocodec.geohash_cover(box, 1), Some(["2", "r", "8", "x"]))
}

///|
test "closed date-line geometry deduplicates wide crossings and distinguishes a meridian from the world" {
  let almost_world = @geocodec.BoundingBox::new(-1.0, 170.0, 1.0, 160.0).unwrap()
  let world = @geocodec.BoundingBox::new(-90.0, -180.0, 90.0, 180.0).unwrap()
  let meridian = @geocodec.BoundingBox::new(-90.0, 180.0, 90.0, 180.0).unwrap()
  let equivalent = @geocodec.BoundingBox::new(-90.0, 180.0, 90.0, -180.0).unwrap()
  let edge = @geocodec.BoundingBox::new(0.0, 179.0, 0.0, 180.0).unwrap()
  let cases : Array[(@geocodec.LocationFormat, Int32, Int32, Int32, Int32)] = [
    (GeoHash, 1, 16, 32, 4),
    (PlusCode, 2, 18, 162, 9),
    (Maidenhead, 2, 36, 324, 18),
  ]
  for (format, precision, near_count, world_count, rows) in cases {
    let keys = @geocodec.cell_cover(
      almost_world,
      format,
      precision,
      max_cells=near_count,
    ).unwrap()
    assert_eq(keys.length(), near_count)
    let seen : Map[String, Bool] = Map([])
    for key in keys {
      seen[key] = true
    }
    assert_eq(seen.length(), near_count)
    assert_eq(
      @geocodec.cell_cover(world, format, precision, max_cells=world_count)
      .unwrap()
      .length(),
      world_count,
    )
    let line = @geocodec.cell_cover(meridian, format, precision, max_cells=rows).unwrap()
    assert_eq(line.length(), rows)
    assert_eq(
      @geocodec.cell_cover(equivalent, format, precision, max_cells=rows),
      Ok(line),
    )
    assert_eq(
      @geocodec.cell_cover(edge, format, precision, max_cells=2)
      .unwrap()
      .length(),
      2,
    )
  }
}

///|
test "point and tiny date-line covers agree with each point encoder at every precision" {
  let max_west = 179.999999999
  let min_east = -179.999999999
  let tiny = @geocodec.BoundingBox::new(89.999999999, max_west, 90.0, min_east).unwrap()
  let grids : Array[@geocodec.LocationFormat] = [GeoHash, PlusCode, Maidenhead]
  for format in grids {
    for precision in neighbor_precisions(format) {
      for
        (lat, lng) in [
          (-90.0, -180.0),
          (90.0, 180.0),
          (40.6, 129.7),
          (-1.0e-15, -1.0e-15),
        ] {
        let point = @geocodec.LatLng::new(lat, lng).unwrap()
        let source = @geocodec.BoundingBox::new(lat, lng, lat, lng).unwrap()
        let expected = point_key(point, format, precision)
        assert_eq(
          @geocodec.cell_cover(source, format, precision, max_cells=1),
          Ok([expected]),
        )
      }
      let west = point_key(
        @geocodec.LatLng::new(90.0, max_west).unwrap(),
        format,
        precision,
      )
      let east = point_key(
        @geocodec.LatLng::new(90.0, min_east).unwrap(),
        format,
        precision,
      )
      assert_eq(
        @geocodec.cell_cover(tiny, format, precision, max_cells=2),
        Ok([east, west]),
      )
    }
  }
}

///|
fn point_key(
  point : @geocodec.LatLng,
  format : @geocodec.LocationFormat,
  precision : Int32,
) -> String {
  match format {
    GeoHash => @geocodec.geohash_encode(point, precision).unwrap()
    PlusCode => @geocodec.pluscode_encode(point, code_length=precision).unwrap()
    Maidenhead => @geocodec.maidenhead_encode(point, precision~).unwrap()
    _ => abort("expected a grid")
  }
}

///|
test "cover requests distinguish invalid input from a budget rejection without multiplying the full world" {
  let world = @geocodec.BoundingBox::new(-90.0, -180.0, 90.0, 180.0).unwrap()
  let cases : Array[(@geocodec.LocationFormat, Int32)] = [
    (GeoHash, 12),
    (PlusCode, 15),
    (Maidenhead, 10),
  ]
  for (format, precision) in cases {
    assert_eq(
      @geocodec.cell_cover(world, format, precision, max_cells=2147483647),
      Err(CellBudgetExceeded),
    )
    assert_eq(
      @geocodec.cell_cover(world, format, precision, max_cells=0),
      Err(InvalidCellBudget),
    )
  }
  assert_eq(@geocodec.cell_cover(world, GeoUri, 6), Err(UnsupportedGrid))
  assert_eq(@geocodec.cell_cover(world, GeoHash, 13), Err(InvalidPrecision))
  assert_eq(@geocodec.cell_cover(world, PlusCode, 9), Err(InvalidPrecision))
  assert_eq(@geocodec.cell_cover(world, PlusCode, 16), Err(InvalidPrecision))
  assert_eq(@geocodec.cell_cover(world, Maidenhead, 3), Err(InvalidPrecision))
}

///|
// Brute-force the coarsest grids by testing the half-open geometry of each
// individual cell. This uses no ranges or quantizers from the cover engine.
test "coarse covers match an exhaustive rectangle oracle" {
  let grids : Array[(@geocodec.LocationFormat, Int32, Int32, Int32)] = [
    (GeoHash, 1, 4, 8),
    (PlusCode, 2, 9, 18),
    (Maidenhead, 2, 18, 18),
  ]
  for
    (south, west, north, east) in [
      (-90.0, -180.0, 90.0, 180.0),
      (-12.0, 175.0, 61.0, -177.0),
      (-1.0, 170.0, 1.0, 160.0),
      (-10.0, -20.0, 0.0, 0.0),
      (0.0, 179.0, 0.0, 180.0),
      (90.0, -180.0, 90.0, -180.0),
      (-90.0, 180.0, 25.0, 180.0),
      (15.0, 180.0, 60.0, -168.0),
    ] {
    let query = @geocodec.BoundingBox::new(south, west, north, east).unwrap()
    for (format, precision, rows, columns) in grids {
      let expected : Array[String] = []
      let height = 180.0 / rows.to_double()
      let width = 360.0 / columns.to_double()
      for row in 0..<rows {
        let lo = -90.0 + row.to_double() * height
        let hi = lo + height
        if north < lo || south > hi || (south == hi && hi != 90.0) {
          continue
        }
        for col in 0..<columns {
          let left = -180.0 + col.to_double() * width
          let right = left + width
          let overlaps = if west <= east {
            east >= left && west < right
          } else {
            west < right || east >= left
          }
          if overlaps || (col == 0 && (west == 180.0 || east == 180.0)) {
            let center = @geocodec.LatLng::new(
              lo + height / 2.0,
              left + width / 2.0,
            ).unwrap()
            expected.push(point_key(center, format, precision))
          }
        }
      }
      assert_eq(@geocodec.cell_cover(query, format, precision), Ok(expected))
    }
  }
}
