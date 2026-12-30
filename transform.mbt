///|
/// Pattern transforms and cell access.
///
/// Crafters mirror charts (iron-on transfer flips the design),
/// rotate them to fit a pegboard, and crop empty margins before
/// printing. All transforms return new patterns; inputs are untouched
/// and empty cells stay empty.

///|
/// Palette index at (x, y), 0-based. Out-of-range returns -1, the same
/// value as an empty cell, so callers need no separate bounds check.
pub fn Pattern::cell_at(self : Pattern, x : Int32, y : Int32) -> Int32 {
  if x < 0 || y < 0 || x >= self.width || y >= self.height {
    -1
  } else {
    // A hand-built Pattern may declare a grid its cells do not cover;
    // uncovered positions read as empty instead of crashing.
    let i = y * self.width + x
    if i < self.cells.length() {
      self.cells[i]
    } else {
      -1
    }
  }
}

///|
/// Color code at (x, y), or "" for empty/out-of-range cells.
pub fn Pattern::code_at(
  self : Pattern,
  palette : Array[BeadColor],
  x : Int32,
  y : Int32,
) -> String {
  let cell = self.cell_at(x, y)
  if cell >= 0 && cell < palette.length() {
    palette[cell].code
  } else {
    ""
  }
}

///|
/// Mirror left-right. Applying it twice returns the original pattern.
pub fn Pattern::flip_horizontal(self : Pattern) -> Pattern {
  let cells : Array[Int32] = []
  for y in 0..<self.height {
    for x in 0..<self.width {
      cells.push(self.cell_at(self.width - 1 - x, y))
    }
  }
  { width: self.width, height: self.height, cells, }
}

///|
/// Mirror top-bottom. Applying it twice returns the original pattern.
pub fn Pattern::flip_vertical(self : Pattern) -> Pattern {
  let cells : Array[Int32] = []
  for y in 0..<self.height {
    for x in 0..<self.width {
      cells.push(self.cell_at(x, self.height - 1 - y))
    }
  }
  { width: self.width, height: self.height, cells, }
}

///|
/// Rotate 90 degrees clockwise; width and height swap.
/// Four rotations return the original pattern.
pub fn Pattern::rotate90(self : Pattern) -> Pattern {
  let cells : Array[Int32] = []
  for y in 0..<self.width {
    for x in 0..<self.height {
      cells.push(self.cell_at(y, self.height - 1 - x))
    }
  }
  { width: self.height, height: self.width, cells, }
}

///|
/// Crop fully-empty border rows/columns. A pattern with no beads at
/// all crops to 0x0. Bead counts are preserved exactly.
pub fn Pattern::crop_empty(self : Pattern) -> Pattern {
  let mut x0 = self.width
  let mut y0 = self.height
  let mut x1 = -1
  let mut y1 = -1
  for y in 0..<self.height {
    for x in 0..<self.width {
      if self.cell_at(x, y) >= 0 {
        if x < x0 {
          x0 = x
        }
        if y < y0 {
          y0 = y
        }
        if x > x1 {
          x1 = x
        }
        if y > y1 {
          y1 = y
        }
      }
    }
  }
  if x1 < 0 {
    return { width: 0, height: 0, cells: [], }
  }
  let cells : Array[Int32] = []
  for y in y0..<=y1 {
    for x in x0..<=x1 {
      cells.push(self.cell_at(x, y))
    }
  }
  { width: x1 - x0 + 1, height: y1 - y0 + 1, cells, }
}
