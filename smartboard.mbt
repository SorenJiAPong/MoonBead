///|
/// Smart LED pegboard support.
///
/// A smart pegboard (104x104 LED board, Bluetooth-linked to a phone
/// app) lights up only the positions of the one color the crafter
/// selects, so beads are placed by following the lights instead of
/// counting grid cells on a printed chart. That workflow needs the
/// pattern grouped by color: for each color code, every (x, y)
/// position where that color goes, in a stable order. This module
/// produces exactly that, plus board-size validation for the common
/// 52x52 and 104x104 chart specs (MARD codes) these boards use.

///|
/// All positions of one color code in a pattern. Coordinates are
/// 1-based (matching chart axes and the board app) and listed in
/// reading order: top row first, left to right within a row, which
/// is the order a crafter naturally fills lit positions.
pub(all) struct ColorPositions {
  code : String
  positions : Array[(Int32, Int32)]
}

///|
/// Group a pattern's cells by color code. Only colors actually used
/// appear, most-used first (same order as `bead_counts`, so the
/// shopping list and the light-up sequence line up). Empty cells
/// are skipped: unlit positions are simply not beaded, which is how
/// "don't bead the background" works on a smart board.
/// Invariant: for valid palette indices, position counts sum to
/// `total_beads(pattern)` and every non-empty cell appears in
/// exactly one group.
///
/// Example:
///   for g in @moonbead.positions_by_color(pattern, palette) {
///     // light g.positions on the board, place color g.code, repeat
///   }
pub fn positions_by_color(
  pattern : Pattern,
  palette : Array[BeadColor],
) -> Array[ColorPositions] {
  // Group by palette index (same most-used-first order as
  // bead_counts), not by code string: a hand-built palette with
  // duplicate codes must not put one cell into two groups.
  let counts : Array[Int32] = []
  for _ in palette {
    counts.push(0)
  }
  for cell in pattern.cells {
    if cell >= 0 && cell < palette.length() {
      counts[cell] = counts[cell] + 1
    }
  }
  let order : Array[Int32] = []
  for i in 0..<palette.length() {
    if counts[i] > 0 {
      order.push(i)
    }
  }
  order.sort_by(fn(a, b) {
    let by_count = counts[b].compare(counts[a])
    if by_count != 0 {
      by_count
    } else {
      a.compare(b)
    }
  })
  let groups : Array[ColorPositions] = []
  for idx in order {
    let positions : Array[(Int32, Int32)] = []
    for gy in 0..<pattern.height {
      for gx in 0..<pattern.width {
        if pattern.cell_at(gx, gy) == idx {
          positions.push((gx + 1, gy + 1))
        }
      }
    }
    groups.push({ code: palette[idx].code, positions, })
  }
  groups
}

///|
/// Positions of a single color code, reading order, 1-based.
/// Returns an empty array for a code the pattern does not use, so an
/// app can light "nothing" instead of failing when a crafter picks
/// a color that is not in the chart.
pub fn positions_of(
  pattern : Pattern,
  palette : Array[BeadColor],
  code : String,
) -> Array[(Int32, Int32)] {
  for group in positions_by_color(pattern, palette) {
    if group.code == code {
      return group.positions
    }
  }
  []
}

///|
/// Export the per-color position groups as JSON: the data a smart
/// board app consumes to light one color at a time.
/// Shape: {"width":W,"height":H,"colors":[{"code":"H7","count":N,
/// "positions":[[x,y],...]}, ...]} with 1-based coordinates.
pub fn export_positions_json(
  pattern : Pattern,
  palette : Array[BeadColor],
) -> String {
  let mut s = "{\n  \"width\": " +
    pattern.width.to_string() +
    ", \"height\": " +
    pattern.height.to_string() +
    ",\n  \"colors\": ["
  let groups = positions_by_color(pattern, palette)
  for i, group in groups {
    if i > 0 {
      s += ", "
    }
    s += "{\"code\": \"" +
      json_escape(group.code) +
      "\", \"count\": " +
      group.positions.length().to_string() +
      ", \"positions\": ["
    for j, pos in group.positions {
      if j > 0 {
        s += ", "
      }
      s += "[" + pos.0.to_string() + ", " + pos.1.to_string() + "]"
    }
    s += "]}"
  }
  s += "]\n}\n"
  s
}

///|
/// Which common board spec a pattern fits on.
pub(all) enum BoardFit {
  /// Fits one 52x52 board (the classic single pegboard / half of a
  /// 104x104 smart board).
  Fits52
  /// Needs the full 104x104 smart board, still one board, no join.
  Fits104
  /// Larger than 104 in some dimension: must be split across boards
  /// (see `export_pages`) and joined after ironing.
  NeedsSplit
}

///|
/// Classify a pattern against the 52x52 / 104x104 board specs.
/// Non-positive dimensions are reported as NeedsSplit rather than
/// pretending an empty chart fits.
pub fn board_fit(pattern : Pattern) -> BoardFit {
  if pattern.width <= 0 || pattern.height <= 0 {
    NeedsSplit
  } else if pattern.width <= 52 && pattern.height <= 52 {
    Fits52
  } else if pattern.width <= 104 && pattern.height <= 104 {
    Fits104
  } else {
    NeedsSplit
  }
}

///|
/// How many boards of the given size a pattern needs, as
/// (columns, rows). A 100x100 shop-maximum chart on 52x52 boards is
/// (2, 2); on one 104x104 smart board it is (1, 1). Non-positive
/// board sizes fall back to (1, 1) for a non-empty pattern.
pub fn boards_needed(
  pattern : Pattern,
  board_width : Int32,
  board_height : Int32,
) -> (Int32, Int32) {
  if pattern.width <= 0 || pattern.height <= 0 {
    return (0, 0)
  }
  let bw = if board_width <= 0 { pattern.width } else { board_width }
  let bh = if board_height <= 0 { pattern.height } else { board_height }
  ((pattern.width + bw - 1) / bw, (pattern.height + bh - 1) / bh)
}

///|
/// Human-readable board-fit report for a pattern, e.g.
/// "100x100: fits one 104x104 smart board; on 52x52 boards needs 2x2".
/// Chart specs for smart boards are 52x52 or 104x104 with MARD
/// codes; a pattern between those sizes still fits the 104 board,
/// it just does not fill it.
pub fn board_fit_report(pattern : Pattern) -> String {
  let size = pattern.width.to_string() + "x" + pattern.height.to_string()
  match board_fit(pattern) {
    Fits52 => size + ": fits one 52x52 board"
    Fits104 =>
      size +
      ": fits one 104x104 smart board; on 52x52 boards needs " +
      boards_needed(pattern, 52, 52).0.to_string() +
      "x" +
      boards_needed(pattern, 52, 52).1.to_string()
    NeedsSplit =>
      size +
      ": larger than 104x104, split across boards (52x52: " +
      boards_needed(pattern, 52, 52).0.to_string() +
      "x" +
      boards_needed(pattern, 52, 52).1.to_string() +
      ", 104x104: " +
      boards_needed(pattern, 104, 104).0.to_string() +
      "x" +
      boards_needed(pattern, 104, 104).1.to_string() +
      ")"
  }
}
