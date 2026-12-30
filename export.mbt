///|
/// Export a pattern as JSON: metadata, the used palette, every cell with
/// its coordinates and color code, and per-code bead counts.
/// Empty cells are exported with code "" so coordinates stay complete.
pub fn export_json(pattern : Pattern, palette : Array[BeadColor]) -> String {
  let counts = bead_counts(pattern, palette)
  // Total from the counts themselves, so it always equals the palette
  // sum even if a hand-built pattern holds out-of-palette indices
  // (those export as empty cells below).
  let mut total = 0
  for c in counts {
    total += c.count
  }
  let mut s = "{\n"
  s += "  \"width\": " +
    pattern.width.to_string() +
    ", \"height\": " +
    pattern.height.to_string() +
    ",\n"
  s += "  \"total_beads\": " + total.to_string() + ",\n"
  s += "  \"palette\": ["
  for i, c in counts {
    if i > 0 {
      s += ", "
    }
    s += "{\"code\": \"" +
      json_escape(c.code) +
      "\", \"count\": " +
      c.count.to_string() +
      "}"
  }
  s += "],\n  \"cells\": ["
  let mut first = true
  for gy in 0..<pattern.height {
    for gx in 0..<pattern.width {
      let cell = pattern.cell_at(gx, gy)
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
        json_escape(code) +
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
///
/// Example:
///   println(@moonbead.export_text(pattern, palette))
///   // coordinates on top/left, "|" every 10 columns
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
      let cell = pattern.cell_at(gx, gy)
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

///|
/// Split a pattern into pegboard-sized pages for printing and assembly.
/// A standard pegboard holds 52x52 beads (29x29 for large-bead boards);
/// a 100x76 chart therefore becomes 2x2 pages. Each page keeps GLOBAL
/// coordinates so pages can be aligned and joined without renumbering,
/// and carries a header naming its position in the page grid.
/// Pages are returned row-major. Non-positive page sizes fall back to
/// a single page holding the whole pattern.
pub fn export_pages(
  pattern : Pattern,
  palette : Array[BeadColor],
  page_width : Int32,
  page_height : Int32,
) -> Array[String] {
  let pw = if page_width <= 0 { pattern.width } else { page_width }
  let ph = if page_height <= 0 { pattern.height } else { page_height }
  if pattern.width <= 0 || pattern.height <= 0 || pw <= 0 || ph <= 0 {
    return []
  }
  let cols = (pattern.width + pw - 1) / pw
  let rows = (pattern.height + ph - 1) / ph
  let pages : Array[String] = []
  for pr in 0..<rows {
    for pc in 0..<cols {
      let x0 = pc * pw
      let y0 = pr * ph
      let x1 = min_int(x0 + pw, pattern.width)
      let y1 = min_int(y0 + ph, pattern.height)
      let mut s = "Page " +
        (pr * cols + pc + 1).to_string() +
        "/" +
        (rows * cols).to_string() +
        " (row " +
        (pr + 1).to_string() +
        ", col " +
        (pc + 1).to_string() +
        ") cols " +
        (x0 + 1).to_string() +
        "-" +
        x1.to_string() +
        " rows " +
        (y0 + 1).to_string() +
        "-" +
        y1.to_string() +
        "\n"
      s += export_text_range(pattern, palette, x0, y0, x1, y1)
      pages.push(s)
    }
  }
  pages
}

///|
/// Text chart for a sub-rectangle [x0,x1) x [y0,y1) with global
/// coordinates and the same every-10 guide separators as export_text.
fn export_text_range(
  pattern : Pattern,
  palette : Array[BeadColor],
  x0 : Int32,
  y0 : Int32,
  x1 : Int32,
  y1 : Int32,
) -> String {
  let mut s = "     "
  for gx in x0..<x1 {
    if gx > x0 && gx % 10 == 0 {
      s += "| "
    }
    s += pad_code((gx + 1).to_string()) + " "
  }
  s += "\n"
  for gy in y0..<y1 {
    if gy > y0 && gy % 10 == 0 {
      s += "     "
      for gx in x0..<x1 {
        if gx > x0 && gx % 10 == 0 {
          s += "+-"
        }
        s += "---"
      }
      s += "\n"
    }
    s += pad_row(gy + 1) + " "
    for gx in x0..<x1 {
      if gx > x0 && gx % 10 == 0 {
        s += "| "
      }
      let cell = pattern.cell_at(gx, gy)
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
/// Escape a string for inclusion in JSON output. Color codes are
/// caller data; a code containing a quote, backslash or control
/// character must not produce malformed JSON.
fn json_escape(text : String) -> String {
  let mut out = ""
  for ch in text {
    if ch == '"' {
      out += "\\\""
    } else if ch == '\\' {
      out += "\\\\"
    } else if ch == '\n' {
      out += "\\n"
    } else if ch == '\r' {
      out += "\\r"
    } else if ch == '\t' {
      out += "\\t"
    } else if ch.to_int() < 0x20 {
      out += "\\u00" + hex_pair(ch.to_int())
    } else {
      out += ch.to_string()
    }
  }
  out
}
