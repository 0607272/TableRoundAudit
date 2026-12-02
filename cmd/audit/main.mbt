///|
let usage : String = "Usage: moon run --target js cmd/audit -- FILE|- --raw-scale N --display-scale N"

///|
extern "js" fn read_csv(path : String) -> FixedArray[String] =
  #| function(path) {
  #|   try {
  #|     const fs = process.getBuiltinModule("node:fs");
  #|     const fromStdin = path === "-";
  #|     const fd = fromStdin ? 0 : fs.openSync(path, "r");
  #|     try {
  #|       if (!fromStdin && !fs.fstatSync(fd).isFile()) return ["expected a regular CSV file", ""];
  #|       const buffer = Buffer.alloc(1048577);
  #|       let length = 0;
  #|       while (length < buffer.length) {
  #|         const count = fs.readSync(fd, buffer, length, buffer.length - length, null);
  #|         if (count === 0) break;
  #|         length += count;
  #|       }
  #|       if (length === buffer.length) return ["CSV exceeds 1 MiB", ""];
  #|       return ["", new TextDecoder("utf-8", { fatal: true }).decode(buffer.subarray(0, length))];
  #|     } finally {
  #|       if (!fromStdin) fs.closeSync(fd);
  #|     }
  #|   } catch (error) {
  #|     return [String(error.message), ""];
  #|   }
  #| }

///|
extern "js" fn set_exit_code(code : Int) -> Unit =
  #| code => { process.exitCode = code; }

///|
fn print_json(report : Json) -> Unit {
  println(report.stringify(indent=2))
}

///|
fn invalid_input(message : String) -> Unit {
  print_json(
    Json::object({
      "status": Json::string("invalid_input"),
      "message": Json::string(message),
    }),
  )
  set_exit_code(2)
}

///|
fn parse_scale(value : String) -> Int {
  for ch in value {
    if ch >= '0' && ch <= '9' && value.length() == 1 {
      return ch.to_int() - '0'.to_int()
    }
  }
  -1
}

///|
fn format_ticks(ticks : Int64, scale : Int) -> String {
  let value = ticks.to_string()
  if scale == 0 {
    return value
  }
  let digits = if value.length() <= scale {
    "0".repeat(scale + 1 - value.length()) + value
  } else {
    value
  }
  let point = digits.length() - scale
  "\{digits[:point]}.\{digits[point:]}"
}

///|
fn run_audit(
  path : String,
  raw_text : String,
  display_text : String,
) -> Unit raise @roundaudit.AuditError {
  let raw_scale = parse_scale(raw_text)
  let display_scale = parse_scale(display_text)
  if display_scale < 0 || raw_scale < display_scale {
    invalid_input(
      "expected integer scales satisfying 0 <= display scale <= raw scale <= 9",
    )
    return
  }
  let source = read_csv(path)
  if !source[0].is_empty() {
    invalid_input(source[0])
    return
  }
  let table = @roundaudit.parse_csv(source[1])
  let report : Map[String, Json] = {
    "raw_scale": @json.to_json(raw_scale),
    "display_scale": @json.to_json(display_scale),
    "row_labels": @json.to_json(table.row_names),
    "column_labels": @json.to_json(table.column_names),
  }
  match @roundaudit.audit(table, raw_scale~, display_scale~) {
    Feasible(values) => {
      report["status"] = Json::string("feasible")
      report["witness"] = @json.to_json(
        values.map(row => row.map(value => format_ticks(value, raw_scale))),
      )
    }
    Conflict(cut) => {
      report["status"] = Json::string("conflict")
      report["cut"] = Json::object({
        "rows": @json.to_json(cut.rows),
        "columns": @json.to_json(cut.columns),
        "includes_source": Json::boolean(cut.includes_source),
        "includes_sink": Json::boolean(cut.includes_sink),
        "required_inflow": Json::string(
          format_ticks(cut.required_inflow, raw_scale),
        ),
        "available_outflow": Json::string(
          format_ticks(cut.available_outflow, raw_scale),
        ),
        "gap": Json::string(
          format_ticks(cut.required_inflow - cut.available_outflow, raw_scale),
        ),
      })
      set_exit_code(1)
    }
  }
  print_json(Json::object(report))
}

///|
fn main {
  match @env.args() {
    [_, _, "--help"] => println(usage)
    [_, _, path, "--raw-scale", raw, "--display-scale", display]
    | [_, _, path, "--display-scale", display, "--raw-scale", raw] =>
      run_audit(path, raw, display) catch {
        @roundaudit.InvalidInput(message) => invalid_input(message)
      }
    _ => invalid_input(usage)
  }
}
