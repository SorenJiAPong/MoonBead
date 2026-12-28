///|
/// Export a pattern as JSON: metadata, the used palette, every cell with
/// its coordinates and color code, and per-code bead counts.
/// Empty cells are exported with code "" so coordinates stay complete.
pub fn export_json(pattern : Pattern, palette : Array[BeadColor]) -> String {
  let mut s = "{\n"
  s += "  \"width\": " +
    pattern.width.to_string() +
    ", \"height\": " +
    pattern.height.to_string() +
    ",\n"
  s += "  \"total_beads\": " + total_beads(pattern).to_string() + ",\n"
  s += "  \"palette\": ["
  let counts = bead_counts(pattern, palette)
  for i, c in counts {
    if i > 0 {
      s += ", "
    }
    s += "{\"code\": \"" +
      c.code +
      "\", \"count\": " +
      c.count.to_string() +
      "}"
  }
  s += "],\n  \"cells\": ["
  let mut first = true
  for gy in 0..<pattern.height {
    for gx in 0..<pattern.width {
      let cell = pattern.cells[gy * pattern.width + gx]
      let code = if cell >= 0 && cell < palette.length() {
        palette[cell].code
      } else {
        ""
      }
      if !first {
        s += ", "
      }
      first = false
      s += "{\"x\": " +
        (gx + 1).to_string() +
        ", \"y\": " +
        (gy + 1).to_string() +
        ", \"code\": \"" +
        code +
        "\"}"
    }
  }
  s += "]\n}\n"
  s
}

///|
/// Export a human-readable text chart that can be followed cell by cell:
/// column coordinates on top, row coordinates on the left, a "|" separator
/// every 10 columns and a dashed separator line every 10 rows, matching
/// the red guide lines crafters use on printed charts.
/// Empty cells are shown as "..".
pub fn export_text(pattern : Pattern, palette : Array[BeadColor]) -> String {
  let mut s = ""
  // Column header (1-based, padded to code width).
  s += "     "
  for gx in 0..<pattern.width {
    if gx > 0 && gx % 10 == 0 {
      s += "| "
    }
    s += pad_code((gx + 1).to_string()) + " "
  }
  s += "\n"
  for gy in 0..<pattern.height {
    if gy > 0 && gy % 10 == 0 {
      s += "     "
      for gx in 0..<pattern.width {
        if gx > 0 && gx % 10 == 0 {
          s += "+-"
        }
        s += "---"
      }
      s += "\n"
    }
    s += pad_row(gy + 1) + " "
    for gx in 0..<pattern.width {
      if gx > 0 && gx % 10 == 0 {
        s += "| "
      }
      let cell = pattern.cells[gy * pattern.width + gx]
      let code = if cell >= 0 && cell < palette.length() {
        palette[cell].code
      } else {
        ".."
      }
      s += pad_code(code) + " "
    }
    s += "\n"
  }
  s
}

///|
fn pad_code(code : String) -> String {
  if code.length() >= 2 {
    code
  } else {
    code + " "
  }
}

///|
fn pad_row(n : Int32) -> String {
  let s = n.to_string()
  if s.length() >= 4 {
    s
  } else if s.length() == 3 {
    " " + s
  } else if s.length() == 2 {
    "  " + s
  } else {
    "   " + s
  }
}
