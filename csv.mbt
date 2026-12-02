///|
priv enum CsvField {
  AtStart
  Unquoted
  Quoted
  AfterQuote
}

///|
fn csv_records(input : String) -> Array[Array[String]] raise AuditError {
  if input.length() > 1_048_576 {
    raise InvalidInput("CSV exceeds 1,048,576 UTF-16 code units")
  }
  let records : Array[Array[String]] = []
  let field = StringBuilder()
  let mut record : Array[String] = []
  let mut state = AtStart
  let mut first = true
  let mut skip_lf = false
  for ch in input {
    if first {
      first = false
      if ch == '\u{FEFF}' {
        continue
      }
    }
    if skip_lf {
      skip_lf = false
      if ch == '\n' {
        continue
      }
    }
    if state is Quoted {
      if ch == '"' {
        state = AfterQuote
      } else {
        field.write_char(ch)
      }
      continue
    }
    match ch {
      '"' =>
        match state {
          AtStart => state = Quoted
          AfterQuote => {
            field.write_char('"')
            state = Quoted
          }
          _ =>
            raise InvalidInput(
              "unexpected quote in CSV record \{records.length() + 1}",
            )
        }
      ',' | '\r' | '\n' => {
        if ch != ',' && state is AtStart && record.is_empty() {
          skip_lf = ch == '\r'
          continue
        }
        record.push(field.to_string())
        field.reset()
        state = AtStart
        if ch != ',' {
          records.push(record)
          record = []
          skip_lf = ch == '\r'
        }
        if records.length() > max_axis + 2 || record.length() >= max_axis + 2 {
          raise InvalidInput("CSV exceeds the 64 data row or column limit")
        }
      }
      _ => {
        if state is AfterQuote {
          raise InvalidInput(
            "expected comma or newline after quote in CSV record \{records.length() + 1}",
          )
        }
        field.write_char(ch)
        state = Unquoted
      }
    }
  }
  if state is Quoted {
    raise InvalidInput(
      "unterminated quote in CSV record \{records.length() + 1}",
    )
  }
  if !(state is AtStart) || !record.is_empty() {
    record.push(field.to_string())
    records.push(record)
  }
  records
}

///|
fn is_total(label : String) -> Bool {
  label.to_lower() == "total" || label == "合计"
}

///|
pub fn parse_csv(input : String) -> Table raise AuditError {
  let records = csv_records(input)
  if records.length() < 3 || records.length() > max_axis + 2 {
    raise InvalidInput("expected a header, 1 to 64 data rows, and a total row")
  }
  let width = records[0].length()
  if width < 3 || width > max_axis + 2 {
    raise InvalidInput(
      "expected a row label, 1 to 64 data columns, and a total column",
    )
  }
  for index in 1..<records.length() {
    if records[index].length() != width {
      let actual = records[index].length()
      raise InvalidInput(
        "CSV record \{index + 1}: expected \{width} fields, found \{actual}",
      )
    }
  }
  let last_column = width - 1
  let last_row = records.length() - 1
  let header = records[0]
  let totals = records[last_row]
  if !is_total(header[last_column].trim().to_owned()) ||
    !is_total(totals[0].trim().to_owned()) {
    raise InvalidInput("last row and column must be labeled Total or 合计")
  }
  let extract_values = (record : Array[String]) => {
    Array::makei(width - 2, column => record[column + 1].trim().to_owned())
  }
  let grand = totals[last_column].trim().to_owned()
  {
    row_names: Array::makei(last_row - 1, row => {
      records[row + 1][0].trim().to_owned()
    }),
    column_names: extract_values(header),
    cells: Array::makei(last_row - 1, row => extract_values(records[row + 1])),
    row_totals: Array::makei(last_row - 1, row => {
      records[row + 1][last_column].trim().to_owned()
    }),
    column_totals: extract_values(totals),
    grand_total: if grand.is_empty() {
      None
    } else {
      Some(grand)
    },
  }
}
