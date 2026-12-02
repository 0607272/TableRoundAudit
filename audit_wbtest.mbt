///|
fn example_table(
  row_totals : Array[String],
  column_totals : Array[String],
) -> Table {
  {
    row_names: ["North", "South"],
    column_names: ["A", "B"],
    cells: [["1.0", "1.0"], ["1.0", "1.0"]],
    row_totals,
    column_totals,
    grand_total: None,
  }
}

///|
test "the conflicting demonstration has a positive cut gap" {
  let table = example_table(["2.1", "1.9"], ["2.1", "1.9"])
  match audit(table, raw_scale=2, display_scale=1) {
    Conflict(cut) => {
      assert_true(cut.required_inflow > cut.available_outflow)
      assert_true(cut.rows.length() > 0 || cut.columns.length() > 0)
    }
    Feasible(_) => fail("row and column margins cannot be satisfied together")
  }
}

///|
test "the feasible demonstration returns a witness for every margin" {
  let table = example_table(["2.1", "2.0"], ["2.1", "2.0"])
  match audit(table, raw_scale=2, display_scale=1) {
    Conflict(_) => fail("expected a feasible table")
    Feasible(values) => {
      for row in values {
        for value in row {
          assert_true(value >= 95L && value <= 104L)
        }
      }
      assert_eq((values[0][0] + values[0][1] + 5L) / 10L, 21L)
      assert_eq((values[1][0] + values[1][1] + 5L) / 10L, 20L)
      assert_eq((values[0][0] + values[1][0] + 5L) / 10L, 21L)
      assert_eq((values[0][1] + values[1][1] + 5L) / 10L, 20L)
    }
  }
}

///|
test "2x2 audit agrees with an independent enumeration for all nearby margins" {
  let possible : Set[(Int, Int, Int, Int)] = Set([])
  for a in 95..<105 {
    for b in 95..<105 {
      for c in 95..<105 {
        for d in 95..<105 {
          possible.add(
            (
              (a + b + 5) / 10,
              (c + d + 5) / 10,
              (a + c + 5) / 10,
              (b + d + 5) / 10,
            ),
          )
        }
      }
    }
  }
  let totals = ["1.9", "2.0", "2.1"]
  for r1 in 0..<3 {
    for r2 in 0..<3 {
      for c1 in 0..<3 {
        for c2 in 0..<3 {
          let table = example_table([totals[r1], totals[r2]], [
            totals[c1],
            totals[c2],
          ])
          let outcome = audit(table, raw_scale=2, display_scale=1)
          assert_eq(
            outcome is Feasible(_),
            possible.contains((r1 + 19, r2 + 19, c1 + 19, c2 + 19)),
          )
        }
      }
    }
  }
}

///|
test "audit identifies the location of an invalid cell" {
  let table = example_table(["2.1", "2.0"], ["2.1", "2.0"])
  table.cells[1][0] = "-"
  try audit(table, raw_scale=2, display_scale=1) catch {
    InvalidInput(message) =>
      assert_true(message.contains("South") && message.contains("A"))
  } noraise {
    _ => fail("accepted an invalid numeric cell")
  }
}

///|
test "the grand total constrains the same assignment as the other margins" {
  let base = example_table(["2.1", "2.0"], ["2.1", "2.0"])
  let feasible = { ..base, grand_total: Some("4.1"), }
  let impossible = { ..base, grand_total: Some("4.2"), }
  assert_true(audit(feasible, raw_scale=2, display_scale=1) is Feasible(_))
  assert_true(audit(impossible, raw_scale=2, display_scale=1) is Conflict(_))
}

///|
test "library rejects column names duplicated after trimming" {
  let base = example_table(["2.1", "2.0"], ["2.1", "2.0"])
  let table = { ..base, column_names: ["A", " A "], }
  try audit(table, raw_scale=2, display_scale=1) catch {
    InvalidInput(message) => assert_true(message.contains("column"))
  } noraise {
    _ => fail("ambiguous column labels were accepted")
  }
}
