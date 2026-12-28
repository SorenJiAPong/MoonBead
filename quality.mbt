///|
/// Fidelity measurement: how far the beaded result sits from the
/// source colors, in CIEDE2000 units. This is the honest score a
/// chart tool should show before a crafter buys beads: a mean delta E
/// under ~2 is hard to tell apart, 2-5 is visible on close look,
/// above 5 the palette is missing colors the image needs.

///|
/// Mean CIEDE2000 between each non-empty cell's chosen bead color and
/// the source pixel average for that cell. `source` must be the same
/// grid size as the pattern (one averaged Pixel per cell, row-major);
/// mismatched sizes return -1.0 instead of a misleading score.
/// Patterns with no beads return 0.0.
pub fn mean_delta_e(
  pattern : Pattern,
  palette : Array[BeadColor],
  source : Array[Pixel],
) -> Double {
  if source.length() != pattern.width * pattern.height {
    return -1.0
  }
  let mut sum = 0.0
  let mut n = 0
  for i in 0..<pattern.cells.length() {
    let cell = pattern.cells[i]
    if cell >= 0 && cell < palette.length() {
      let p = source[i]
      let src_lab = Rgb::new(p.r, p.g, p.b).to_lab()
      sum += delta_e_2000(src_lab, palette[cell].lab)
      n += 1
    }
  }
  if n == 0 {
    0.0
  } else {
    sum / n.to_double()
  }
}

///|
/// Worst single-cell CIEDE2000 (same inputs as mean_delta_e).
/// One badly-off cell (an eye, a logo) can ruin a chart whose mean
/// looks fine, so both numbers matter. Mismatched sizes return -1.0.
pub fn max_delta_e(
  pattern : Pattern,
  palette : Array[BeadColor],
  source : Array[Pixel],
) -> Double {
  if source.length() != pattern.width * pattern.height {
    return -1.0
  }
  let mut worst = 0.0
  for i in 0..<pattern.cells.length() {
    let cell = pattern.cells[i]
    if cell >= 0 && cell < palette.length() {
      let p = source[i]
      let src_lab = Rgb::new(p.r, p.g, p.b).to_lab()
      let d = delta_e_2000(src_lab, palette[cell].lab)
      if d > worst {
        worst = d
      }
    }
  }
  worst
}
