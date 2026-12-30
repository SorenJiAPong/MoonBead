///|
/// Export a pattern as a standalone SVG chart: one rect per cell in
/// the bead's reference color, the color code printed inside each
/// cell, column/row coordinates along the top and left edges, thin
/// grid lines, and a red guide line every 10 cells — the same
/// landmarks as a printed paper chart, so the file can be opened in
/// any browser, zoomed cell by cell, and followed while beading.
/// Empty cells render as pale gray with no code. Code text is black
/// or white, whichever contrasts with the cell color. All text is
/// XML-escaped, so codes containing `&` or `<` cannot break the
/// document.
pub fn export_svg(
  pattern : Pattern,
  palette : Array[BeadColor],
  cell_size~ : Int32 = 24,
  show_codes~ : Bool = true,
) -> String {
  let cell = if cell_size < 8 { 8 } else { cell_size }
  let margin = cell
  let width_px = margin + pattern.width * cell + 1
  let height_px = margin + pattern.height * cell + 1
  let font = cell * 2 / 5
  let parts : Array[String] = []
  parts.push(
    "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"" +
    width_px.to_string() +
    "\" height=\"" +
    height_px.to_string() +
    "\" viewBox=\"0 0 " +
    width_px.to_string() +
    " " +
    height_px.to_string() +
    "\">\n",
  )
  parts.push(
    "<rect x=\"0\" y=\"0\" width=\"" +
    width_px.to_string() +
    "\" height=\"" +
    height_px.to_string() +
    "\" fill=\"#FFFFFF\"/>\n",
  )
  // Coordinate labels: columns on top, rows on the left, 1-based to
  // match every other export in this library.
  for gx in 0..<pattern.width {
    parts.push(
      svg_text(
        margin + gx * cell + cell / 2,
        margin - font / 2,
        font,
        "#333333",
        (gx + 1).to_string(),
      ),
    )
  }
  for gy in 0..<pattern.height {
    parts.push(
      svg_text(
        margin / 2,
        margin + gy * cell + cell / 2 + font / 3,
        font,
        "#333333",
        (gy + 1).to_string(),
      ),
    )
  }
  // Cells with their codes.
  for gy in 0..<pattern.height {
    for gx in 0..<pattern.width {
      let x = margin + gx * cell
      let y = margin + gy * cell
      let idx = pattern.cell_at(gx, gy)
      let (fill, code, text_fill) = if idx >= 0 && idx < palette.length() {
        let entry = palette[idx]
        (
          entry.rgb.to_hex(),
          entry.code,
          if luminance(entry.rgb) > 0.55 {
            "#000000"
          } else {
            "#FFFFFF"
          },
        )
      } else {
        ("#EEEEEE", "", "#000000")
      }
      parts.push(
        "<rect x=\"" +
        x.to_string() +
        "\" y=\"" +
        y.to_string() +
        "\" width=\"" +
        cell.to_string() +
        "\" height=\"" +
        cell.to_string() +
        "\" fill=\"" +
        fill +
        "\"/>\n",
      )
      if show_codes && code != "" {
        parts.push(
          svg_text(x + cell / 2, y + cell / 2 + font / 3, font, text_fill, code),
        )
      }
    }
  }
  // Grid lines over the cells; every 10th line is the red guide.
  for gx in 0..<=pattern.width {
    let x = margin + gx * cell
    let guide = gx % 10 == 0
    parts.push(
      svg_line(
        x,
        margin,
        x,
        margin + pattern.height * cell,
        if guide {
          "#E53935"
        } else {
          "#BBBBBB"
        },
        if guide {
          2
        } else {
          1
        },
      ),
    )
  }
  for gy in 0..<=pattern.height {
    let y = margin + gy * cell
    let guide = gy % 10 == 0
    parts.push(
      svg_line(
        margin,
        y,
        margin + pattern.width * cell,
        y,
        if guide {
          "#E53935"
        } else {
          "#BBBBBB"
        },
        if guide {
          2
        } else {
          1
        },
      ),
    )
  }
  parts.push("</svg>\n")
  join_parts(parts)
}

///|
fn svg_text(
  x : Int32,
  y : Int32,
  font : Int32,
  fill : String,
  text : String,
) -> String {
  "<text x=\"" +
  x.to_string() +
  "\" y=\"" +
  y.to_string() +
  "\" font-family=\"monospace\" font-size=\"" +
  font.to_string() +
  "\" fill=\"" +
  fill +
  "\" text-anchor=\"middle\">" +
  xml_escape(text) +
  "</text>\n"
}

///|
fn svg_line(
  x1 : Int32,
  y1 : Int32,
  x2 : Int32,
  y2 : Int32,
  stroke : String,
  width : Int32,
) -> String {
  "<line x1=\"" +
  x1.to_string() +
  "\" y1=\"" +
  y1.to_string() +
  "\" x2=\"" +
  x2.to_string() +
  "\" y2=\"" +
  y2.to_string() +
  "\" stroke=\"" +
  stroke +
  "\" stroke-width=\"" +
  width.to_string() +
  "\"/>\n"
}

///|
/// Escape the five XML special characters in text content, and
/// replace control characters that are illegal in XML 1.0 (anything
/// below U+0020 except tab/newline/carriage-return) with U+FFFD, so
/// a code containing them cannot produce an unparseable document.
fn xml_escape(text : String) -> String {
  let mut s = ""
  for ch in text {
    match ch {
      '&' => s += "&amp;"
      '<' => s += "&lt;"
      '>' => s += "&gt;"
      '"' => s += "&quot;"
      '\'' => s += "&apos;"
      _ =>
        if ch.to_int() < 32 && ch != '\t' && ch != '\n' && ch != '\r' {
          s += "\u{FFFD}"
        } else {
          s += "\{ch}"
        }
    }
  }
  s
}

///|
/// Relative luminance in 0..1 (Rec. 709 coefficients on gamma-encoded
/// channels): only used to pick black vs white code text, where an
/// approximation is plenty.
fn luminance(rgb : Rgb) -> Double {
  (
    0.2126 * clamp255(rgb.r).to_double() +
    0.7152 * clamp255(rgb.g).to_double() +
    0.0722 * clamp255(rgb.b).to_double()
  ) /
  255.0
}

///|
/// Join string parts by pairwise merging. Naive `s += part` in a
/// loop copies the accumulated string every time — quadratic on a
/// 100x100 chart (measured 1.37 s for SVG export); pairwise merging
/// keeps total copying near-linear.
fn join_parts(parts : Array[String]) -> String {
  if parts.length() == 0 {
    return ""
  }
  let mut level = parts
  while level.length() > 1 {
    let next : Array[String] = []
    let mut i = 0
    while i < level.length() {
      if i + 1 < level.length() {
        next.push(level[i] + level[i + 1])
      } else {
        next.push(level[i])
      }
      i += 2
    }
    level = next
  }
  level[0]
}
