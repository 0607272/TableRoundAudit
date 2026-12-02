///|
test "CSV handles escaped quoted labels, UTF-8 BOM, CRLF and a missing trailing newline" {
  let table = parse_csv(
    "\u{FEFF}Area,\"A,\"\"quoted\"\"\",B,Total\r\n\"North\nZone\",1.0,1.0,2.1\r\nTotal,1.0,1.0,2.1",
  )
  assert_eq(table.column_names[0], "A,\"quoted\"")
  assert_eq(table.row_names[0], "North\nZone")
  assert_eq(table.cells[0][0], "1.0")
  assert_eq(table.row_totals[0], "2.1")
  assert_eq(table.column_totals[1], "1.0")
  assert_true(table.grand_total is Some("2.1"))
}

///|
test "CSV accepts Chinese total labels and an empty grand total" {
  let table = parse_csv("地区,甲,合计\n华东,0,0\n合计,0,\n")
  assert_eq(table.row_names[0], "华东")
  assert_true(table.grand_total is None)
}

///|
test "CSV rejects truncated records, invalid quoting and missing totals" {
  for
    content in [
      "Area,A,Total\nNorth,1\nTotal,1,", "Area,A,Total\n\"North,1,1\nTotal,1,", "Area,A,Total\n\"North\"x,1,1\nTotal,1,",
      "Area,A,Total\nNor\"th,1,1\nTotal,1,", "Area,A,Total\nNorth,1,1\nSouth,1,1",
    ] {
    try parse_csv(content) catch {
      InvalidInput(_) => ()
    } noraise {
      _ => fail("accepted malformed CSV")
    }
  }
}

///|
test "CSV tolerates blank physical records from spreadsheet exports" {
  let content = "\r\nArea,A,Total\r\n\r\nNorth,1,1\r\nTotal,1,\r\n\r\n"
  assert_eq(parse_csv(content).row_names, ["North"])
}

///|
test "CSV recognizes capitalization variants of the total marker" {
  let table = parse_csv("Region,A,TOTAL\nNorth,1,1\ntotal,1,")
  assert_eq(table.row_totals, ["1"])
}

///|
test "ragged CSV reports the observed and expected field counts" {
  try parse_csv("Region,A,B,Total\nNorth,1,2\nTotal,1,2,") catch {
    InvalidInput(message) => {
      assert_true(message.contains("record 2"))
      assert_true(message.contains("found 3"))
      assert_true(message.contains("expected 4"))
    }
  } noraise {
    _ => fail("accepted truncated record")
  }
}
