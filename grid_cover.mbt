///|
/// Why a bounded grid query could not return its complete list.
#derive(Eq, Debug)
pub(all) enum GridCoverError {
  UnsupportedGrid
  InvalidPrecision
  InvalidCellBudget
  CellBudgetExceeded
}

///|
/// Enumerate the distinct keys to which points in a closed WGS84 rectangle
/// encode. Use the chosen grid's precision (Geohash and Maidenhead characters,
/// or significant Plus Code digits). The order is south to north, and within
/// each row from the canonical -180° side eastward.
///
/// Both box endpoints participate, using the encoder's assignment on grid
/// lines. A box ending at +180° also includes the canonical -180° key. The
/// budget counts distinct keys and is checked before any key is emitted.
pub fn cell_cover(
  box : BoundingBox,
  format : LocationFormat,
  precision : Int32,
  max_cells~ : Int32 = 1000,
) -> Result[Array[String], GridCoverError] {
  if max_cells < 1 {
    return Err(InvalidCellBudget)
  }
  match format {
    GeoHash => geohash_cover_cells(box, precision, max_cells)
    PlusCode => pluscode_cover_cells(box, precision, max_cells)
    Maidenhead => maidenhead_cover_cells(box, precision, max_cells)
    _ => Err(UnsupportedGrid)
  }
}

///|
/// Enumerate on a regular, zero-based grid. Axis functions use the same
/// quantizers as their point encoders. Longitude segments are ordered and
/// disjoint even when both sides of a wide crossing hit the same coarse cell.
fn collect_grid_cover(
  box : BoundingBox,
  columns : Int64,
  row_at : (Double) -> Int64,
  column_at : (Double) -> Int64,
  key_at : (Int64, Int64) -> String,
  max_cells : Int32,
) -> Result[Array[String], GridCoverError] {
  let first_row = row_at(box.south())
  let last_row = row_at(box.north())
  let rows = last_row - first_row + 1L
  let last_column = columns - 1L
  let west = if box.west() == 180.0 { -180.0 } else { box.west() }
  let east = box.east()
  let start = column_at(west)
  let end = if east == 180.0 { last_column } else { column_at(east) }
  let segments : Array[(Int64, Int64)] = if box.west() == 180.0 && east == 180.0 {
    [(0L, 0L)]
  } else if west <= east {
    if east == 180.0 && start > 0L {
      [(0L, 0L), (start, end)]
    } else {
      [(start, end)]
    }
  } else if end + 1L >= start {
    [(0L, last_column)]
  } else {
    [(0L, end), (start, last_column)]
  }
  let mut remaining = max_cells.to_int64()
  for (first, last) in segments {
    let count = last - first + 1L
    // A full 15-digit Plus Code grid has more cells than Int64 can hold.
    // Divide first, before allocating keys or multiplying the dimensions.
    if rows > remaining / count {
      return Err(CellBudgetExceeded)
    }
    remaining -= rows * count
  }
  let out : Array[String] = []
  for row = first_row; row <= last_row; row = row + 1L {
    for (first, last) in segments {
      for column = first; column <= last; column = column + 1L {
        out.push(key_at(row, column))
      }
    }
  }
  Ok(out)
}
