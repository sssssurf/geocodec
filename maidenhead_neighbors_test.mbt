///|
test "Maidenhead returns eight neighbors in compass order" {
  assert_eq(
    maidenhead_neighbors(" io91wm "),
    Some([
      "IO91VL", "IO91WL", "IO91XL", "IO91VM", "IO91XM", "IO91VN", "IO91WN", "IO91XN",
    ]),
  )
}

///|
test "Maidenhead carries across mixed radix at every supported precision" {
  for
    (west, east) in [
      ("IO", "JO"),
      ("IO90", "JO00"),
      ("IO90XA", "JO00AA"),
      ("IO90XA90", "JO00AA00"),
      ("IO90XA90XA", "JO00AA00AA"),
    ] {
    assert_eq(maidenhead_adjacent(west, 1, 0), Some(east))
    assert_eq(maidenhead_adjacent(east, -1, 0), Some(west))
    assert_eq(
      maidenhead_bounds(west).unwrap().east(),
      maidenhead_bounds(east).unwrap().west(),
    )
  }
  assert_eq(
    maidenhead_adjacent("IO91WM", -2147483648, 2147483647),
    maidenhead_adjacent("IO91WM", -3008, 4320),
  )
}

///|
test "Maidenhead neighbors wrap longitude and clamp latitude at both poles" {
  assert_eq(
    maidenhead_neighbors("RR"),
    Some(["QQ", "RQ", "AQ", "QR", "AR", "QR", "RR", "AR"]),
  )
  assert_eq(
    maidenhead_neighbors("AA"),
    Some(["RA", "AA", "BA", "RA", "BA", "RB", "AB", "BB"]),
  )
  assert_eq(maidenhead_adjacent("RR99XX99XX", 1, 1), Some("AR09AX09AX"))
  assert_eq(maidenhead_adjacent("AA00AA00AA", -1, -1), Some("RA90XA90XA"))
}

///|
test "one neighbor workflow preserves the selected grid and rejects point formats" {
  let cells : Array[(String, LocationFormat)] = [
    ("dr", GeoHash),
    ("dr", Maidenhead),
    ("8FVC9G8F+6X", PlusCode),
  ]
  for (code, format) in cells {
    let location = describe_cell(code, format).unwrap()
    let neighbors = location.neighbors().unwrap()
    assert_eq(neighbors.length(), 8)
    assert_eq(cell_neighbors(code, format), Some(neighbors))
    for neighbor in neighbors {
      assert_eq(describe_cell(neighbor, format).unwrap().format, format)
    }
  }
  assert_true(cell_neighbors("dr", GeoHash) != cell_neighbors("dr", Maidenhead))
  assert_eq(cell_neighbors("geo:1,2", GeoUri), None)
  assert_eq(parse_location("geo:1,2").unwrap().neighbors(), None)
  assert_eq(cell_neighbors("ZZ99ZZ", Maidenhead), None)
  assert_eq(cell_neighbors("9G8F+6X", PlusCode), None)
  assert_eq(maidenhead_adjacent("IO9", 0, 0), None)
}
