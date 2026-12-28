///|
fn approx(a : Double, b : Double, tol : Double) -> Bool {
  (a - b).abs() <= tol
}

///|
test "srgb to lab known values" {
  let white = @moonbead.Rgb::new(255, 255, 255).to_lab()
  inspect(approx(white.l, 100.0, 0.01), content="true")
  inspect(approx(white.a, 0.0, 0.05), content="true")
  inspect(approx(white.b, 0.0, 0.05), content="true")
  let red = @moonbead.Rgb::new(255, 0, 0).to_lab()
  inspect(approx(red.l, 53.24, 0.05), content="true")
  inspect(approx(red.a, 80.09, 0.05), content="true")
  inspect(approx(red.b, 67.20, 0.05), content="true")
  let blue = @moonbead.Rgb::new(0, 0, 255).to_lab()
  inspect(approx(blue.l, 32.30, 0.05), content="true")
  inspect(approx(blue.a, 79.19, 0.1), content="true")
  inspect(approx(blue.b, -107.86, 0.1), content="true")
}

///|
test "ciede2000 sharma reference pairs" {
  // Sharma, Wu & Dalal (2005) supplementary test data, pairs 1-3.
  let d1 = @moonbead.delta_e_2000({ l: 50.0, a: 2.6772, b: -79.7751, }, {
    l: 50.0,
    a: 0.0,
    b: -82.7485,
  })
  inspect(approx(d1, 2.0425, 0.0001), content="true")
  let d2 = @moonbead.delta_e_2000({ l: 50.0, a: 3.1571, b: -77.2803, }, {
    l: 50.0,
    a: 0.0,
    b: -82.7485,
  })
  inspect(approx(d2, 2.8615, 0.0001), content="true")
  let d3 = @moonbead.delta_e_2000({ l: 50.0, a: 2.8361, b: -74.0200, }, {
    l: 50.0,
    a: 0.0,
    b: -82.7485,
  })
  inspect(approx(d3, 3.4412, 0.0001), content="true")
  // Identical colors differ by zero; the metric is symmetric.
  let same = @moonbead.delta_e_2000({ l: 40.0, a: 10.0, b: -5.0, }, {
    l: 40.0,
    a: 10.0,
    b: -5.0,
  })
  inspect(approx(same, 0.0, 0.000001), content="true")
  let ab = @moonbead.delta_e_2000({ l: 60.0, a: -20.0, b: 30.0, }, {
    l: 55.0,
    a: 15.0,
    b: -10.0,
  })
  let ba = @moonbead.delta_e_2000({ l: 55.0, a: 15.0, b: -10.0, }, {
    l: 60.0,
    a: -20.0,
    b: 30.0,
  })
  inspect(approx(ab, ba, 0.000001), content="true")
}

///|
test "nearest color mapping is deterministic" {
  let palette = @moonbead.demo_palette()
  inspect(
    @moonbead.nearest_code(palette, @moonbead.Rgb::new(255, 255, 255)),
    content="H1",
  )
  inspect(
    @moonbead.nearest_code(palette, @moonbead.Rgb::new(10, 10, 10)),
    content="H7",
  )
  inspect(
    @moonbead.nearest_code(palette, @moonbead.Rgb::new(230, 30, 30)),
    content="A1",
  )
  inspect(@moonbead.nearest_code([], @moonbead.Rgb::new(0, 0, 0)), content="")
}

///|
test "palette subset constraint" {
  let palette = @moonbead.demo_palette()
  let owned = @moonbead.palette_subset(palette, ["H1", "H7", "ZZ"])
  inspect(owned.length(), content="2")
  // Pure red must fall back to black or white when only those are owned.
  let code = @moonbead.nearest_code(owned, @moonbead.Rgb::new(230, 30, 30))
  inspect(code == "H1" || code == "H7", content="true")
}

///|
test "quantize, transparency and statistics conservation" {
  let palette = @moonbead.demo_palette()
  // 4x2 source: white, black, transparent, red / red, red, black, white.
  let pixels = [
    @moonbead.Pixel::solid(255, 255, 255),
    @moonbead.Pixel::solid(10, 10, 10),
    { r: 0, g: 0, b: 0, a: 0, },
    @moonbead.Pixel::solid(230, 30, 30),
    @moonbead.Pixel::solid(230, 30, 30),
    @moonbead.Pixel::solid(230, 30, 30),
    @moonbead.Pixel::solid(10, 10, 10),
    @moonbead.Pixel::solid(255, 255, 255),
  ]
  let pattern = @moonbead.quantize(pixels, 4, 2, 4, 2, palette)
  inspect(pattern.width, content="4")
  inspect(pattern.cells[2], content="-1")
  inspect(@moonbead.total_beads(pattern), content="7")
  let counts = @moonbead.bead_counts(pattern, palette)
  let mut sum = 0
  for c in counts {
    sum += c.count
  }
  inspect(sum, content="7")
  inspect(counts[0].code, content="A1")
  inspect(counts[0].count, content="3")
  let (w_cm, h_cm) = @moonbead.finished_size_cm(pattern, 2.6)
  inspect(approx(w_cm, 1.04, 0.001), content="true")
  inspect(approx(h_cm, 0.52, 0.001), content="true")
}

///|
test "dithering changes gradient mapping but stays in palette" {
  let palette = @moonbead.palette_subset(@moonbead.demo_palette(), ["H1", "H7"])
  // Mid-gray 8x1 strip: without dithering every cell maps the same way;
  // with dithering the error diffusion must mix black and white.
  let pixels : Array[@moonbead.Pixel] = []
  for _ in 0..<8 {
    pixels.push(@moonbead.Pixel::solid(128, 128, 128))
  }
  let plain = @moonbead.quantize(pixels, 8, 1, 8, 1, palette)
  let dithered = @moonbead.quantize(pixels, 8, 1, 8, 1, palette, dither=true)
  let mut plain_kinds = 0
  let seen_plain : Array[Int32] = []
  for cell in plain.cells {
    if !seen_plain.contains(cell) {
      seen_plain.push(cell)
      plain_kinds += 1
    }
  }
  let mut dither_kinds = 0
  let seen_dither : Array[Int32] = []
  for cell in dithered.cells {
    inspect(cell >= 0 && cell < palette.length(), content="true")
    if !seen_dither.contains(cell) {
      seen_dither.push(cell)
      dither_kinds += 1
    }
  }
  inspect(plain_kinds, content="1")
  inspect(dither_kinds, content="2")
}

///|
test "export formats carry coordinates and codes" {
  let palette = @moonbead.demo_palette()
  let pixels = [
    @moonbead.Pixel::solid(255, 255, 255),
    @moonbead.Pixel::solid(230, 30, 30),
  ]
  let pattern = @moonbead.quantize(pixels, 2, 1, 2, 1, palette)
  let json = @moonbead.export_json(pattern, palette)
  inspect(json.contains("\"total_beads\": 2"), content="true")
  inspect(json.contains("\"x\": 1, \"y\": 1, \"code\": \"H1\""), content="true")
  inspect(json.contains("\"x\": 2, \"y\": 1, \"code\": \"A1\""), content="true")
  let text = @moonbead.export_text(pattern, palette)
  inspect(text.contains("H1"), content="true")
  inspect(text.contains("A1"), content="true")
}

///|
test "lab known values for remaining primaries" {
  // Standard sRGB -> CIELAB (D65) reference values.
  let green = @moonbead.Rgb::new(0, 255, 0).to_lab()
  inspect(approx(green.l, 87.73, 0.05), content="true")
  inspect(approx(green.a, -86.18, 0.1), content="true")
  inspect(approx(green.b, 83.18, 0.1), content="true")
  let yellow = @moonbead.Rgb::new(255, 255, 0).to_lab()
  inspect(approx(yellow.l, 97.14, 0.05), content="true")
  inspect(approx(yellow.a, -21.56, 0.1), content="true")
  inspect(approx(yellow.b, 94.48, 0.1), content="true")
  let black = @moonbead.Rgb::new(0, 0, 0).to_lab()
  inspect(approx(black.l, 0.0, 0.01), content="true")
  // Out-of-range channels clamp instead of producing nonsense.
  let clamped = @moonbead.Rgb::new(300, -5, 128)
  inspect(clamped.r, content="255")
  inspect(clamped.g, content="0")
}

///|
test "cross-brand code translation" {
  let refs = @moonbead.demo_cross_refs()
  inspect(@moonbead.cross_code(refs, "MARD", "H7", "COCO"), content="C02")
  inspect(@moonbead.cross_code(refs, "COCO", "C02", "MARD"), content="H7")
  // Same brand returns the code itself when it exists.
  inspect(@moonbead.cross_code(refs, "MARD", "H1", "MARD"), content="H1")
  // No equivalent in target brand: empty, never a guessed substitute.
  inspect(@moonbead.cross_code(refs, "MARD", "H1", "Panpan"), content="")
  // Unknown code / empty table.
  inspect(@moonbead.cross_code(refs, "MARD", "ZZ", "COCO"), content="")
  inspect(@moonbead.cross_code([], "MARD", "H1", "COCO"), content="")
  inspect(@moonbead.canonical_code(refs, "COCO", "C03"), content="A1")
  inspect(@moonbead.canonical_code(refs, "COCO", "ZZ"), content="")
  inspect(@moonbead.brand_coverage(refs, "COCO"), content="3")
  inspect(@moonbead.brand_coverage(refs, "Panpan"), content="1")
  inspect(@moonbead.ref_brands(refs).length(), content="5")
}

///|
test "background modes: border flood fill preserves enclosed color" {
  let palette = @moonbead.demo_palette()
  // 5x5: white border, black ring, white center enclosed by the ring.
  // Removing the border background must empty the border only; the
  // enclosed white center is not reachable from the edge.
  let w = 0 // H1 white index in demo palette
  let k = 3 // H7 black index
  let pattern : @moonbead.Pattern = {
    width: 5,
    height: 5,
    cells: [
      w, w, w, w, w, w, k, k, k, w, w, k, w, k, w, w, k, k, k, w, w, w, w, w, w,
    ],
  }
  let removed = @moonbead.apply_background(pattern, palette, RemoveBorder)
  inspect(removed.cells[0], content="-1")
  inspect(removed.cells[4], content="-1")
  inspect(removed.cells[12], content="0") // enclosed center survives
  inspect(@moonbead.total_beads(removed), content="9")
  // Input pattern is untouched.
  inspect(pattern.cells[0], content="0")
  // KeepAll / TransparentEmpty are explicit no-ops.
  let kept = @moonbead.apply_background(pattern, palette, KeepAll)
  inspect(@moonbead.total_beads(kept), content="25")
  // FillEmpty fills only empty cells; bad index is a no-op.
  let filled = @moonbead.apply_background(
    removed,
    palette,
    FillEmpty,
    fill_index=3,
  )
  inspect(@moonbead.total_beads(filled), content="25")
  inspect(filled.cells[0], content="3")
  let unfilled = @moonbead.apply_background(
    removed,
    palette,
    FillEmpty,
    fill_index=99,
  )
  inspect(@moonbead.total_beads(unfilled), content="9")
  // All-empty and single-cell patterns do not crash.
  let empty : @moonbead.Pattern = {
    width: 2,
    height: 2,
    cells: [-1, -1, -1, -1],
  }
  inspect(
    @moonbead.total_beads(
      @moonbead.apply_background(empty, palette, RemoveBorder),
    ),
    content="0",
  )
  let single : @moonbead.Pattern = { width: 1, height: 1, cells: [3], }
  inspect(
    @moonbead.total_beads(
      @moonbead.apply_background(single, palette, RemoveBorder),
    ),
    content="0",
  )
}

///|
test "color limiting merges closest colors deterministically" {
  let palette = @moonbead.demo_palette()
  // Pattern using white, light gray, dark gray, black, red.
  let pattern : @moonbead.Pattern = {
    width: 6,
    height: 1,
    cells: [0, 1, 2, 3, 4, -1],
  }
  inspect(@moonbead.used_color_count(pattern), content="5")
  // Cap above current count: unchanged.
  let same = @moonbead.limit_colors(pattern, palette, 24)
  inspect(@moonbead.used_color_count(same), content="5")
  inspect(same.cells[4], content="4")
  // Cap to 2: grays fold into neighbors, red/black/white survive longest;
  // empty cell stays empty and total beads are conserved.
  let limited = @moonbead.limit_colors(pattern, palette, 2)
  inspect(@moonbead.used_color_count(limited), content="2")
  inspect(limited.cells[5], content="-1")
  inspect(@moonbead.total_beads(limited), content="5")
  // Cap to 1 and invalid cap both yield a single color.
  inspect(
    @moonbead.used_color_count(@moonbead.limit_colors(pattern, palette, 1)),
    content="1",
  )
  inspect(
    @moonbead.used_color_count(@moonbead.limit_colors(pattern, palette, 0)),
    content="1",
  )
  // Deterministic: same input, same output.
  let again = @moonbead.limit_colors(pattern, palette, 2)
  for i in 0..<6 {
    inspect(again.cells[i] == limited.cells[i], content="true")
  }
  // Empty pattern stays empty.
  let empty : @moonbead.Pattern = { width: 2, height: 1, cells: [-1, -1], }
  inspect(
    @moonbead.used_color_count(@moonbead.limit_colors(empty, palette, 1)),
    content="0",
  )
}

///|
test "paginated export keeps global coordinates" {
  let palette = @moonbead.demo_palette()
  // 100x76 chart on 52x52 pegboards -> 2x2 = 4 pages.
  let cells : Array[Int32] = []
  for _ in 0..<(100 * 76) {
    cells.push(0)
  }
  let pattern : @moonbead.Pattern = { width: 100, height: 76, cells, }
  let pages = @moonbead.export_pages(pattern, palette, 52, 52)
  inspect(pages.length(), content="4")
  inspect(pages[0].contains("Page 1/4"), content="true")
  inspect(pages[0].contains("cols 1-52 rows 1-52"), content="true")
  inspect(pages[3].contains("Page 4/4"), content="true")
  inspect(pages[3].contains("cols 53-100 rows 53-76"), content="true")
  // Global coordinates: last page shows column 100, not a renumbered 48.
  inspect(pages[3].contains("100"), content="true")
  // Exact fit is one page; oversized page is one page; empty is none.
  let small : @moonbead.Pattern = {
    width: 4,
    height: 3,
    cells: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
  }
  inspect(@moonbead.export_pages(small, palette, 4, 3).length(), content="1")
  inspect(@moonbead.export_pages(small, palette, 52, 52).length(), content="1")
  inspect(@moonbead.export_pages(small, palette, 0, 0).length(), content="1")
  let empty : @moonbead.Pattern = { width: 0, height: 0, cells: [], }
  inspect(@moonbead.export_pages(empty, palette, 52, 52).length(), content="0")
}

///|
test "quantize edge cases" {
  let palette = @moonbead.demo_palette()
  // Degenerate dimensions yield an empty pattern, not a crash.
  let none = @moonbead.quantize([], 0, 0, 4, 4, palette)
  inspect(none.width, content="0")
  inspect(@moonbead.total_beads(none), content="0")
  // Upscaling: 1x1 source onto a 3x3 grid fills every cell.
  let one = [@moonbead.Pixel::solid(230, 30, 30)]
  let up = @moonbead.quantize(one, 1, 1, 3, 3, palette)
  inspect(@moonbead.total_beads(up), content="9")
  inspect(up.cells[4], content="4") // A1 red
  // Fully transparent source yields all-empty cells.
  let ghost : Array[@moonbead.Pixel] = [{ r: 255, g: 0, b: 0, a: 0, }]
  let g = @moonbead.quantize(ghost, 1, 1, 2, 2, palette)
  inspect(@moonbead.total_beads(g), content="0")
  // Empty palette: cells become -1 via nearest_index, no crash.
  let nopal = @moonbead.quantize(one, 1, 1, 1, 1, [])
  inspect(nopal.cells[0], content="-1")
}
