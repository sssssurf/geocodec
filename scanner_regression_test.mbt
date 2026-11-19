///|
test "scanner preserves valid geo URI parameter punctuation" {
  for
    source in [
      "geo:1,2;tag=release.", "geo:1,2;tag=alert!", "geo:1,2;tag=(room)", "geo:1,2;tag=[A]",
      "geo:1,2;tag=name'",
    ] {
    let found = @geocodec.parse_codes(source)
    assert_eq(found.length(), 1)
    assert_eq(found[0].raw, source)
    assert_eq(found[0].to_geouri(), source)
  }
}

///|
test "scanner respects zero and negative result budgets" {
  for limit in [0, -1, -2147483648] {
    assert_eq(
      @geocodec.parse_codes("IO91WM wx4g0b", max_results=limit).length(),
      0,
    )
  }
}

///|
test "scanner removes balanced prose wrappers without deleting URI value syntax" {
  for
    (wrapped, source) in [
      ("(geo:1,2;tag=(room)).", "geo:1,2;tag=(room)"),
      ("[\"geo:1,2;tag=[A]\"],", "geo:1,2;tag=[A]"),
      ("'geo:1,2;tag=name''", "geo:1,2;tag=name'"),
      ("((IO91WM)),", "IO91WM"),
    ] {
    let found = @geocodec.parse_codes(wrapped)
    assert_eq(found.length(), 1)
    assert_eq(found[0].raw, source)
  }
}

///|
test "scanner keeps URI metadata distinctions and result order across whitespace" {
  let found = @geocodec.parse_codes(
    "geo:1,2;tag=x.\tgeo:1,2;tag=x\r\ngeo:1,2;tag=x. IO91WM",
    max_results=3,
  )
  assert_eq(found.length(), 3)
  assert_eq(found[0].raw, "geo:1,2;tag=x.")
  assert_eq(found[1].raw, "geo:1,2;tag=x")
  assert_eq(found[2].raw, "IO91WM")
}
