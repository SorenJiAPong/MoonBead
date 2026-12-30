///|
/// Minimal MoonBead example: pixels in, chart + shopping list out.
///
/// Run from the repository root:
///
///   moon run examples/minimal
fn main {
  let palette = @moonbead.demo_palette()
  // 4x2 source image: red, white, black, transparent / blue, green,
  // yellow, red. Alpha 0 marks the transparent pixel as an empty cell.
  let pixels = [
    @moonbead.Pixel::solid(220, 40, 40),
    @moonbead.Pixel::solid(255, 255, 255),
    @moonbead.Pixel::solid(20, 20, 20),
    ({ r: 0, g: 0, b: 0, a: 0, } : @moonbead.Pixel),
    @moonbead.Pixel::solid(40, 60, 200),
    @moonbead.Pixel::solid(60, 170, 80),
    @moonbead.Pixel::solid(240, 210, 60),
    @moonbead.Pixel::solid(220, 40, 40),
  ]
  let pattern = @moonbead.quantize(pixels, 4, 2, 4, 2, palette)
  println(@moonbead.export_text(pattern, palette))
  println("Bead shopping list:")
  for entry in @moonbead.bead_counts(pattern, palette) {
    println("  \{entry.code}: \{entry.count}")
  }
  println("Total beads: \{@moonbead.total_beads(pattern)}")
}
