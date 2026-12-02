///|
pub suberror AuditError {
  InvalidInput(String)
}

///|
pub(all) struct Bounds {
  lower : Int64
  upper : Int64
}

///|
let max_ticks : Int64 = 10_000_000_000_000L

///|
fn power_of_ten(scale : Int) -> Int64 {
  let mut value = 1L
  for _ in 0..<scale {
    value = value * 10L
  }
  value
}

///|
fn parse_decimal(value : String, scale : Int) -> Int64 raise AuditError {
  let mut integer_digits = 0
  let mut fractional_digits = 0
  let mut has_point = false
  let mut units = 0L
  for ch in value {
    if ch == '.' && !has_point && integer_digits > 0 {
      has_point = true
    } else if ch >= '0' && ch <= '9' {
      if units > max_ticks / 10L {
        raise InvalidInput("numeric magnitude exceeds the supported limit")
      }
      units = units * 10L + (ch.to_int() - '0'.to_int()).to_int64()
      if has_point {
        fractional_digits += 1
      } else {
        integer_digits += 1
      }
    } else {
      raise InvalidInput("expected a nonnegative decimal")
    }
  }
  if integer_digits == 0 || (has_point && fractional_digits == 0) {
    raise InvalidInput("expected a nonnegative decimal")
  }
  if fractional_digits > scale {
    raise InvalidInput("decimal has more digits than the display scale")
  }
  let padding = power_of_ten(scale - fractional_digits)
  if units > max_ticks / padding {
    raise InvalidInput("numeric magnitude exceeds the supported limit")
  }
  units * padding
}

///|
pub fn rounding_bounds(
  value : String,
  raw_scale~ : Int,
  display_scale~ : Int,
) -> Bounds raise AuditError {
  if display_scale < 0 || raw_scale < display_scale || raw_scale > 9 {
    raise InvalidInput("expected 0 <= display scale <= raw scale <= 9")
  }
  let quantum = power_of_ten(raw_scale - display_scale)
  let displayed = parse_decimal(value, display_scale)
  if displayed > max_ticks / quantum {
    raise InvalidInput("numeric magnitude exceeds the supported limit")
  }
  let center = displayed * quantum
  if quantum == 1L {
    { lower: center, upper: center, }
  } else {
    let half = quantum / 2L
    {
      lower: if center < half {
        0L
      } else {
        center - half
      },
      upper: center + half - 1L,
    }
  }
}
