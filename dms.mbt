// Degrees/minutes/seconds parsing and formatting. The parser is deliberately
// strict: a value with minutes or seconds outside their range is rejected
// instead of being silently normalised, because a coordinate with a typo is
// worse than an error.

///|
/// Parse one angle written as decimal degrees or as degrees/minutes/seconds.
///
/// Accepted forms include `51.5`, `-51.5`, `51 30 26.5 N`, `51°30'26.5"N`,
/// `51d30m26.5sN`, `51:30:26.5N` and a leading sign in place of a hemisphere.
/// `is_lat` selects the latitude range and the accepted hemisphere letters.
/// A decimal fraction belongs to the last numeric component only.
pub fn parse_dms(input : String, is_lat : Bool) -> Double? {
  let source = trim_ascii(input)
  let s = ascii_upper(source)
  let chars = chars_of(s)
  let mut end = chars.length()
  if end == 0 {
    return None
  }
  let mut sign = 1.0
  let last = chars[end - 1]
  // Preserve the conventional lowercase seconds unit in a d/m/s chain before
  // case-folding directions. "51d30m26.5s" is not a south coordinate.
  let original = chars_of(source)
  let seconds_unit = original[end - 1] == 's' &&
    (s.contains("D") || s.contains("M"))
  let hemisphere = !seconds_unit &&
    (last == 'N' || last == 'S' || last == 'E' || last == 'W')
  if hemisphere {
    if is_lat && (last == 'E' || last == 'W') {
      return None
    }
    if !is_lat && (last == 'N' || last == 'S') {
      return None
    }
    if last == 'S' || last == 'W' {
      sign = -1.0
    }
    end = end - 1
  }
  let mut start = 0
  while start < end && is_space_char(chars[start]) {
    start = start + 1
  }
  if start < end && (chars[start] == '-' || chars[start] == '+') {
    // A leading sign is an alternative to a hemisphere, not a second sign
    // multiplier. In particular "-51S" must never silently become north.
    if hemisphere {
      return None
    }
    if chars[start] == '-' {
      sign = -sign
    }
    start = start + 1
  }
  if !dms_units_in_order(chars, start, end) {
    return None
  }
  let tokens = number_tokens(chars, start, end)
  if tokens.length() == 0 || tokens.length() > 3 {
    return None
  }
  let values : Array[Double] = []
  for i, token in tokens {
    if i + 1 < tokens.length() && token.contains(".") {
      return None
    }
    guard parse_decimal(token) is Some(value) else { return None }
    values.push(value)
  }
  let deg = values[0]
  let min = if values.length() > 1 { values[1] } else { 0.0 }
  let sec = if values.length() > 2 { values[2] } else { 0.0 }
  if min >= 60.0 || sec >= 60.0 {
    return None
  }
  let limit = if is_lat { 90.0 } else { 180.0 }
  if deg > limit {
    return None
  }
  if deg == limit {
    // Check the spelling when the conversion rounded onto the axis limit.
    let degree_parts = split_text(tokens[0], '.')
    if degree_parts.length() == 2 &&
      parse_decimal(degree_parts[0]) == Some(limit) &&
      has_nonzero_decimal_digit(degree_parts[1]) {
      return None
    }
    for i in 1..<tokens.length() {
      if has_nonzero_decimal_digit(tokens[i]) {
        return None
      }
    }
  }
  let value = deg + min / 60.0 + sec / 3600.0
  if value > limit {
    None
  } else {
    Some(sign * value)
  }
}

///|
fn is_space_char(c : Char) -> Bool {
  c == ' ' || c == '\t'
}

///|
/// The numeric fields are positional degrees, minutes, seconds. Explicit
/// units must agree with that order and attach once to the preceding field;
/// they are not arbitrary separators that can relabel minutes as degrees.
fn dms_units_in_order(chars : Array[Char], start : Int32, end : Int32) -> Bool {
  let mut fields = 0
  let mut in_number = false
  let mut has_unit = false
  for i = start; i < end; i = i + 1 {
    let c = chars[i]
    if is_number_char(c) {
      if !in_number {
        fields = fields + 1
        has_unit = false
      }
      in_number = true
      continue
    }
    in_number = false
    let unit = if c == 'D' || c.to_int() == 0x00B0 {
      0
    } else if c == 'M' || c == '\'' || c.to_int() == 0x2032 {
      1
    } else if c == 'S' || c == '"' || c.to_int() == 0x2033 {
      2
    } else {
      -1
    }
    if unit >= 0 {
      if has_unit || fields == 0 || unit != fields - 1 {
        return false
      }
      has_unit = true
    } else if !is_separator(c) {
      return false
    }
  }
  true
}

///|
/// Preserve each numeric spelling for fraction and range checks.
fn number_tokens(
  chars : Array[Char],
  start : Int32,
  end : Int32,
) -> Array[String] {
  let out : Array[String] = []
  let mut token : Array[Char] = []
  let mut i = start
  while i < end {
    let c = chars[i]
    if is_number_char(c) {
      token.push(c)
    } else if is_separator(c) {
      if token.length() > 0 {
        out.push(string_of(token))
        token = []
      }
    } else {
      // An unknown character means the whole spelling is malformed.
      return []
    }
    i = i + 1
  }
  if token.length() > 0 {
    out.push(string_of(token))
  }
  out
}

///|
fn is_number_char(c : Char) -> Bool {
  (c >= '0' && c <= '9') || c == '.'
}

///|
/// Characters that may separate the degree, minute and second fields. The
/// degree symbols are the Unicode ones as well as the ASCII spellings `d`,
/// `m` and `s`.
fn is_separator(c : Char) -> Bool {
  c == ' ' ||
  c == '\t' ||
  c == ',' ||
  c == ':' ||
  c == '\'' ||
  c == '"' ||
  c == 'D' ||
  c == 'M' ||
  c == 'S' ||
  c.to_int() == 0x00B0 ||
  c.to_int() == 0x2032 ||
  c.to_int() == 0x2033
}

///|
/// Format an angle as `D°M′S″H` with two decimal places on the seconds.
pub fn format_dms(value : Double, is_lat : Bool) -> String {
  if !is_finite(value) {
    return "--"
  }
  let limit = if is_lat { 90.0 } else { 180.0 }
  let total = value.abs()
  if total > limit {
    return "--"
  }
  let d0 = total.floor()
  let rem = (total - d0) * 60.0
  let m0 = rem.floor()
  let mut sec = round_to((rem - m0) * 60.0, 2)
  let mut min = m0.to_int()
  let mut deg = d0.to_int()
  if sec >= 60.0 {
    sec = sec - 60.0
    min = min + 1
  }
  if min >= 60 {
    min = min - 60
    deg = deg + 1
  }
  let sec_text = format_fixed(sec, 2)
  let sec_padded = if sec_text.length() < 5 {
    "0".repeat(5 - sec_text.length()) + sec_text
  } else {
    sec_text
  }
  let min_text = if min < 10 { "0" + min.to_string() } else { min.to_string() }
  let suffix = hemisphere_suffix(value, is_lat)
  deg.to_string() +
  DEGREE +
  min_text +
  PRIME +
  sec_padded +
  DOUBLE_PRIME +
  suffix
}
