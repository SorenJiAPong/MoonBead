///|
/// Crafting-session support: progress save/restore, anti-misread row
/// and column guides, and similar-color confusion warnings.
///
/// Real shop experience behind this module: a big chart (up to the
/// 100x100 shop maximum) takes at least a day and is usually beaded
/// half-and-half across two sittings, so progress must survive being
/// put down and picked up again. The most annoying failure is
/// miscounting cells on a big chart and drifting a whole row, so
/// guides spell out one row/column at a time with run lengths. And
/// two near-identical colors in one chart are easy to mix up in the
/// bead tray, so pairs that are perceptually too close are flagged
/// before beading starts.

///|
/// Saved crafting progress for one pattern.
///
/// A cell counts as done when its color code is in `done_codes`
/// (finished that color everywhere, the smart-board workflow) or
/// when its 1-based row is at or above `done_through_row`
/// (finished the top half, the two-sittings workflow). Both can be
/// combined. `done_through_row` is 0 when no rows are marked.
pub(all) struct Progress {
  done_codes : Array[String]
  done_through_row : Int32
}

///|
/// Empty progress: nothing beaded yet.
///
/// Example:
///   let p = @moonbead.new_progress()
///   // p.done_codes == [], p.done_through_row == 0
pub fn new_progress() -> Progress {
  { done_codes: [], done_through_row: 0, }
}

///|
/// Mark one color code as fully beaded. Returns a new `Progress`;
/// marking the same code twice is a no-op, so restoring a save and
/// re-marking is safe.
///
/// Example:
///   let p = @moonbead.mark_code_done(@moonbead.new_progress(), "H7")
///   // remaining_counts(...) no longer lists H7
pub fn mark_code_done(progress : Progress, code : String) -> Progress {
  if progress.done_codes.contains(code) {
    progress
  } else {
    let codes = progress.done_codes.copy()
    codes.push(code)
    { done_codes: codes, done_through_row: progress.done_through_row, }
  }
}

///|
/// Mark every row up to and including `row` (1-based) as beaded:
/// "I finished the top half, the rest is for tomorrow." The mark
/// only moves forward; a smaller row never un-marks progress.
///
/// Example:
///   let p = @moonbead.mark_rows_done(@moonbead.new_progress(), 50)
///   // rows 1-50 of a 100-row chart count as done
pub fn mark_rows_done(progress : Progress, row : Int32) -> Progress {
  let r = if row > progress.done_through_row {
    row
  } else {
    progress.done_through_row
  }
  { done_codes: progress.done_codes.copy(), done_through_row: r, }
}

///|
/// Whether one cell (0-based gx, gy) is already beaded under this
/// progress. Empty cells are never "done"; they are simply not
/// beaded at all.
fn cell_done(
  pattern : Pattern,
  palette : Array[BeadColor],
  progress : Progress,
  gx : Int32,
  gy : Int32,
) -> Bool {
  let cell = pattern.cell_at(gx, gy)
  if cell < 0 || cell >= palette.length() {
    false
  } else if gy + 1 <= progress.done_through_row {
    true
  } else {
    progress.done_codes.contains(palette[cell].code)
  }
}

///|
/// Beads still to place, per color code, most-used first (same
/// order as `bead_counts`, so the remaining list reads like the
/// original shopping list with finished colors struck off).
/// Invariant: remaining + done = `total_beads(pattern)`.
///
/// Example:
///   let left = @moonbead.remaining_counts(pattern, palette, progress)
///   // left[0] is the color with the most beads still to place
pub fn remaining_counts(
  pattern : Pattern,
  palette : Array[BeadColor],
  progress : Progress,
) -> Array[BeadCount] {
  let counts : Array[Int32] = []
  for _ in palette {
    counts.push(0)
  }
  for gy in 0..<pattern.height {
    for gx in 0..<pattern.width {
      if !cell_done(pattern, palette, progress, gx, gy) {
        let cell = pattern.cell_at(gx, gy)
        if cell >= 0 && cell < palette.length() {
          counts[cell] = counts[cell] + 1
        }
      }
    }
  }
  let indexed : Array[(Int32, BeadCount)] = []
  for i, entry in palette {
    if counts[i] > 0 {
      indexed.push((i, { code: entry.code, count: counts[i], }))
    }
  }
  indexed.sort_by(fn(a, b) {
    let by_count = b.1.count.compare(a.1.count)
    if by_count != 0 {
      by_count
    } else {
      a.0.compare(b.0)
    }
  })
  let out : Array[BeadCount] = []
  for entry in indexed {
    out.push(entry.1)
  }
  out
}

///|
/// Total beads still to place under this progress.
///
/// Example:
///   let n = @moonbead.remaining_total(pattern, palette, progress)
pub fn remaining_total(
  pattern : Pattern,
  palette : Array[BeadColor],
  progress : Progress,
) -> Int32 {
  let mut total = 0
  for c in remaining_counts(pattern, palette, progress) {
    total += c.count
  }
  total
}

///|
/// Fraction of the pattern already beaded, 0.0 to 1.0. An empty
/// pattern reports 1.0 (nothing to do is done).
///
/// Example:
///   // half the rows marked on a full chart -> about 0.5
///   let r = @moonbead.progress_ratio(pattern, palette, progress)
pub fn progress_ratio(
  pattern : Pattern,
  palette : Array[BeadColor],
  progress : Progress,
) -> Double {
  let total = total_beads(pattern)
  if total <= 0 {
    1.0
  } else {
    (total - remaining_total(pattern, palette, progress)).to_double() /
    total.to_double()
  }
}

///|
/// Serialize progress to a small line-based text save that can be
/// stored anywhere (a file, a note, a QR payload):
///
///   moonbead-progress v1
///   rows 50
///   code H7
///   code A1
///
/// Example:
///   let save = @moonbead.export_progress(progress)
pub fn export_progress(progress : Progress) -> String {
  let mut s = "moonbead-progress v1\n"
  if progress.done_through_row > 0 {
    s += "rows " + progress.done_through_row.to_string() + "\n"
  }
  for code in progress.done_codes {
    s += "code " + code + "\n"
  }
  s
}

///|
/// Parse a save produced by `export_progress`. Unknown lines are
/// ignored rather than failing, so a hand-edited or newer-version
/// save still restores what it can. Round-trip invariant:
/// import_progress(export_progress(p)) equals p for codes without
/// whitespace (the save format is space-separated).
///
/// Example:
///   let restored = @moonbead.import_progress(save_text)
pub fn import_progress(text : String) -> Progress {
  let mut progress = new_progress()
  for line in split_lines(text) {
    let parts = split_words(line)
    if parts.length() == 2 && parts[0] == "code" && parts[1] != "" {
      progress = mark_code_done(progress, parts[1])
    } else if parts.length() == 2 && parts[0] == "rows" {
      match parse_int(parts[1]) {
        Some(n) => progress = mark_rows_done(progress, n)
        None => ()
      }
    }
  }
  progress
}

///|
fn split_lines(text : String) -> Array[String] {
  let lines : Array[String] = []
  let mut cur = ""
  for ch in text {
    if ch == '\n' {
      lines.push(cur)
      cur = ""
    } else if ch != '\r' {
      cur += ch.to_string()
    }
  }
  if cur != "" {
    lines.push(cur)
  }
  lines
}

///|
fn split_words(line : String) -> Array[String] {
  let words : Array[String] = []
  let mut cur = ""
  for ch in line {
    if ch == ' ' || ch == '\t' {
      if cur != "" {
        words.push(cur)
        cur = ""
      }
    } else {
      cur += ch.to_string()
    }
  }
  if cur != "" {
    words.push(cur)
  }
  words
}

///|
fn parse_int(text : String) -> Int32? {
  let mut value = 0
  let mut any = false
  for ch in text {
    if ch >= '0' && ch <= '9' {
      // Reject absurd row counts instead of overflowing Int32.
      if value > 100000000 {
        return None
      }
      value = value * 10 + (ch.to_int() - '0'.to_int())
      any = true
    } else {
      return None
    }
  }
  if any {
    Some(value)
  } else {
    None
  }
}

///|
/// Human-readable remaining checklist for the second sitting:
/// one "CODE: N left" line per unfinished color, most-used first,
/// plus a total. Finished colors are absent, not zeroed, so the
/// list only shows what still needs the tray.
///
/// Example:
///   println(@moonbead.export_remaining_text(pattern, palette, progress))
pub fn export_remaining_text(
  pattern : Pattern,
  palette : Array[BeadColor],
  progress : Progress,
) -> String {
  let left = remaining_counts(pattern, palette, progress)
  if left.length() == 0 {
    return "All done: 0 beads left\n"
  }
  let mut s = "Remaining beads:\n"
  let mut total = 0
  for c in left {
    s += "  " + c.code + ": " + c.count.to_string() + " left\n"
    total += c.count
  }
  s += "Total left: " + total.to_string() + "\n"
  s
}

///|
/// Run-length guide for one row (1-based): consecutive cells of the
/// same code collapse into "CODE xN", empty cells into ".. xN".
/// Reading "H7 x3, A1 x5" beats counting 100 cells and drifting.
///
/// Example:
///   // "Row 2: H1 x2, H7 x2, H1 x4, H7 x2, H1 x2"
///   let guide = @moonbead.row_guide(pattern, palette, 2)
/// Out-of-range rows return an empty string.
pub fn row_guide(
  pattern : Pattern,
  palette : Array[BeadColor],
  row : Int32,
) -> String {
  if row < 1 || row > pattern.height {
    return ""
  }
  let codes : Array[String] = []
  for gx in 0..<pattern.width {
    codes.push(cell_code(pattern, palette, gx, row - 1))
  }
  "Row " + row.to_string() + ": " + run_length(codes)
}

///|
/// Run-length guide for one column (1-based), top to bottom, for
/// checking a vertical edge or a seam between two board halves.
///
/// Example:
///   let guide = @moonbead.column_guide(pattern, palette, 1)
/// Out-of-range columns return an empty string.
pub fn column_guide(
  pattern : Pattern,
  palette : Array[BeadColor],
  column : Int32,
) -> String {
  if column < 1 || column > pattern.width {
    return ""
  }
  let codes : Array[String] = []
  for gy in 0..<pattern.height {
    codes.push(cell_code(pattern, palette, column - 1, gy))
  }
  "Col " + column.to_string() + ": " + run_length(codes)
}

///|
fn cell_code(
  pattern : Pattern,
  palette : Array[BeadColor],
  gx : Int32,
  gy : Int32,
) -> String {
  let cell = pattern.cell_at(gx, gy)
  if cell >= 0 && cell < palette.length() {
    palette[cell].code
  } else {
    ".."
  }
}

///|
fn run_length(codes : Array[String]) -> String {
  if codes.length() == 0 {
    return ""
  }
  let mut s = ""
  let mut run_code = codes[0]
  let mut run_len = 1
  for i in 1..<codes.length() {
    if codes[i] == run_code {
      run_len += 1
    } else {
      if s != "" {
        s += ", "
      }
      s += run_code + " x" + run_len.to_string()
      run_code = codes[i]
      run_len = 1
    }
  }
  if s != "" {
    s += ", "
  }
  s + run_code + " x" + run_len.to_string()
}

///|
/// Text chart with coordinates on all four sides (column numbers
/// top AND bottom, row numbers left AND right) and the current row
/// marked with ">>", so the eye can re-find its place from either
/// edge after looking away at the bead tray. Every-10 guide
/// separators match `export_text`. `highlight_row` is 1-based;
/// pass 0 for no highlight.
///
/// Example:
///   println(@moonbead.export_text_guided(pattern, palette, highlight_row=23))
///   // row 23 starts with ">>" and coordinates repeat on all sides
pub fn export_text_guided(
  pattern : Pattern,
  palette : Array[BeadColor],
  highlight_row~ : Int32 = 0,
) -> String {
  let header = guided_header(pattern.width)
  let mut s = header
  for gy in 0..<pattern.height {
    if gy > 0 && gy % 10 == 0 {
      s += "       "
      for gx in 0..<pattern.width {
        if gx > 0 && gx % 10 == 0 {
          s += "+-"
        }
        s += "---"
      }
      s += "\n"
    }
    let marker = if gy + 1 == highlight_row { ">>" } else { "  " }
    s += marker + " " + pad_row(gy + 1) + " "
    for gx in 0..<pattern.width {
      if gx > 0 && gx % 10 == 0 {
        s += "| "
      }
      s += pad_code(cell_code(pattern, palette, gx, gy)) + " "
    }
    s += "| " + (gy + 1).to_string() + "\n"
  }
  s + header
}

///|
fn guided_header(width : Int32) -> String {
  let mut s = "       "
  for gx in 0..<width {
    if gx > 0 && gx % 10 == 0 {
      s += "| "
    }
    s += pad_code((gx + 1).to_string()) + " "
  }
  s + "\n"
}

///|
/// Two used colors that are perceptually close enough to mix up in
/// the tray, with their CIEDE2000 distance and bead counts.
pub(all) struct SimilarPair {
  code_a : String
  code_b : String
  delta_e : Double
  count_a : Int32
  count_b : Int32
}

///|
/// Warn about used color pairs whose CIEDE2000 distance is below
/// `threshold` (default 5.0: clearly similar at bead size, where
/// texture and lighting shrink differences further). Only colors
/// actually used in the pattern are compared, pairs are returned
/// closest-first, and counts are included so a 3-bead accent next
/// to a 900-bead field is easy to judge. Merging is the crafter's
/// call (see `limit_colors`); this only flags the risk.
///
/// Example:
///   for w in @moonbead.similar_color_warnings(pattern, palette) {
///     println("\{w.code_a} vs \{w.code_b}: delta E \{w.delta_e}")
///   }
pub fn similar_color_warnings(
  pattern : Pattern,
  palette : Array[BeadColor],
  threshold~ : Double = 5.0,
) -> Array[SimilarPair] {
  // Used colors by palette index, not code string, so duplicate
  // codes in a hand-built palette cannot create phantom pairs.
  let per_index : Array[Int32] = []
  for _ in palette {
    per_index.push(0)
  }
  for cell in pattern.cells {
    if cell >= 0 && cell < palette.length() {
      per_index[cell] = per_index[cell] + 1
    }
  }
  let used : Array[BeadColor] = []
  let used_counts : Array[Int32] = []
  for i, entry in palette {
    if per_index[i] > 0 {
      used.push(entry)
      used_counts.push(per_index[i])
    }
  }
  let out : Array[SimilarPair] = []
  for i in 0..<used.length() {
    for j in (i + 1)..<used.length() {
      let d = delta_e_2000(used[i].lab, used[j].lab)
      if d < threshold {
        out.push({
          code_a: used[i].code,
          code_b: used[j].code,
          delta_e: d,
          count_a: used_counts[i],
          count_b: used_counts[j],
        })
      }
    }
  }
  out.sort_by(fn(a, b) {
    let by_delta = a.delta_e.compare(b.delta_e)
    if by_delta != 0 {
      by_delta
    } else {
      let by_a = a.code_a.compare(b.code_a)
      if by_a != 0 {
        by_a
      } else {
        a.code_b.compare(b.code_b)
      }
    }
  })
  out
}

///|
/// Color codes actually used, most-used first: the order to lay
/// out the bead tray and to light colors on a smart board.
///
/// Example:
///   let order = @moonbead.codes_by_usage(pattern, palette)
///   // order[0] is the color with the most beads
pub fn codes_by_usage(
  pattern : Pattern,
  palette : Array[BeadColor],
) -> Array[String] {
  let out : Array[String] = []
  for c in bead_counts(pattern, palette) {
    out.push(c.code)
  }
  out
}
