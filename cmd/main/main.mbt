///|
/// Demo: quantize a small built-in pixel matrix (a heart on white) into a
/// bead pattern and print the coordinate chart plus the bead shopping list.
/// Run with: moon run cmd/main
fn main {
  let palette = @moonbead.demo_palette()
  // 12x10 source image drawn with characters: . white, R red, P pink,
  // K black outline. Kept tiny so the whole pipeline is visible at once.
  let rows = [
    "............", "..KK....KK..", ".KRRK..KRRK.", "KRRRRKKRRRRK", "KRPRRRRRRPRK",
    ".KRRRRRRRRK.", "..KRRRRRRK..", "...KRRRRK...", "....KRRK....", ".....KK.....",
  ]
  let pixels : Array[@moonbead.Pixel] = []
  for row in rows {
    for ch in row {
      match ch {
        'R' => pixels.push(@moonbead.Pixel::solid(220, 40, 40))
        'P' => pixels.push(@moonbead.Pixel::solid(245, 160, 180))
        'K' => pixels.push(@moonbead.Pixel::solid(20, 20, 20))
        _ => pixels.push(@moonbead.Pixel::solid(255, 255, 255))
      }
    }
  }
  let pattern = @moonbead.quantize(pixels, 12, 10, 12, 10, palette)
  println("MoonBead demo: 12x10 heart pattern")
  println(@moonbead.export_text(pattern, palette))
  println("Bead shopping list:")
  for c in @moonbead.bead_counts(pattern, palette) {
    println("  \{c.code}: \{c.count}")
  }
  let (w_cm, h_cm) = @moonbead.finished_size_cm(pattern, 2.6)
  println("Total beads: \{@moonbead.total_beads(pattern)}")
  println("Finished size (2.6mm beads): \{w_cm} x \{h_cm} cm")
  // Background choice: same chart, border background removed.
  let no_bg = @moonbead.apply_background(pattern, palette, RemoveBorder)
  println(
    "Beads with border background removed: \{@moonbead.total_beads(no_bg)}",
  )
  // Color limiting: cap the chart at 3 colors.
  let limited = @moonbead.limit_colors(pattern, palette, 3)
  println(
    "Colors used: \{@moonbead.used_color_count(pattern)} -> " +
    "\{@moonbead.used_color_count(limited)} after limiting to 3",
  )
  // Cross-brand translation through the (illustrative) demo table.
  let refs = @moonbead.demo_cross_refs()
  println(
    "MARD H7 in COCO codes (demo table): " +
    @moonbead.cross_code(refs, "MARD", "H7", "COCO"),
  )
  // Pegboard pagination: 6x5 pages over the 12x10 chart.
  let pages = @moonbead.export_pages(pattern, palette, 6, 5)
  println("Pegboard pages at 6x5: \{pages.length()}")
  println(pages[0])
}
