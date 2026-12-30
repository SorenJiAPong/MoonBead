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
  // Palette CSV: load a caller-maintained chart, report bad lines.
  let parsed = @moonbead.parse_palette_csv(
    "code,name,hex\nH1,white,#FFFFFF\nH7,black,#141414\nA1,red,#DC2828\n",
  )
  println(
    "CSV palette: \{parsed.colors.length()} colors, " +
    "\{parsed.rejected} rejected",
  )
  // Fidelity: how far the chart sits from the source colors.
  println(
    "Mean delta E vs source: \{@moonbead.mean_delta_e(pattern, palette, pixels)}",
  )
  // Mirror for iron-on transfer, crop empty margins for printing.
  let mirrored = pattern.flip_horizontal().crop_empty()
  println(
    "Mirrored+cropped: \{mirrored.width}x\{mirrored.height}, " +
    "\{@moonbead.total_beads(mirrored)} beads",
  )
  // Smart board: per-color positions for LED light-up, board fit.
  let groups = @moonbead.positions_by_color(pattern, palette)
  println("Smart board color groups: \{groups.length()}")
  for g in groups {
    println("  \{g.code}: \{g.positions.length()} positions")
  }
  println(@moonbead.board_fit_report(pattern))
  // Session: bead half today, save progress, resume tomorrow.
  let progress = @moonbead.mark_rows_done(@moonbead.new_progress(), 5)
  println(
    "Progress after top half: \{@moonbead.progress_ratio(pattern, palette, progress)}",
  )
  println(@moonbead.export_remaining_text(pattern, palette, progress))
  println("Save file:")
  println(@moonbead.export_progress(progress))
  // Anti-misread guides: one row spelled out, guided chart.
  println(@moonbead.row_guide(pattern, palette, 4))
  println(@moonbead.export_text_guided(pattern, palette, highlight_row=4))
  // Similar-color tray confusion warnings.
  let warnings = @moonbead.similar_color_warnings(pattern, palette)
  println("Similar-color warnings: \{warnings.length()}")
  for w in warnings {
    println("  \{w.code_a} vs \{w.code_b}: delta E \{w.delta_e}")
  }
  // SVG chart for browser viewing, generic chart scale, Bayer mode.
  println("SVG chart bytes: \{@moonbead.export_svg(pattern, palette).length()}")
  println("Generic chart entries: \{@moonbead.generic_full_palette().length()}")
  let bayer = @moonbead.quantize(
    pixels,
    12,
    10,
    12,
    10,
    palette,
    dither_mode=Bayer,
  )
  println("Bayer dither colors used: \{@moonbead.used_color_count(bayer)}")
  let fitted = @moonbead.resize_to_fit({ width: 12, height: 10, pixels, }, 6, 6)
  println("Resized to fit 6x6 board: \{fitted.width}x\{fitted.height}")
}
