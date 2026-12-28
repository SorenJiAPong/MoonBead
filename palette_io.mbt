///|
/// Palette import/export.
///
/// Real bead charts live outside this library as caller data. The CSV
/// format below is the interchange format: one color per line,
/// `code,name,#RRGGBB` (the name may be empty; `#` lines and a
/// `code,name,hex` header line are skipped). Crafters can maintain a
/// chart in a spreadsheet, export CSV, and load it unchanged.

///|
/// Result of parsing a palette CSV: the colors that parsed, plus how
/// many non-empty lines were rejected (bad hex, missing code, ...).
/// Nothing is silently dropped: callers can warn when `rejected > 0`.
pub(all) struct PaletteParse {
  colors : Array[BeadColor]
  rejected : Int32
}

///|
/// Parse `#RRGGBB` or `RRGGBB` into an Rgb. Returns None on any
/// malformed input instead of guessing a color.
pub fn parse_hex(text : String) -> Rgb? {
  let digits : Array[Int32] = []
  for ch in text {
    if ch == '#' && digits.length() == 0 {
      continue
    }
    let v = hex_digit(ch)
    if v < 0 {
      return None
    }
    digits.push(v)
  }
  if digits.length() != 6 {
    return None
  }
  Some(
    Rgb::new(
      digits[0] * 16 + digits[1],
      digits[2] * 16 + digits[3],
      digits[4] * 16 + digits[5],
    ),
  )
}

///|
fn hex_digit(ch : Char) -> Int32 {
  if ch >= '0' && ch <= '9' {
    ch.to_int() - '0'.to_int()
  } else if ch >= 'a' && ch <= 'f' {
    ch.to_int() - 'a'.to_int() + 10
  } else if ch >= 'A' && ch <= 'F' {
    ch.to_int() - 'A'.to_int() + 10
  } else {
    -1
  }
}

///|
/// Format an Rgb as `#RRGGBB` (uppercase), the inverse of parse_hex.
pub fn Rgb::to_hex(self : Rgb) -> String {
  "#" + hex_pair(self.r) + hex_pair(self.g) + hex_pair(self.b)
}

///|
fn hex_pair(v : Int32) -> String {
  hex_char(clamp255(v) / 16) + hex_char(clamp255(v) % 16)
}

///|
fn hex_char(v : Int32) -> String {
  match v {
    0 => "0"
    1 => "1"
    2 => "2"
    3 => "3"
    4 => "4"
    5 => "5"
    6 => "6"
    7 => "7"
    8 => "8"
    9 => "9"
    10 => "A"
    11 => "B"
    12 => "C"
    13 => "D"
    14 => "E"
    _ => "F"
  }
}

///|
fn split_fields(line : String) -> Array[String] {
  let fields : Array[String] = []
  let mut cur = ""
  for ch in line {
    if ch == ',' {
      fields.push(trim(cur))
      cur = ""
    } else {
      cur = cur + "\{ch}"
    }
  }
  fields.push(trim(cur))
  fields
}

///|
fn trim(s : String) -> String {
  let chars : Array[Char] = []
  for ch in s {
    chars.push(ch)
  }
  let mut lo = 0
  let mut hi = chars.length()
  while lo < hi && is_space(chars[lo]) {
    lo += 1
  }
  while hi > lo && is_space(chars[hi - 1]) {
    hi -= 1
  }
  let mut out = ""
  for i in lo..<hi {
    out = out + "\{chars[i]}"
  }
  out
}

///|
fn is_space(ch : Char) -> Bool {
  ch == ' ' || ch == '\t' || ch == '\r' || ch == '\n'
}

///|
/// Parse palette CSV text. Accepted lines: `code,name,#RRGGBB` or
/// `code,#RRGGBB`. Blank lines, `#` comment lines (a `#` followed by a
/// space or end-of-line, so hex values are not mistaken for comments)
/// and one `code,...` header line are skipped. Duplicate codes keep
/// the first occurrence and count later ones as rejected, so a chart
/// can never silently shadow a code.
pub fn parse_palette_csv(text : String) -> PaletteParse {
  let colors : Array[BeadColor] = []
  let mut rejected = 0
  let mut line = ""
  let lines : Array[String] = []
  for ch in text {
    if ch == '\n' {
      lines.push(line)
      line = ""
    } else {
      line = line + "\{ch}"
    }
  }
  lines.push(line)
  for raw in lines {
    let trimmed = trim(raw)
    if trimmed == "" || trimmed == "#" {
      continue
    }
    // Comment line: "# ..." (hex values never contain a space).
    let mut is_comment = false
    let mut seen = 0
    for ch in trimmed {
      if seen == 0 && ch == '#' {
        seen = 1
      } else if seen == 1 {
        is_comment = ch == ' '
        seen = 2
      }
    }
    if is_comment {
      continue
    }
    let fields = split_fields(trimmed)
    if fields.length() < 2 || fields.length() > 3 {
      rejected += 1
      continue
    }
    let code = fields[0]
    if code == "code" {
      continue // header line
    }
    if code == "" {
      rejected += 1
      continue
    }
    let (name, hex) = if fields.length() == 3 {
      (fields[1], fields[2])
    } else {
      ("", fields[1])
    }
    match parse_hex(hex) {
      None => rejected += 1
      Some(rgb) => {
        let mut dup = false
        for c in colors {
          if c.code == code {
            dup = true
          }
        }
        if dup {
          rejected += 1
        } else {
          colors.push(BeadColor::new(code, name, rgb))
        }
      }
    }
  }
  { colors, rejected, }
}

///|
/// Serialize a palette back to the CSV interchange format
/// (`code,name,#RRGGBB` with header). Round-trips through
/// parse_palette_csv unchanged for names without commas.
pub fn palette_to_csv(palette : Array[BeadColor]) -> String {
  let mut s = "code,name,hex\n"
  for c in palette {
    s += c.code + "," + c.name + "," + c.rgb.to_hex() + "\n"
  }
  s
}
