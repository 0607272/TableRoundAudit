///|
test "rectangular zero-heavy table with grand totals agrees with enumeration" {
  // Displayed zero at scale 0 represents raw tenths 0 through 4.
  let feasible : Set[(Int, Int, Int, Int, Int, Int)] = Set([])
  for a in 0..<5 {
    for b in 0..<5 {
      for c in 0..<5 {
        for d in 0..<5 {
          for e in 0..<5 {
            for f in 0..<5 {
              feasible.add(
                (
                  (a + b + c + 5) / 10,
                  (d + e + f + 5) / 10,
                  (a + d + 5) / 10,
                  (b + e + 5) / 10,
                  (c + f + 5) / 10,
                  (a + b + c + d + e + f + 5) / 10,
                ),
              )
            }
          }
        }
      }
    }
  }
  for mask in 0..<32 {
    let r0 = mask & 1
    let r1 = (mask >> 1) & 1
    let c0 = (mask >> 2) & 1
    let c1 = (mask >> 3) & 1
    let c2 = (mask >> 4) & 1
    for grand in 0..<4 {
      let table : Table = {
        row_names: ["R1", "R2"],
        column_names: ["A", "B", "C"],
        cells: [["0", "0", "0"], ["0", "0", "0"]],
        row_totals: [r0.to_string(), r1.to_string()],
        column_totals: [c0.to_string(), c1.to_string(), c2.to_string()],
        grand_total: Some(grand.to_string()),
      }
      let expected = feasible.contains((r0, r1, c0, c1, c2, grand))
      match audit(table, raw_scale=1, display_scale=0) {
        Feasible(_) => assert_true(expected)
        Conflict(cut) => {
          assert_false(expected)
          assert_true(cut.required_inflow > cut.available_outflow)
        }
      }
    }
  }
}
