// Maidenhead locators use successive radices 18, 10, 24, 10, 24. Keep both
// axes on the finest supported integer grid so adjacent resolutions nest.

///|
let maidenhead_weights : Array[Int64] = [57600L, 5760L, 240L, 24L, 1L]

///|
/// Encode two to ten characters. The fifth pair subdivides its parent into
/// 24 by 24 cells, following the IARU Region 1 2017 recommendation.
pub fn maidenhead_encode(point : LatLng, precision~ : Int32 = 6) -> String? {
  if precision < 2 || precision > 10 || precision % 2 == 1 {
    return None
  }
  let mut lon = decimal_grid_floor(point.lng(), 2880L) + 518400L
  let mut lat = decimal_grid_floor(point.lat(), 5760L) + 518400L
  // The north pole is represented by the final latitude row. Longitudes are
  // already canonicalized to [-180, 180) by LatLng's constructor.
  if lat >= 1036800L {
    lat = 1036799L
  }
  let out = StringBuilder()
  for pair in 0..<(precision / 2) {
    let weight = maidenhead_weights[pair]
    let base = if pair % 2 == 0 { 'A'.to_int() } else { '0'.to_int() }
    out.write_char((base + (lon / weight).to_int()).unsafe_to_char())
    out.write_char((base + (lat / weight).to_int()).unsafe_to_char())
    lon = lon % weight
    lat = lat % weight
  }
  Some(out.to_string())
}

///|
/// The exact grid rectangle for a two-, four-, six-, eight- or ten-character
/// locator. Upper and lower endpoint division are independent at the poles.
pub fn maidenhead_bounds(locator : String) -> BoundingBox? {
  let chars = chars_of(ascii_upper(trim_ascii(locator)))
  let length = chars.length()
  if length < 2 || length > 10 || length % 2 == 1 {
    return None
  }
  let mut lon = -518400L
  let mut lat = -518400L
  for pair in 0..<(length / 2) {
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
  let step = maidenhead_weights[length / 2 - 1]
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
