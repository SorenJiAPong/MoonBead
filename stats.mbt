///|
/// Bead usage for one color code.
pub(all) struct BeadCount {
  code : String
  count : Int32
}

///|
/// Count beads per color code, most-used first (ties keep palette
/// order, so output is deterministic). Empty cells (-1) and
/// out-of-palette indices are skipped. Invariant: for a pattern
/// whose cells are all valid palette indices or -1, the counts sum
/// to the number of non-empty cells.
///
/// Example:
///   for c in @moonbead.bead_counts(pattern, palette) {
///     println("\{c.code}: \{c.count}") // shopping list, most-used first
///   }
pub fn bead_counts(
  pattern : Pattern,
  palette : Array[BeadColor],
) -> Array[BeadCount] {
  let counts : Array[Int32] = []
  for _ in palette {
    counts.push(0)
  }
  for cell in pattern.cells {
    if cell >= 0 && cell < palette.length() {
      counts[cell] = counts[cell] + 1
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
/// Total number of beads needed (non-empty cells).
pub fn total_beads(pattern : Pattern) -> Int32 {
  let mut total = 0
  for cell in pattern.cells {
    if cell >= 0 {
      total += 1
    }
  }
  total
}

///|
/// Finished size in centimetres for a bead diameter in millimetres
/// (common sizes: 2.6 mm mini beads, 5 mm standard beads).
/// Returns (width_cm, height_cm).
pub fn finished_size_cm(
  pattern : Pattern,
  bead_diameter_mm : Double,
) -> (Double, Double) {
  (
    pattern.width.to_double() * bead_diameter_mm / 10.0,
    pattern.height.to_double() * bead_diameter_mm / 10.0,
  )
}
