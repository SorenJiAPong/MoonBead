///|
/// Limiting the number of colors in a pattern.
///
/// Every extra color means another bag of beads to buy and sort.
/// Crafters routinely cap a chart at e.g. 24 or 48 colors. Limiting is
/// done by repeatedly merging the perceptually closest pair of used
/// colors (smallest CIEDE2000), folding the less-used color into the
/// more-used one, until the cap is met. Merging never invents a color
/// outside the palette and never moves cells; it only recolors them.

///|
/// Number of distinct palette colors actually used by the pattern.
/// Empty cells (-1) do not count.
pub fn used_color_count(pattern : Pattern) -> Int32 {
  let seen : Array[Int32] = []
  for cell in pattern.cells {
    if cell >= 0 && !seen.contains(cell) {
      seen.push(cell)
    }
  }
  seen.length()
}

///|
/// Recolor the pattern so at most `max_colors` distinct colors remain.
/// - `max_colors` >= current count: pattern returned unchanged.
/// - `max_colors` < 1: treated as 1 (a chart needs at least one color).
/// - Empty cells stay empty and never take part in merging.
/// The result is deterministic: pair choice ties resolve to the
/// smallest palette indices, and the less-used color folds into the
/// more-used one (ties fold the larger index into the smaller).
pub fn limit_colors(
  pattern : Pattern,
  palette : Array[BeadColor],
  max_colors : Int32,
) -> Pattern {
  let cap = if max_colors < 1 { 1 } else { max_colors }
  // remap[palette_index] = palette_index it currently folds into.
  let remap : Array[Int32] = []
  for i in 0..<palette.length() {
    remap.push(i)
  }
  let counts : Array[Int32] = []
  for _ in palette {
    counts.push(0)
  }
  for cell in pattern.cells {
    if cell >= 0 && cell < palette.length() {
      counts[cell] = counts[cell] + 1
    }
  }
  // Distinct used colors, in palette order.
  let mut alive : Array[Int32] = []
  for i in 0..<palette.length() {
    if counts[i] > 0 {
      alive.push(i)
    }
  }
  while alive.length() > cap {
    // Closest pair by CIEDE2000 among alive colors.
    let mut best_a = -1
    let mut best_b = -1
    let mut best_d = 0.0
    for x in 0..<alive.length() {
      for y in (x + 1)..<alive.length() {
        let a = alive[x]
        let b = alive[y]
        let d = delta_e_2000(palette[a].lab, palette[b].lab)
        if best_a < 0 || d < best_d {
          best_a = a
          best_b = b
          best_d = d
        }
      }
    }
    if best_a < 0 {
      break
    }
    // Fold the less-used into the more-used; tie: larger index folds.
    let (keep, drop) = if counts[best_a] > counts[best_b] {
      (best_a, best_b)
    } else if counts[best_b] > counts[best_a] {
      (best_b, best_a)
    } else if best_a < best_b {
      (best_a, best_b)
    } else {
      (best_b, best_a)
    }
    for i in 0..<remap.length() {
      if remap[i] == drop {
        remap[i] = keep
      }
    }
    counts[keep] = counts[keep] + counts[drop]
    counts[drop] = 0
    let next : Array[Int32] = []
    for c in alive {
      if c != drop {
        next.push(c)
      }
    }
    alive = next
  }
  let cells : Array[Int32] = []
  for cell in pattern.cells {
    if cell >= 0 && cell < palette.length() {
      cells.push(remap[cell])
    } else {
      cells.push(cell)
    }
  }
  { width: pattern.width, height: pattern.height, cells, }
}
