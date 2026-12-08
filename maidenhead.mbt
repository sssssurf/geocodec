// Maidenhead locators use successive radices 18, 10, 24, 10, 24. Keep both
// axes on the finest supported integer grid so adjacent resolutions nest.

///|
let maidenhead_weights : Array[Int64] = [57600L, 5760L, 240L, 24L, 1L]

///|
const MAIDENHEAD_SPAN : Int64 = 1036800L

///|
/// Encode two to ten characters. The fifth pair subdivides its parent into
/// 24 by 24 cells, following the IARU Region 1 2017 recommendation.
pub fn maidenhead_encode(point : LatLng, precision~ : Int32 = 6) -> String? {
  if precision < 2 || precision > 10 || precision % 2 == 1 {
    return None
  }
  let lon = maidenhead_lng_index(point.lng())
  let lat = maidenhead_lat_index(point.lat())
  Some(maidenhead_grid_code(lon, lat, precision / 2))
}

///|
fn maidenhead_lng_index(lng : Double) -> Int64 {
  decimal_grid_floor(lng, 2880L) + 518400L
}

///|
fn maidenhead_lat_index(lat : Double) -> Int64 {
  let index = decimal_grid_floor(lat, 5760L) + 518400L
  // The north pole is represented by the final latitude row. Longitudes are
  // already canonicalized to [-180, 180) by LatLng's constructor.
  if index >= MAIDENHEAD_SPAN {
    MAIDENHEAD_SPAN - 1L
  } else {
    index
  }
}

///|
fn maidenhead_cover_cells(
  box : BoundingBox,
  precision : Int32,
  max_cells : Int32,
) -> Result[Array[String], GridCoverError] {
  if precision < 2 || precision > 10 || precision % 2 == 1 {
    return Err(InvalidPrecision)
  }
  let pairs = precision / 2
  let step = maidenhead_weights[pairs - 1]
  collect_grid_cover(
    box,
    MAIDENHEAD_SPAN / step,
    fn(lat) { maidenhead_lat_index(lat) / step },
    fn(lng) { maidenhead_lng_index(lng) / step },
    fn(row, col) { maidenhead_grid_code(col * step, row * step, pairs) },
    max_cells,
  )
}

///|
fn maidenhead_grid_code(x : Int64, y : Int64, pairs : Int32) -> String {
  let mut lon = x
  let mut lat = y
  let out = StringBuilder()
  for pair in 0..<pairs {
    let weight = maidenhead_weights[pair]
    let base = if pair % 2 == 0 { 'A'.to_int() } else { '0'.to_int() }
    out.write_char((base + (lon / weight).to_int()).unsafe_to_char())
    out.write_char((base + (lat / weight).to_int()).unsafe_to_char())
    lon = lon % weight
    lat = lat % weight
  }
  out.to_string()
}

///|
/// Lower corner on the finest grid, measured east and north from (-180, -90).
fn maidenhead_grid_position(locator : String) -> (Int64, Int64, Int32)? {
  let chars = chars_of(ascii_upper(trim_ascii(locator)))
  let length = chars.length()
  if length < 2 || length > 10 || length % 2 == 1 {
    return None
  }
  let pairs = length / 2
  let mut lon = 0L
  let mut lat = 0L
  for pair in 0..<pairs {
    let base = if pair % 2 == 0 { 'A'.to_int() } else { '0'.to_int() }
    let count = if pair == 0 { 18 } else if pair % 2 == 0 { 24 } else { 10 }
    let x = chars[pair * 2].to_int() - base
    let y = chars[pair * 2 + 1].to_int() - base
    if x < 0 || x >= count || y < 0 || y >= count {
      return None
    }
    let weight = maidenhead_weights[pair]
    lon = lon + x.to_int64() * weight
    lat = lat + y.to_int64() * weight
  }
  Some((lon, lat, pairs))
}

///|
/// The exact grid rectangle for a two-, four-, six-, eight- or ten-character
/// locator. Both endpoints are computed on the integer grid.
pub fn maidenhead_bounds(locator : String) -> BoundingBox? {
  guard maidenhead_grid_position(locator) is Some((lon, lat, pairs)) else {
    return None
  }
  let step = maidenhead_weights[pairs - 1]
  let lon = lon - 518400L
  let lat = lat - 518400L
  BoundingBox::new(
    lat.to_double() / 5760.0,
    lon.to_double() / 2880.0,
    (lat + step).to_double() / 5760.0,
    (lon + step).to_double() / 2880.0,
  )
}

///|
/// The centre of a Maidenhead locator.
pub fn maidenhead_decode(locator : String) -> LatLng? {
  match maidenhead_bounds(locator) {
    None => None
    Some(b) => b.center()
  }
}

///|
fn maidenhead_grid_shift(
  grid : (Int64, Int64, Int32),
  dx : Int32,
  dy : Int32,
) -> String {
  let (lon, lat, pairs) = grid
  let span = MAIDENHEAD_SPAN
  let step = maidenhead_weights[pairs - 1]
  // Full Int32 offsets fit in Int64 even at the coarsest precision.
  let shifted_lon = (lon + dx.to_int64() * step) % span
  let x = if shifted_lon < 0L { shifted_lon + span } else { shifted_lon }
  let shifted_lat = lat + dy.to_int64() * step
  let y = if shifted_lat < 0L {
    0L
  } else if shifted_lat >= span {
    span - step
  } else {
    shifted_lat
  }
  maidenhead_grid_code(x, y, pairs)
}

///|
/// Move dx columns east and dy rows north at the locator's precision.
/// Longitude wraps at the date line. Latitude clamps to the polar rows.
pub fn maidenhead_adjacent(locator : String, dx : Int32, dy : Int32) -> String? {
  guard maidenhead_grid_position(locator) is Some(grid) else { return None }
  Some(maidenhead_grid_shift(grid, dx, dy))
}

///|
/// Eight directional slots, ordered SW, S, SE, W, E, NW, N, NE.
/// At the poles, clamping may repeat a cell or return the input cell.
pub fn maidenhead_neighbors(locator : String) -> Array[String]? {
  guard maidenhead_grid_position(locator) is Some(grid) else { return None }
  Some(
    neighbor_offsets.map(fn(offset) {
      maidenhead_grid_shift(grid, offset.0, offset.1)
    }),
  )
}
