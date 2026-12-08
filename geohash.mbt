// Geohash: interleaved base-32 latitude/longitude cells.
//
// The encoding is the classic Gustavo Niemeyer scheme: longitudes are split
// first, then latitudes, and every five bits select one character from the
// alphabet `0123456789bcdefghjkmnpqrstuvwxyz` (a, i, l and o are omitted).

///|
/// The geohash alphabet, in value order.
pub const GEOHASH_ALPHABET : String = "0123456789bcdefghjkmnpqrstuvwxyz"

///|
/// The maximum number of characters a geohash can have here. Twelve
/// characters already resolve to under a centimetre.
pub const GEOHASH_MAX_PRECISION : Int32 = 12

///|
/// Encode a point as a geohash of `precision` characters (1 to 12).
pub fn geohash_encode(point : LatLng, precision : Int32) -> String? {
  if precision < 1 || precision > GEOHASH_MAX_PRECISION {
    return None
  }
  let lat_bits = precision * 5 / 2
  let lng_bits = precision * 5 - lat_bits
  let row = geohash_axis_index(point.lat(), -90.0, 90.0, lat_bits)
  let column = geohash_axis_index(point.lng(), -180.0, 180.0, lng_bits)
  Some(geohash_from_indices(row, column, lat_bits, lng_bits))
}

///|
/// Compare directly with split points. Adding 90/180 before dividing can round
/// a coordinate just below a split onto it and select the wrong cell.
fn geohash_axis_index(
  coordinate : Double,
  low : Double,
  high : Double,
  bits : Int32,
) -> Int32 {
  let mut index = 0
  let mut lower = low
  let mut upper = high
  for _ in 0..<bits {
    let mid = (lower + upper) / 2.0
    index = index << 1
    if coordinate >= mid {
      index = index | 1
      lower = mid
    } else {
      upper = mid
    }
  }
  index
}

///|
fn geohash_from_indices(
  row : Int32,
  column : Int32,
  lat_bits : Int32,
  lng_bits : Int32,
) -> String {
  let alphabet = chars_of(GEOHASH_ALPHABET)
  let mut lat = lat_bits
  let mut lng = lng_bits
  let mut bits = 0
  let mut filled = 0
  let mut split_lng = true
  let out = StringBuilder()
  for _ in 0..<(lat_bits + lng_bits) {
    let bit = if split_lng {
      lng = lng - 1
      (column >> lng) & 1
    } else {
      lat = lat - 1
      (row >> lat) & 1
    }
    bits = (bits << 1) | bit
    filled = filled + 1
    if filled == 5 {
      out.write_char(alphabet[bits])
      bits = 0
      filled = 0
    }
    split_lng = !split_lng
  }
  out.to_string()
}

///|
/// The bounding box a geohash denotes, or `None` when the string is not a
/// geohash.
pub fn geohash_bounds(code : String) -> BoundingBox? {
  let chars = chars_of(ascii_lower(trim_ascii(code)))
  if chars.length() < 1 || chars.length() > GEOHASH_MAX_PRECISION {
    return None
  }
  let alphabet = chars_of(GEOHASH_ALPHABET)
  let mut lat_min = -90.0
  let mut lat_max = 90.0
  let mut lng_min = -180.0
  let mut lng_max = 180.0
  let mut split_lng = true
  for ch in chars {
    let value = index_of(alphabet, ch)
    if value < 0 {
      return None
    }
    let mut mask = 16
    while mask > 0 {
      let on = (value & mask) != 0
      if split_lng {
        let mid = (lng_min + lng_max) / 2.0
        if on {
          lng_min = mid
        } else {
          lng_max = mid
        }
      } else {
        let mid = (lat_min + lat_max) / 2.0
        if on {
          lat_min = mid
        } else {
          lat_max = mid
        }
      }
      mask = mask >> 1
      split_lng = !split_lng
    }
  }
  BoundingBox::new(lat_min, lng_min, lat_max, lng_max)
}

///|
/// The centre of a geohash cell.
pub fn geohash_decode(code : String) -> LatLng? {
  match geohash_bounds(code) {
    None => None
    Some(b) => b.center()
  }
}

///|
/// The cell immediately `dx` cells east and `dy` cells north. The result is
/// `None` when the input is not a geohash; at a pole the latitude is clamped,
/// so a northward move from the top row can repeat the same cell.
pub fn geohash_adjacent(code : String, dx : Int32, dy : Int32) -> String? {
  guard geohash_bounds(code) is Some(bounds) && bounds.center() is Some(center) else {
    return None
  }
  geohash_shift(bounds, center, trim_ascii(code).length(), dx, dy)
}

///|
fn geohash_shift(
  bounds : BoundingBox,
  center : LatLng,
  precision : Int32,
  dx : Int32,
  dy : Int32,
) -> String? {
  let lat = clamp_lat(center.lat() + bounds.height() * dy.to_double())
  let lng = center.lng() + bounds.width() * dx.to_double()
  guard LatLng::new(lat, lng) is Some(point) else { return None }
  geohash_encode(point, precision)
}

///|
/// The eight neighbouring cells, ordered south-west, south, south-east, west,
/// east, north-west, north, north-east.
pub fn geohash_neighbors(code : String) -> Array[String]? {
  guard geohash_bounds(code) is Some(bounds) && bounds.center() is Some(center) else {
    return None
  }
  let precision = trim_ascii(code).length()
  let out : Array[String] = []
  for (dx, dy) in neighbor_offsets {
    guard geohash_shift(bounds, center, precision, dx, dy) is Some(neighbor) else {
      return None
    }
    out.push(neighbor)
  }
  Some(out)
}

///|
/// The smallest precision whose cell is no larger than `meters` at the
/// equator. Returns 12 for sub-centimetre requests.
pub fn geohash_precision_for_meters(meters : Double) -> Int32? {
  if !is_finite(meters) || meters <= 0.0 {
    return None
  }
  let mut p = 1
  while p < GEOHASH_MAX_PRECISION {
    let lng_bits = p * 5 / 2 + p * 5 % 2
    let lat_bits = p * 5 / 2
    let cell_w = 360.0 / pow2(lng_bits) * 111320.0
    let cell_h = 180.0 / pow2(lat_bits) * 110574.0
    let side = if cell_w > cell_h { cell_w } else { cell_h }
    if side <= meters {
      return Some(p)
    }
    p = p + 1
  }
  Some(GEOHASH_MAX_PRECISION)
}

///|
/// The geohash keys a point inside the box can encode to at `precision`. Cells are
/// returned in ascending latitude, then ascending longitude, and the list is
/// `None` when it would exceed `max_cells` (default 1,000). The closed 180°
/// boundary includes the canonical -180° key, matching `LatLng::new`.
pub fn geohash_cover(
  box : BoundingBox,
  precision : Int32,
  max_cells~ : Int32 = 1000,
) -> Array[String]? {
  if precision < 1 || precision > GEOHASH_MAX_PRECISION || max_cells < 1 {
    return None
  }
  let bits = precision * 5
  let lng_bits = bits / 2 + bits % 2
  let lat_bits = bits / 2
  let columns = 1 << lng_bits
  let row_start = geohash_axis_index(box.south(), -90.0, 90.0, lat_bits)
  let row_end = geohash_axis_index(box.north(), -90.0, 90.0, lat_bits)
  let west = if box.west() == 180.0 { -180.0 } else { box.west() }
  let start = geohash_axis_index(west, -180.0, 180.0, lng_bits)
  let end = geohash_axis_index(box.east(), -180.0, 180.0, lng_bits)
  let segments : Array[(Int32, Int32)] = []
  if box.west() == 180.0 && box.east() == 180.0 {
    segments.push((0, 0))
  } else if west <= box.east() {
    if box.east() == 180.0 && start > 0 {
      segments.push((0, 0))
    }
    segments.push((start, end))
  } else if end >= start {
    // Coarse crossing segments overlap. Budget and emit their union once.
    segments.push((0, columns - 1))
  } else {
    segments.push((0, end))
    segments.push((start, columns - 1))
  }
  let row_count = row_end - row_start + 1
  if row_count < 1 {
    return None
  }
  let mut total = 0
  for segment in segments {
    let column_count = segment.1 - segment.0 + 1
    if column_count < 1 {
      continue
    }
    // Guard the multiplication before it can overflow a 32-bit Int.
    if row_count > max_cells || column_count > max_cells {
      return None
    }
    if row_count > (max_cells - total) / column_count {
      return None
    }
    total = total + row_count * column_count
  }
  if total == 0 || total > max_cells {
    return None
  }
  let out : Array[String] = []
  for row in row_start..<=row_end {
    for segment in segments {
      for column in segment.0..<=segment.1 {
        out.push(geohash_from_indices(row, column, lat_bits, lng_bits))
      }
    }
  }
  Some(out)
}

///|
/// `2.0 ^ n` for a small non-negative integer.
fn pow2(n : Int32) -> Double {
  let mut p = 1.0
  for _ in 0..<n {
    p = p * 2.0
  }
  p
}
