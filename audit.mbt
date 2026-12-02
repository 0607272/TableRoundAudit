///|
pub(all) struct Table {
  row_names : Array[String]
  column_names : Array[String]
  cells : Array[Array[String]]
  row_totals : Array[String]
  column_totals : Array[String]
  grand_total : String?
}

///|
pub(all) struct Cut {
  rows : Array[String]
  columns : Array[String]
  includes_source : Bool
  includes_sink : Bool
  required_inflow : Int64
  available_outflow : Int64
}

///|
pub(all) enum AuditResult {
  Feasible(Array[Array[Int64]])
  Conflict(Cut)
}

///|
let max_axis : Int = 64

///|
fn check_names(names : Array[String], axis : String) -> Unit raise AuditError {
  let seen : Set[String] = Set([])
  for name in names {
    let normalized = name.trim().to_owned()
    if normalized.is_empty() || seen.contains(normalized) {
      raise InvalidInput("\{axis} labels must be nonempty and unique: \{name}")
    }
    seen.add(normalized)
  }
}

///|
fn bounds_at(
  value : String,
  raw_scale : Int,
  display_scale : Int,
  location : String,
) -> Bounds raise AuditError {
  rounding_bounds(value, raw_scale~, display_scale~) catch {
    InvalidInput(message) => raise InvalidInput("\{location}: \{message}")
  }
}

///|
pub fn audit(
  table : Table,
  raw_scale~ : Int,
  display_scale~ : Int,
) -> AuditResult raise AuditError {
  let rows = table.row_names.length()
  let columns = table.column_names.length()
  if rows < 1 || columns < 1 || rows > max_axis || columns > max_axis {
    raise InvalidInput("expected between 1 and 64 data rows and columns")
  }
  if table.cells.length() != rows ||
    table.row_totals.length() != rows ||
    table.column_totals.length() != columns {
    raise InvalidInput("table shape and margin counts do not agree")
  }
  check_names(table.row_names, "row")
  check_names(table.column_names, "column")
  let source = 0
  let sink = 1
  let row_start = 2
  let column_start = row_start + rows
  let flow = Circulation::new(column_start + columns)
  let cell_lower = Array::makei(rows, _ => Array::make(columns, 0L))
  let mut total_upper = 0L
  for row in 0..<rows {
    let name = table.row_names[row]
    let row_values = table.cells[row]
    if row_values.length() != columns {
      raise InvalidInput("row \{name} has the wrong number of cells")
    }
    let margin = bounds_at(
      table.row_totals[row],
      raw_scale,
      display_scale,
      "row total \{name}",
    )
    flow.add(source, row_start + row, margin)
    total_upper += margin.upper
    for column in 0..<columns {
      let column_name = table.column_names[column]
      let cell = bounds_at(
        row_values[column],
        raw_scale,
        display_scale,
        "cell \{name} / \{column_name}",
      )
      flow.add(row_start + row, column_start + column, cell)
      cell_lower[row][column] = cell.lower
    }
  }
  for column in 0..<columns {
    let name = table.column_names[column]
    let margin = bounds_at(
      table.column_totals[column],
      raw_scale,
      display_scale,
      "column total \{name}",
    )
    flow.add(column_start + column, sink, margin)
  }
  // The return edge carries the common table sum.
  let total = match table.grand_total {
    None => { lower: 0L, upper: total_upper, }
    Some(value) => bounds_at(value, raw_scale, display_scale, "grand total")
  }
  flow.add(sink, source, total)
  match flow.solve() {
    None =>
      Feasible(
        Array::makei(rows, row => {
          Array::makei(columns, column => {
            cell_lower[row][column] +
            flow.residual[column_start + column][row_start + row]
          })
        }),
      )
    Some(reachable) => {
      let cut_rows = []
      let cut_columns = []
      for row in 0..<rows {
        if reachable[row_start + row] != -1 {
          cut_rows.push(table.row_names[row])
        }
      }
      for column in 0..<columns {
        if reachable[column_start + column] != -1 {
          cut_columns.push(table.column_names[column])
        }
      }
      let (required_inflow, available_outflow) = flow.cut_bounds(reachable)
      Conflict({
        rows: cut_rows,
        columns: cut_columns,
        includes_source: reachable[source] != -1,
        includes_sink: reachable[sink] != -1,
        required_inflow,
        available_outflow,
      })
    }
  }
}
