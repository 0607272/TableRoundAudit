///|
test "half-up inverse includes the lower midpoint only" {
  let bounds = rounding_bounds("1.0", raw_scale=2, display_scale=1)
  assert_eq(bounds.lower, 95L)
  assert_eq(bounds.upper, 104L)
}

///|
test "zero restricts the interval to nonnegative values" {
  let bounds = rounding_bounds("0.0", raw_scale=2, display_scale=1)
  assert_eq(bounds.lower, 0L)
  assert_eq(bounds.upper, 4L)
}

///|
test "matching scales preserve the literal amount" {
  let bounds = rounding_bounds("01.24", raw_scale=2, display_scale=2)
  assert_eq(bounds.lower, 124L)
  assert_eq(bounds.upper, 124L)
}

///|
test "invalid decimals, precision and numeric overflow are rejected" {
  for
    value in ["-1.0", "1e2", ".", "", "1.", "1.000", "100000000000000000000.0"] {
    try rounding_bounds(value, raw_scale=2, display_scale=1) catch {
      InvalidInput(_) => ()
    } noraise {
      _ => fail("accepted invalid decimal")
    }
  }
  try rounding_bounds("1.0", raw_scale=0, display_scale=1) catch {
    InvalidInput(_) => ()
  } noraise {
    _ => fail("accepted invalid scale")
  }
}

///|
test "the largest accepted scaled decimal has an exact inverse interval" {
  let bounds = rounding_bounds("10000", raw_scale=9, display_scale=0)
  assert_eq(bounds.lower, 9_999_500_000_000L)
  assert_eq(bounds.upper, 10_000_499_999_999L)
  try rounding_bounds("10001", raw_scale=9, display_scale=0) catch {
    InvalidInput(message) => assert_true(message.contains("magnitude"))
  } noraise {
    _ => fail("accepted a value beyond the scaled limit")
  }
}
