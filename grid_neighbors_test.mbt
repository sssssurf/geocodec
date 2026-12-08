///|
test "Plus Code offsets retain the exact grid cell at maximum precision" {
  let source = "8FVC9G8F+6XVRWCM"
  // Exact mixed-radix reference: five base-20 pairs, then five 5-by-4 cells.
  for
    (dx, dy, expected) in [
      (2147483647, 0, "86VG9M89+6HVRWCJ"),
      (-2147483648, 0, "8PV8998J+69VRWCM"),
      (0, 2147483647, "CFXCXGXF+XXVRWRV"),
      (0, -2147483648, "4FHCFG8F+GX72PJ3"),
      (1, 0, "8FVC9G8F+6XVRWCP"),
      (0, -1, "8FVC9G8F+6XVRWCF"),
    ] {
    assert_eq(pluscode_adjacent(source, dx, dy), Some(expected))
  }
}

///|
fn neighbor_precisions(format : LocationFormat) -> Array[Int32] {
  match format {
    GeoHash => [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]
    PlusCode => [2, 4, 6, 8, 10, 11, 12, 13, 14, 15]
    Maidenhead => [2, 4, 6, 8, 10]
    _ => []
  }
}

///|
test "all three grids share ordered neighbors across the date line and polar rows" {
  let dateline = parse_location("geo:37.42,179.999999999").unwrap()
  let north = parse_location("geo:90,179.999999999").unwrap()
  let south = parse_location("geo:-90,-180").unwrap()
  let grids : Array[LocationFormat] = [GeoHash, PlusCode, Maidenhead]
  for format in grids {
    for precision in neighbor_precisions(format) {
      let cell = dateline.to_cell(format, precision).unwrap()
      let adjacent = cell.neighbors().unwrap()
      assert_eq(adjacent.length(), 8)
      assert_eq(cell_neighbors(cell.raw, format), Some(adjacent))
      let east = describe_cell(adjacent[4], format).unwrap()
      assert_eq(east.region.west(), -180.0)
      assert_eq(east.neighbors().unwrap()[3], cell.raw)
      let n = north.to_cell(format, precision).unwrap()
      let n_cells = n.neighbors().unwrap()
      assert_eq(n_cells[5], n_cells[3])
      assert_eq(n_cells[6], n.raw)
      assert_eq(n_cells[7], n_cells[4])
      let s = south.to_cell(format, precision).unwrap()
      let s_cells = s.neighbors().unwrap()
      assert_eq(s_cells[0], s_cells[3])
      assert_eq(s_cells[1], s.raw)
      assert_eq(s_cells[2], s_cells[4])
    }
  }
}
