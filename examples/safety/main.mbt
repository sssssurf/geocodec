///|
fn main {
  let unknown = @geocodec.parse_location("geo:1,2").unwrap()
  println("unknown_is_none: " + (unknown.uncertainty_m is None).to_string())
  let first = unknown.to_cell(@geocodec.PlusCode, 10).unwrap()
  let second = first.to_cell(@geocodec.GeoHash, 8).unwrap()
  println(
    "chained_unknown_is_none: " + (second.uncertainty_m is None).to_string(),
  )
  println(
    "chained_URI_omits_u: " + (!second.to_geouri().contains(";u=")).to_string(),
  )
  let exact = @geocodec.parse_location("geo:1,2;u=0").unwrap()
  println("explicit_zero: " + (exact.uncertainty_m == Some(0.0)).to_string())
  println(
    "unknown_CRS_rejected: " +
    (@geocodec.geouri_parse("geo:1,2;crs=custom-grid") is None).to_string(),
  )
  let tiny = "geo:1.123456789123,2;u=0.0000001"
  println(
    "tiny_u_preserved: " +
    (@geocodec.geouri_format(@geocodec.geouri_parse(tiny).unwrap()) == tiny).to_string(),
  )
  let uncertain = @geocodec.parse_location("geo:48.198634,16.371648;u=40").unwrap()
  let fine = uncertain.to_cell(@geocodec.PlusCode, 15).unwrap()
  println(
    "fine_grid_keeps_40m_bound: " +
    (fine.uncertainty_m.unwrap() >= 40.0).to_string(),
  )
  println(
    "grid_radius_below_1cm: " + (fine.cell_radius_m.unwrap() < 0.01).to_string(),
  )
  println(
    "plus_boundary: " +
    @geocodec.pluscode_encode(
      @geocodec.LatLng::new(40.6, 129.7).unwrap(),
      code_length=8,
    ).unwrap(),
  )
  println(
    "plus_west_neighbor: " +
    @geocodec.pluscode_encode(
      @geocodec.LatLng::new(40.6, 129.69999999999996).unwrap(),
      code_length=8,
    ).unwrap(),
  )
  println(
    "plus_south_neighbor: " +
    @geocodec.pluscode_encode(
      @geocodec.LatLng::new(40.599999999999994, 129.7).unwrap(),
      code_length=8,
    ).unwrap(),
  )
  let from_text = @geocodec.parse_location("-2.804,7.003").unwrap()
  println(
    "plus_large_offset: " +
    @geocodec.pluscode_adjacent("8FVC9G8F+6XVRWCM", 2147483647, 0).unwrap(),
  )
  println(
    "text_pluscode: " + from_text.to_cell(@geocodec.PlusCode, 13).unwrap().raw,
  )
  let edge = @geocodec.BoundingBox::new(-1.0, 179.0, 1.0, 180.0).unwrap()
  println(
    "date_line_alias: " +
    edge.contains(@geocodec.LatLng::new(0.0, -180.0).unwrap()).to_string(),
  )
  println(
    "DMS_seconds_positive: " +
    (@geocodec.parse_dms("51d30m26.5s", true).unwrap() > 0.0).to_string(),
  )
  let almost_world = @geocodec.BoundingBox::new(-1.0, 170.0, 1.0, 160.0).unwrap()
  println(
    "unique_cover_budget: " +
    (@geocodec.geohash_cover(almost_world, 1, max_cells=16).unwrap().length() ==
    16).to_string(),
  )
  let city = @geocodec.parse_location("geo:40.77,-73.95;u=40").unwrap()
  let target = city.to_cell(@geocodec.GeoHash, 2).unwrap()
  println("explicit_geohash_target: " + target.format.name() + " " + target.raw)
  println(
    "geohash_contains_source: " + target.contains_point(city.point).to_string(),
  )
  let pole = @geocodec.pluscode_bounds("C2X2X2X2+X2R").unwrap()
  println("north_pole_bound: " + (pole.north() == 90.0).to_string())
  println(
    "out_of_range_decimal_rejected: " +
    (@geocodec.geouri_parse("geo:90.0000000000000001,0") is None).to_string(),
  )
  let tiny_box = @geocodec.BoundingBox::new(
    -1.0e-15, -1.0e-15, -1.0e-15, -1.0e-15,
  ).unwrap()
  let keys = @geocodec.geohash_cover(tiny_box, 2, max_cells=1).unwrap()
  println("split_boundary_cover: " + keys[0])
  let london = @geocodec.LatLng::new(51.5074, -0.1278).unwrap()
  println(
    "maidenhead_10: " +
    @geocodec.maidenhead_encode(london, precision=10).unwrap(),
  )
  let grids : Array[(@geocodec.LocationFormat, Int32)] = [
    (@geocodec.GeoHash, 6),
    (@geocodec.PlusCode, 10),
    (@geocodec.Maidenhead, 6),
  ]
  let location = @geocodec.parse_location("geo:51.5074,-0.1278").unwrap()
  for (format, precision) in grids {
    let cell = location.to_cell(format, precision).unwrap()
    let neighbors = cell.neighbors().unwrap()
    println(
      "neighbors_" +
      format.name() +
      ": " +
      neighbors.length().to_string() +
      " east=" +
      neighbors[4],
    )
  }
  let locator = @geocodec.maidenhead_bounds("RR99XX99XX").unwrap()
  let scanned = @geocodec.parse_codes("(geo:1,2;tag=(room)).")
  println("scan_uri_value: " + scanned[0].raw)
  println(
    "empty_scan_budget: " +
    @geocodec.parse_codes("IO91WM", max_results=0).length().to_string(),
  )
  println(
    "maidenhead_pole: " +
    (locator.north() == 90.0 && locator.east() == 180.0).to_string(),
  )
  let viewport = @geocodec.BoundingBox::new(-1.0, 179.0, 1.0, -179.0).unwrap()
  for
    (format, precision) in [
      (@geocodec.GeoHash, 1),
      (@geocodec.PlusCode, 2),
      (@geocodec.Maidenhead, 2),
    ] {
    let keys = @geocodec.cell_cover(viewport, format, precision, max_cells=4).unwrap()
    println("cover_" + format.name() + ": " + keys.join(","))
  }
  println(
    "cover_budget_rejected: " +
    (@geocodec.cell_cover(viewport, @geocodec.Maidenhead, 2, max_cells=3)
    is Err(@geocodec.CellBudgetExceeded)).to_string(),
  )
  let small = @geocodec.parse_location("geo:50,17;u=0.0000000000001").unwrap()
  println(
    "tiny_cover_expands: " +
    (small.region.south() < 50.0 &&
    small.region.north() > 50.0 &&
    small.region.west() < 17.0 &&
    small.region.east() > 17.0).to_string(),
  )
  let zero = @geocodec.parse_location("geo:50,17;u=0").unwrap()
  let outside = @geocodec.LatLng::new(50.0000000005, 17.0).unwrap()
  println(
    "exact_region_excludes_outside: " +
    (!zero.contains_point(outside)).to_string(),
  )
  println(
    "mixed_dms_rejected: " +
    (@geocodec.parse_location("30 0 0 N,179.9 59 59 E") is None).to_string(),
  )
}
