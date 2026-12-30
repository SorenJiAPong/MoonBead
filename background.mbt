///|
/// Background handling for quantized patterns.
///
/// A chart must always generate the full background with codes; whether
/// to actually bead it is the crafter's choice. These modes implement
/// that choice as explicit, testable transforms instead of silently
/// dropping cells during quantization.

///|
/// How the background of a pattern is treated.
pub(all) enum BackgroundMode {
  /// Keep every cell exactly as quantized (full background charted).
  KeepAll
  /// Transparent cells stay empty; opaque background is kept.
  /// (Quantization already maps low-alpha cells to -1; this mode is
  /// the explicit no-op that documents the choice.)
  TransparentEmpty
  /// Remove the border-connected background: flood fill from the edges
  /// through cells of the dominant border color and empty them.
  /// Same-colored regions enclosed by the subject are preserved,
  /// because they are not reachable from the border.
  RemoveBorder
  /// Fill every empty cell with a chosen palette color, for crafters
  /// who want a solid beaded background.
  FillEmpty
}

///|
/// Apply a background mode, returning a new pattern (input untouched).
/// `fill_index` is only used by FillEmpty; an out-of-range index leaves
/// empty cells empty rather than inventing a color.
pub fn apply_background(
  pattern : Pattern,
  palette : Array[BeadColor],
  mode : BackgroundMode,
  fill_index~ : Int32 = -1,
) -> Pattern {
  let cells = pattern.cells.copy()
  match mode {
    KeepAll | TransparentEmpty => ()
    FillEmpty =>
      if fill_index >= 0 && fill_index < palette.length() {
        for i in 0..<cells.length() {
          if cells[i] < 0 {
            cells[i] = fill_index
          }
        }
      }
    RemoveBorder => remove_border_background(pattern, cells)
  }
  { width: pattern.width, height: pattern.height, cells, }
}

///|
/// Dominant color among border cells, or -1 when the border is empty.
/// Ties resolve to the earliest-seen border color for determinism.
fn dominant_border_color(pattern : Pattern) -> Int32 {
  let w = pattern.width
  let h = pattern.height
  if w <= 0 || h <= 0 {
    return -1
  }
  let seen : Array[Int32] = []
  let counts : Array[Int32] = []
  for gy in 0..<h {
    for gx in 0..<w {
      if gx == 0 || gy == 0 || gx == w - 1 || gy == h - 1 {
        let cell = pattern.cell_at(gx, gy)
        if cell >= 0 {
          let mut found = -1
          for i, c in seen {
            if c == cell {
              found = i
            }
          }
          if found >= 0 {
            counts[found] = counts[found] + 1
          } else {
            seen.push(cell)
            counts.push(1)
          }
        }
      }
    }
  }
  let mut best = -1
  let mut best_count = 0
  for i, c in seen {
    if counts[i] > best_count {
      best_count = counts[i]
      best = c
    }
  }
  best
}

///|
/// Flood fill (4-connected) from every border cell of the dominant
/// border color, emptying reached cells in `cells` in place.
fn remove_border_background(pattern : Pattern, cells : Array[Int32]) -> Unit {
  let w = pattern.width
  let h = pattern.height
  let target = dominant_border_color(pattern)
  if target < 0 || w <= 0 || h <= 0 {
    return
  }
  let visited : Array[Bool] = []
  for _ in 0..<(w * h) {
    visited.push(false)
  }
  let stack : Array[Int32] = []
  for gy in 0..<h {
    for gx in 0..<w {
      if gx == 0 || gy == 0 || gx == w - 1 || gy == h - 1 {
        let i = gy * w + gx
        if pattern.cell_at(gx, gy) == target && !visited[i] {
          visited[i] = true
          stack.push(i)
        }
      }
    }
  }
  while stack.length() > 0 {
    let i = stack.pop().unwrap()
    if i < cells.length() {
      cells[i] = -1
    }
    let gx = i % w
    let gy = i / w
    let neighbors = [(gx + 1, gy), (gx - 1, gy), (gx, gy + 1), (gx, gy - 1)]
    for (nx, ny) in neighbors {
      if nx >= 0 && nx < w && ny >= 0 && ny < h {
        let ni = ny * w + nx
        if !visited[ni] && pattern.cell_at(nx, ny) == target {
          visited[ni] = true
          stack.push(ni)
        }
      }
    }
  }
}
