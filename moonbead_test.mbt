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
  // Buffer shorter than the declared source size: empty pattern,
  // not an out-of-bounds crash (3 pixels claimed as 2x2, and as a
  // huge source whose width*height would overflow Int32).
  let short = @moonbead.quantize([one[0], one[0], one[0]], 2, 2, 2, 2, palette)
  inspect(short.width, content="0")
  inspect(short.cells.length(), content="0")
  let huge = @moonbead.quantize(one, 100000, 100000, 4, 4, palette)
  inspect(huge.width, content="0")
  inspect(huge.cells.length(), content="0")
  // Extra pixels beyond src_width*src_height are ignored.
  let extra = @moonbead.quantize([one[0], one[0]], 1, 1, 1, 1, palette)
  inspect(extra.cells[0], content="4") // A1 red
  // Pixel::solid clamps channels like Rgb::new.
  let clamped = @moonbead.Pixel::solid(300, -5, 128)
  inspect(clamped.r, content="255")
  inspect(clamped.g, content="0")
  inspect(clamped.b, content="128")
  inspect(clamped.a, content="255")
}

///|
test "hex parse and format roundtrip" {
  let c = @moonbead.parse_hex("#DC2828").unwrap()
  inspect(c.r, content="220")
  inspect(c.g, content="40")
  inspect(c.to_hex(), content="#DC2828")
  inspect(@moonbead.parse_hex("dc2828").unwrap().to_hex(), content="#DC2828")
  inspect(@moonbead.parse_hex("#12345") is None, content="true")
  inspect(@moonbead.parse_hex("#GGGGGG") is None, content="true")
  inspect(@moonbead.parse_hex("") is None, content="true")
}

///|
test "palette csv import export roundtrip" {
  let text = "code,name,hex\n# my chart\nH1,white,#FFFFFF\nH7,black,#141414\n" +
    "A1,,#DC2828\nBAD,line,nothex\nH1,dup,#000000\n\n"
  let parsed = @moonbead.parse_palette_csv(text)
  inspect(parsed.colors.length(), content="3")
  inspect(parsed.rejected, content="2")
  inspect(parsed.colors[0].code, content="H1")
  inspect(parsed.colors[2].name, content="")
  let again = @moonbead.parse_palette_csv(
    @moonbead.palette_to_csv(parsed.colors),
  )
  inspect(again.colors.length(), content="3")
  inspect(again.rejected, content="0")
  inspect(again.colors[1].rgb.to_hex(), content="#141414")
}

///|
test "pattern transforms preserve beads" {
  let palette = @moonbead.demo_palette()
  let p : @moonbead.Pattern = {
    width: 3,
    height: 2,
    cells: [0, -1, 4, 3, 4, -1],
  }
  inspect(p.code_at(palette, 2, 0), content="A1")
  inspect(p.code_at(palette, 1, 0), content="")
  inspect(p.cell_at(9, 9), content="-1")
  let fh = p.flip_horizontal()
  inspect(fh.cells[0], content="4")
  inspect(fh.flip_horizontal().cells[2], content="4")
  inspect(p.flip_vertical().flip_vertical().cells[0], content="0")
  let r = p.rotate90()
  inspect(r.width, content="2")
  inspect(r.height, content="3")
  inspect(r.rotate90().rotate90().rotate90().cells[0], content="0")
  inspect(@moonbead.total_beads(r), content="4")
  let padded : @moonbead.Pattern = {
    width: 4,
    height: 4,
    cells: [-1, -1, -1, -1, -1, 0, 4, -1, -1, 3, 3, -1, -1, -1, -1, -1],
  }
  let cropped = padded.crop_empty()
  inspect(cropped.width, content="2")
  inspect(cropped.height, content="2")
  inspect(@moonbead.total_beads(cropped), content="4")
  let empty : @moonbead.Pattern = {
    width: 2,
    height: 2,
    cells: [-1, -1, -1, -1],
  }
  inspect(empty.crop_empty().width, content="0")
}

///|
test "fidelity metrics" {
  let palette = @moonbead.demo_palette()
  let p : @moonbead.Pattern = { width: 2, height: 1, cells: [4, 3], }
  let exact = [
    @moonbead.Pixel::solid(220, 40, 40),
    @moonbead.Pixel::solid(20, 20, 20),
  ]
  inspect(
    approx(@moonbead.mean_delta_e(p, palette, exact), 0.0, 0.0001),
    content="true",
  )
  let off = [
    @moonbead.Pixel::solid(50, 90, 200),
    @moonbead.Pixel::solid(20, 20, 20),
  ]
  inspect(@moonbead.max_delta_e(p, palette, off) > 10.0, content="true")
  inspect(@moonbead.mean_delta_e(p, palette, []) < 0.0, content="true")
  // Hand-built patterns whose cells do not cover the declared grid
  // are rejected (-1.0), never scored partially or read out of bounds.
  let truncated : @moonbead.Pattern = { width: 2, height: 2, cells: [4], }
  let four = [
    @moonbead.Pixel::solid(220, 40, 40),
    @moonbead.Pixel::solid(220, 40, 40),
    @moonbead.Pixel::solid(220, 40, 40),
    @moonbead.Pixel::solid(220, 40, 40),
  ]
  inspect(
    @moonbead.mean_delta_e(truncated, palette, four) < 0.0,
    content="true",
  )
  inspect(@moonbead.max_delta_e(truncated, palette, four) < 0.0, content="true")
  let overlong : @moonbead.Pattern = { width: 1, height: 1, cells: [4, 3], }
  inspect(
    @moonbead.mean_delta_e(overlong, palette, [exact[0]]) < 0.0,
    content="true",
  )
  inspect(
    @moonbead.max_delta_e(overlong, palette, [exact[0]]) < 0.0,
    content="true",
  )
  let negative : @moonbead.Pattern = { width: -2, height: 1, cells: [], }
  inspect(@moonbead.mean_delta_e(negative, palette, []) < 0.0, content="true")
  // Half-zero declarations are inconsistent; only 0x0 is empty-valid.
  let half_zero : @moonbead.Pattern = { width: 0, height: 5, cells: [], }
  inspect(@moonbead.mean_delta_e(half_zero, palette, []) < 0.0, content="true")
  let zero : @moonbead.Pattern = { width: 0, height: 0, cells: [], }
  inspect(
    approx(@moonbead.max_delta_e(zero, palette, []), 0.0, 0.0001),
    content="true",
  )
  // No beads is a defined 0.0 for both metrics, not an error.
  let empty : @moonbead.Pattern = { width: 2, height: 1, cells: [-1, -1], }
  inspect(
    approx(@moonbead.mean_delta_e(empty, palette, exact), 0.0, 0.0001),
    content="true",
  )
  inspect(
    approx(@moonbead.max_delta_e(empty, palette, exact), 0.0, 0.0001),
    content="true",
  )
}

///|
/// Deterministic pseudo-random source (LCG) so property-style checks
/// run identically everywhere without a randomness dependency.
fn lcg_pixels(n : Int32, seed : Int32) -> Array[@moonbead.Pixel] {
  let out : Array[@moonbead.Pixel] = []
  let mut s = seed
  for _ in 0..<n {
    s = (s * 1103515245 + 12345) % 1073741824
    if s < 0 {
      s = -s
    }
    out.push(@moonbead.Pixel::solid(s % 256, s / 256 % 256, s / 65536 % 256))
  }
  out
}

///|
test "invariants on pseudo-random patterns" {
  let palette = @moonbead.demo_palette()
  for seed in [1, 42, 20261228] {
    let pixels = lcg_pixels(40 * 30, seed)
    let p = @moonbead.quantize(pixels, 40, 30, 40, 30, palette)
    // Counts sum to total beads; every cell is a valid palette index.
    let mut sum = 0
    for c in @moonbead.bead_counts(p, palette) {
      sum += c.count
    }
    inspect(sum, content="1200")
    inspect(@moonbead.total_beads(p), content="1200")
    // Limiting respects the cap and preserves bead count.
    let capped = @moonbead.limit_colors(p, palette, 6)
    inspect(@moonbead.used_color_count(capped) <= 6, content="true")
    inspect(@moonbead.total_beads(capped), content="1200")
    // Transforms preserve bead count and color usage.
    inspect(@moonbead.total_beads(p.rotate90()), content="1200")
    inspect(
      @moonbead.used_color_count(p.flip_horizontal()),
      content="\{@moonbead.used_color_count(p)}",
    )
    // Fidelity is finite and non-negative on matching grids.
    let mean = @moonbead.mean_delta_e(p, palette, pixels)
    inspect(mean >= 0.0 && mean < 100.0, content="true")
  }
}

///|
test "positions by color for smart board light-up" {
  let palette = @moonbead.demo_palette()
  // 3x2: H7 . A1 / A1 H7 H7  (indices into demo palette: H7=3, A1=4)
  let p : @moonbead.Pattern = {
    width: 3,
    height: 2,
    cells: [3, -1, 4, 4, 3, 3],
  }
  let groups = @moonbead.positions_by_color(p, palette)
  inspect(groups.length(), content="2")
  // Most-used first, matching bead_counts order.
  inspect(groups[0].code, content="H7")
  inspect(groups[0].positions.length(), content="3")
  inspect(groups[1].code, content="A1")
  inspect(groups[1].positions.length(), content="2")
  // Reading order, 1-based coordinates.
  inspect(groups[0].positions[0].0, content="1")
  inspect(groups[0].positions[0].1, content="1")
  inspect(groups[0].positions[1].0, content="2")
  inspect(groups[0].positions[1].1, content="2")
  inspect(groups[0].positions[2].0, content="3")
  inspect(groups[0].positions[2].1, content="2")
  // Invariant: counts sum to total beads, empty cell in no group.
  let mut sum = 0
  for g in groups {
    sum += g.positions.length()
  }
  inspect(sum, content="5")
  inspect(@moonbead.total_beads(p), content="5")
  // Single-color lookup; unused code lights nothing.
  inspect(@moonbead.positions_of(p, palette, "A1").length(), content="2")
  inspect(@moonbead.positions_of(p, palette, "H1").length(), content="0")
  // JSON export carries code, count and positions.
  let json = @moonbead.export_positions_json(p, palette)
  inspect(json.contains("\"code\": \"H7\""), content="true")
  inspect(json.contains("[1, 1]"), content="true")
  inspect(json.contains("\"count\": 3"), content="true")
}

///|
test "board fit 52 / 104 / split" {
  let small : @moonbead.Pattern = { width: 52, height: 52, cells: [], }
  let shop_max : @moonbead.Pattern = { width: 100, height: 100, cells: [], }
  let full : @moonbead.Pattern = { width: 104, height: 104, cells: [], }
  let over : @moonbead.Pattern = { width: 105, height: 60, cells: [], }
  let empty : @moonbead.Pattern = { width: 0, height: 0, cells: [], }
  inspect(
    @moonbead.board_fit_report(small),
    content="52x52: fits one 52x52 board",
  )
  inspect(
    @moonbead.board_fit_report(shop_max),
    content="100x100: fits one 104x104 smart board; on 52x52 boards needs 2x2",
  )
  inspect(
    @moonbead.board_fit_report(full).contains("104x104 smart board"),
    content="true",
  )
  inspect(
    @moonbead.board_fit_report(over).contains("larger than 104x104"),
    content="true",
  )
  inspect(@moonbead.boards_needed(shop_max, 52, 52).0, content="2")
  inspect(@moonbead.boards_needed(shop_max, 104, 104).0, content="1")
  inspect(@moonbead.boards_needed(over, 104, 104).0, content="2")
  inspect(@moonbead.boards_needed(empty, 52, 52).0, content="0")
}

///|
test "progress save restore and remaining list" {
  let palette = @moonbead.demo_palette()
  // 4x3: H7 A1 A1 .. / H7 H7 A1 H1 / H1 H1 A1 A1
  let p : @moonbead.Pattern = {
    width: 4,
    height: 3,
    cells: [3, 4, 4, -1, 3, 3, 4, 0, 0, 0, 4, 4],
  }
  inspect(@moonbead.total_beads(p), content="11")
  // Nothing done: everything remains, most-used first (A1 x5).
  let fresh = @moonbead.new_progress()
  inspect(@moonbead.remaining_total(p, palette, fresh), content="11")
  inspect(@moonbead.codes_by_usage(p, palette)[0], content="A1")
  // Finish H7 everywhere: 3 beads done, A1/H1 remain.
  let by_code = @moonbead.mark_code_done(fresh, "H7")
  inspect(@moonbead.remaining_total(p, palette, by_code), content="8")
  let left = @moonbead.remaining_counts(p, palette, by_code)
  inspect(left.length(), content="2")
  inspect(left[0].code, content="A1")
  inspect(left[0].count, content="5")
  // Re-marking is a no-op.
  let again = @moonbead.mark_code_done(by_code, "H7")
  inspect(again.done_codes.length(), content="1")
  // Finish top row instead: 3 beads in row 1.
  let by_rows = @moonbead.mark_rows_done(fresh, 1)
  inspect(@moonbead.remaining_total(p, palette, by_rows), content="8")
  // Row mark only moves forward.
  let back = @moonbead.mark_rows_done(by_rows, 0)
  inspect(back.done_through_row, content="1")
  // Combined: row 1 done + H1 done leaves A1 x3 (rows 2-3) only.
  let both = @moonbead.mark_code_done(by_rows, "H1")
  inspect(@moonbead.remaining_total(p, palette, both), content="5")
  // Ratio: 6 of 11 done.
  let ratio = @moonbead.progress_ratio(p, palette, both)
  inspect(ratio > 0.54 && ratio < 0.55, content="true")
  // Save / restore round-trip, unknown lines ignored.
  let save = @moonbead.export_progress(both)
  let restored = @moonbead.import_progress(save + "note tomorrow\n")
  inspect(restored.done_through_row, content="1")
  inspect(restored.done_codes.length(), content="1")
  inspect(restored.done_codes[0], content="H1")
  inspect(@moonbead.remaining_total(p, palette, restored), content="5")
  // Remaining checklist names unfinished colors only.
  let text = @moonbead.export_remaining_text(p, palette, both)
  inspect(text.contains("A1: 3 left"), content="true")
  inspect(text.contains("H7: 2 left"), content="true")
  inspect(text.contains("H1"), content="false")
  inspect(text.contains("Total left: 5"), content="true")
  // Everything done.
  let all = @moonbead.mark_rows_done(fresh, 3)
  inspect(@moonbead.remaining_total(p, palette, all), content="0")
  inspect(
    @moonbead.export_remaining_text(p, palette, all),
    content="All done: 0 beads left\n",
  )
}

///|
test "row and column guides prevent miscounting" {
  let palette = @moonbead.demo_palette()
  let p : @moonbead.Pattern = {
    width: 4,
    height: 3,
    cells: [3, 4, 4, -1, 3, 3, 4, 0, 0, 0, 4, 4],
  }
  inspect(
    @moonbead.row_guide(p, palette, 1),
    content="Row 1: H7 x1, A1 x2, .. x1",
  )
  inspect(@moonbead.row_guide(p, palette, 3), content="Row 3: H1 x2, A1 x2")
  inspect(@moonbead.column_guide(p, palette, 1), content="Col 1: H7 x2, H1 x1")
  inspect(@moonbead.row_guide(p, palette, 0), content="")
  inspect(@moonbead.row_guide(p, palette, 4), content="")
  inspect(@moonbead.column_guide(p, palette, 5), content="")
  // Guided chart: coordinates on all sides, current row marked.
  let chart = @moonbead.export_text_guided(p, palette, highlight_row=2)
  inspect(chart.contains(">>"), content="true")
  inspect(chart.contains("| 2"), content="true")
  // Header appears twice (top and bottom).
  let mut headers = 0
  for line in chart {
    if line == '1' {
      headers += 1
    }
  }
  inspect(headers >= 2, content="true")
}

///|
test "similar color warnings flag tray confusion" {
  // Two near-identical reds plus a distant black.
  let palette = [
    @moonbead.BeadColor::new("R1", "red a", @moonbead.Rgb::new(220, 40, 40)),
    @moonbead.BeadColor::new("R2", "red b", @moonbead.Rgb::new(224, 44, 42)),
    @moonbead.BeadColor::new("K1", "black", @moonbead.Rgb::new(20, 20, 20)),
    @moonbead.BeadColor::new("G1", "green", @moonbead.Rgb::new(60, 170, 80)),
  ]
  // R1 x2, R2 x1, K1 x1; G1 unused and must not be compared.
  let p : @moonbead.Pattern = { width: 4, height: 1, cells: [0, 0, 1, 2], }
  let warnings = @moonbead.similar_color_warnings(p, palette)
  inspect(warnings.length(), content="1")
  inspect(warnings[0].code_a, content="R1")
  inspect(warnings[0].code_b, content="R2")
  inspect(warnings[0].count_a, content="2")
  inspect(warnings[0].count_b, content="1")
  inspect(warnings[0].delta_e < 5.0, content="true")
  // A strict threshold clears the warning.
  let strict = @moonbead.similar_color_warnings(p, palette, threshold=0.1)
  inspect(strict.length(), content="0")
  // Usage order: R1 first.
  inspect(@moonbead.codes_by_usage(p, palette)[0], content="R1")
}

///|
test "achromatic delta e is lightness only" {
  // Grays have zero chroma: the hue terms must not blow up, and the
  // difference reduces to delta L scaled by the lightness weight.
  let d = @moonbead.delta_e_2000({ l: 50.0, a: 0.0, b: 0.0, }, {
    l: 60.0,
    a: 0.0,
    b: 0.0,
  })
  inspect(approx(d, 9.47, 0.01), content="true")
  // Gray against a chromatic color stays finite and positive.
  let mixed = @moonbead.delta_e_2000({ l: 50.0, a: 0.0, b: 0.0, }, {
    l: 50.0,
    a: 40.0,
    b: 0.0,
  })
  inspect(mixed > 0.0 && mixed < 100.0, content="true")
  // Hex formatting covers every digit, including 0/3/5/9/E.
  inspect(@moonbead.Rgb::new(3, 94, 144).to_hex(), content="#035E90")
}

///|
test "large chart export separators and empty cells" {
  let palette = @moonbead.demo_palette()
  // 12x12 chart crosses the every-10 separator in both directions;
  // two transparent cells must render as empty, not as a color.
  let cells : Array[Int32] = []
  for i in 0..<144 {
    cells.push(if i == 0 || i == 143 { -1 } else { 4 })
  }
  let p : @moonbead.Pattern = { width: 12, height: 12, cells, }
  let text = @moonbead.export_text(p, palette)
  inspect(text.contains("|"), content="true")
  inspect(text.contains(".."), content="true")
  inspect(text.contains("12"), content="true")
  let json = @moonbead.export_json(p, palette)
  inspect(json.contains("\"width\": 12"), content="true")
  inspect(json.contains("\"code\": \"\""), content="true")
  let guided = @moonbead.export_text_guided(p, palette, highlight_row=11)
  inspect(guided.contains("|"), content="true")
  inspect(guided.contains(">>"), content="true")
  inspect(@moonbead.total_beads(p), content="142")
}

///|
test "csv parser trims spaces and rejects malformed rows" {
  let parsed = @moonbead.parse_palette_csv(
    "code,name,hex\n" +
    " A1 , red , #DC2828 \n" +
    "B2,#00FF00\n" +
    "# a comment line\n" +
    "onlyonefield\n" +
    ",noname,#123456\n" +
    "C3,blue,#0000FF,extra\n" +
    "A1,duplicate,#111111\n",
  )
  // A1 (trimmed) and B2 (two-field form) survive; the other four
  // data rows are counted as rejected, never silently dropped.
  inspect(parsed.colors.length(), content="2")
  inspect(parsed.colors[0].code, content="A1")
  inspect(parsed.colors[1].code, content="B2")
  inspect(parsed.rejected, content="4")
}

///|
test "malformed progress save and empty pattern edges" {
  // A hand-edited or truncated save file must not lose the valid
  // lines around the garbage.
  let progress = @moonbead.import_progress(
    "moonbead-progress v1\nrows abc\nrows 3\ncode H1\ngarbage line here\n",
  )
  let save = @moonbead.export_progress(progress)
  inspect(save.contains("rows 3"), content="true")
  inspect(save.contains("code H1"), content="true")
  // Empty pattern: nothing to bead is fully done, fits no board,
  // and background removal is a no-op rather than a crash.
  let palette = @moonbead.demo_palette()
  let empty : @moonbead.Pattern = { width: 0, height: 0, cells: [], }
  inspect(
    approx(
      @moonbead.progress_ratio(empty, palette, @moonbead.new_progress()),
      1.0,
      0.000001,
    ),
    content="true",
  )
  inspect(
    match @moonbead.board_fit(empty) {
      NeedsSplit => true
      _ => false
    },
    content="true",
  )
  let cleaned = @moonbead.apply_background(empty, palette, RemoveBorder)
  inspect(cleaned.width, content="0")
  inspect(@moonbead.row_guide(empty, palette, 1), content="")
}

///|
test "similar warnings sorted and limiting to one color" {
  // Two close pairs: near-identical reds (smallest delta E, first)
  // and moderately close blues.
  let palette = [
    @moonbead.BeadColor::new("R1", "red a", @moonbead.Rgb::new(220, 40, 40)),
    @moonbead.BeadColor::new("R2", "red b", @moonbead.Rgb::new(221, 41, 40)),
    @moonbead.BeadColor::new("B1", "blue a", @moonbead.Rgb::new(40, 60, 200)),
    @moonbead.BeadColor::new("B2", "blue b", @moonbead.Rgb::new(52, 72, 208)),
  ]
  let p : @moonbead.Pattern = { width: 4, height: 1, cells: [0, 1, 2, 3], }
  let warnings = @moonbead.similar_color_warnings(p, palette, threshold=10.0)
  inspect(warnings.length() >= 2, content="true")
  inspect(warnings[0].code_a, content="R1")
  inspect(warnings[0].delta_e <= warnings[1].delta_e, content="true")
  // Limiting to a single color folds everything into one code and
  // keeps every bead; a cap above the used count changes nothing.
  let one = @moonbead.limit_colors(p, palette, 1)
  inspect(@moonbead.total_beads(one), content="4")
  inspect(one.cells[0] == one.cells[3], content="true")
  let unchanged = @moonbead.limit_colors(p, palette, 24)
  inspect(
    unchanged.cells[0] == 0 &&
    unchanged.cells[1] == 1 &&
    unchanged.cells[2] == 2 &&
    unchanged.cells[3] == 3,
    content="true",
  )
}

///|
test "robustness: inconsistent pattern, json escaping, csv quoting" {
  let palette = @moonbead.demo_palette()
  // Hand-built pattern whose cells do not cover the declared grid:
  // every reader must treat uncovered cells as empty, not crash.
  let short : @moonbead.Pattern = { width: 4, height: 4, cells: [0, 3], }
  inspect(short.cell_at(3, 3), content="-1")
  inspect(short.code_at(palette, 3, 3), content="")
  inspect(@moonbead.export_text(short, palette).contains(".."), content="true")
  inspect(
    @moonbead.export_json(short, palette).contains("\"total_beads\": 2"),
    content="true",
  )
  inspect(@moonbead.export_pages(short, palette, 2, 2).length(), content="4")
  inspect(
    @moonbead.apply_background(short, palette, RemoveBorder).cells.length(),
    content="2",
  )
  inspect(@moonbead.positions_by_color(short, palette).length(), content="2")
  inspect(@moonbead.row_guide(short, palette, 4).contains(".."), content="true")
  inspect(
    @moonbead.remaining_total(short, palette, @moonbead.new_progress()),
    content="2",
  )
  // Out-of-palette indices export as empty and do not inflate totals.
  let invalid : @moonbead.Pattern = { width: 2, height: 1, cells: [0, 999], }
  inspect(
    @moonbead.export_json(invalid, palette).contains("\"total_beads\": 1"),
    content="true",
  )
  // Codes with quotes/backslashes must not break JSON output.
  let tricky = [
    @moonbead.BeadColor::new(
      "H\"1\\",
      "white",
      @moonbead.Rgb::new(255, 255, 255),
    ),
  ]
  let one : @moonbead.Pattern = { width: 1, height: 1, cells: [0], }
  inspect(
    @moonbead.export_json(one, tricky).contains("H\\\"1\\\\"),
    content="true",
  )
  inspect(
    @moonbead.export_positions_json(one, tricky).contains("H\\\"1\\\\"),
    content="true",
  )
  // CSV names with commas/quotes round-trip through quoting.
  let named = [
    @moonbead.BeadColor::new(
      "H1",
      "light gray, \"cool\" tone",
      @moonbead.Rgb::new(192, 192, 192),
    ),
  ]
  let round = @moonbead.parse_palette_csv(@moonbead.palette_to_csv(named))
  inspect(round.rejected, content="0")
  inspect(round.colors[0].name, content="light gray, \"cool\" tone")
  let quoted = @moonbead.parse_palette_csv("H2,\"gray, warm\",#808080\n")
  inspect(quoted.colors[0].name, content="gray, warm")
  // Double-hash hex and absurd progress rows are rejected, not wrapped.
  inspect(@moonbead.parse_hex("##DC2828") is None, content="true")
  inspect(
    @moonbead.import_progress("rows 99999999999\n").done_through_row,
    content="0",
  )
  // Duplicate codes in a hand-built palette: cells counted once.
  let dup_palette = [
    @moonbead.BeadColor::new("H1", "white", @moonbead.Rgb::new(255, 255, 255)),
    @moonbead.BeadColor::new("H1", "white2", @moonbead.Rgb::new(250, 250, 250)),
  ]
  let dup_pattern : @moonbead.Pattern = { width: 2, height: 1, cells: [0, 1], }
  let groups = @moonbead.positions_by_color(dup_pattern, dup_palette)
  inspect(groups.length(), content="2")
  inspect(groups[0].positions.length(), content="1")
  inspect(groups[1].positions.length(), content="1")
  // Literal pixels with out-of-range channels clamp in quantize.
  let wild : Array[@moonbead.Pixel] = [{ r: 9999, g: -50, b: 40, a: 9999, }]
  let wild_pattern = @moonbead.quantize(wild, 1, 1, 1, 1, palette)
  inspect(wild_pattern.cells[0] >= 0, content="true")
}

///|
fn bytes_of(values : Array[Int32]) -> Bytes {
  let out : Array[Byte] = []
  for v in values {
    out.push(v.to_byte())
  }
  Bytes::from_array(out)
}

///|
fn bmp_header(
  width : Int32,
  height : Int32,
  bpp : Int32,
  data_len : Int32,
) -> Array[Int32] {
  // 54-byte BITMAPINFOHEADER file header, little-endian fields.
  let h = [66, 77]
  let file_size = 54 + data_len
  for i in 0..<4 {
    h.push(file_size / [1, 256, 65536, 16777216][i] % 256)
  }
  h.push(0)
  h.push(0)
  h.push(0)
  h.push(0)
  h.push(54)
  h.push(0)
  h.push(0)
  h.push(0)
  h.push(40)
  h.push(0)
  h.push(0)
  h.push(0)
  for v in [width, height] {
    // Two's complement bytes, computed per byte to stay in Int32.
    for i in 0..<4 {
      let shifted = if v < 0 {
        (v + 1) / [1, 256, 65536, 16777216][i]
      } else {
        v / [1, 256, 65536, 16777216][i]
      }
      let byte = if v < 0 { 255 + shifted % 256 } else { shifted % 256 }
      h.push(if byte > 255 { byte - 256 } else { byte })
    }
  }
  h.push(1)
  h.push(0)
  h.push(bpp % 256)
  h.push(bpp / 256)
  for _ in 0..<24 {
    h.push(0)
  }
  h
}

///|
test "ppm p6 binary decode" {
  let data = b"P6\n2 1\n255\n\xdc\x28\x28\x32\x5a\xc8"
  match @moonbead.decode_pnm(data) {
    Ok(img) => {
      inspect(img.width, content="2")
      inspect(img.height, content="1")
      inspect(img.pixels[0].r, content="220")
      inspect(img.pixels[0].a, content="255")
      inspect(img.pixels[1].b, content="200")
    }
    Err(_) => inspect(false, content="true")
  }
}

///|
test "ppm p3 ascii with comments and maxval scaling" {
  let data = b"P3 # a comment\n2 1 # dims\n100\n100 0 50  0 100 0\n"
  match @moonbead.decode_pnm(data) {
    Ok(img) => {
      inspect(img.pixels[0].r, content="255")
      inspect(img.pixels[0].b, content="128")
      inspect(img.pixels[1].g, content="255")
    }
    Err(_) => inspect(false, content="true")
  }
}

///|
test "pgm p5 and p2 grayscale decode" {
  match @moonbead.decode_pnm(b"P5\n2 1\n255\n\x00\xff") {
    Ok(img) => {
      inspect(img.pixels[0].r, content="0")
      inspect(img.pixels[1].g, content="255")
      inspect(img.pixels[1].b, content="255")
    }
    Err(_) => inspect(false, content="true")
  }
  match @moonbead.decode_pnm(b"P2\n1 1\n15\n15\n") {
    Ok(img) => inspect(img.pixels[0].r, content="255")
    Err(_) => inspect(false, content="true")
  }
}

///|
test "ppm 16-bit samples decode big-endian" {
  // maxval 65535, one red pixel: 0xFFFF, 0x0000, 0x8000 -> 255,0,128.
  let data = b"P6\n1 1\n65535\n\xff\xff\x00\x00\x80\x00"
  match @moonbead.decode_pnm(data) {
    Ok(img) => {
      inspect(img.pixels[0].r, content="255")
      inspect(img.pixels[0].g, content="0")
      inspect(img.pixels[0].b, content="128")
    }
    Err(_) => inspect(false, content="true")
  }
}

///|
test "pnm malformed input errors instead of crashing" {
  inspect(
    @moonbead.decode_pnm(b"P6\n2 2\n255\n\x01\x02") is Err(_),
    content="true",
  )
  inspect(@moonbead.decode_pnm(b"P1\n1 1\n0\n") is Err(_), content="true")
  inspect(
    @moonbead.decode_pnm(b"P3\n1 1\n10\n11 0 0\n") is Err(_),
    content="true",
  )
  inspect(@moonbead.decode_pnm(b"P3\n-2 1\n255\n") is Err(_), content="true")
  inspect(
    @moonbead.decode_pnm(b"P6\n99999 99999\n255\n") is Err(_),
    content="true",
  )
  inspect(
    @moonbead.decode_pnm(b"P6\n1 1\n0\n\x00\x00\x00") is Err(_),
    content="true",
  )
  inspect(@moonbead.decode_pnm(b"") is Err(_), content="true")
  match @moonbead.decode_pnm(b"P6\n2 2\n255\n\x01") {
    Err(e) => inspect(e.message().contains("truncated"), content="true")
    Ok(_) => inspect(false, content="true")
  }
}

///|
test "bmp 24-bit bottom-up decode with row padding" {
  // 2x2: top row red,green; bottom row blue,white. File stores the
  // bottom row first, BGR order, rows padded to 8 bytes.
  let raster = [
    255, 0, 0, 255, 255, 255, 0, 0, // bottom: blue, white
     0, 0, 255, 0, 255, 0, 0, 0, // top: red, green
  ]
  let data = bytes_of(bmp_header(2, 2, 24, raster.length()) + raster)
  match @moonbead.decode_bmp(data) {
    Ok(img) => {
      inspect(img.width, content="2")
      inspect(img.pixels[0].r, content="255") // top-left red
      inspect(img.pixels[1].g, content="255") // top-right green
      inspect(img.pixels[2].b, content="255") // bottom-left blue
      inspect(img.pixels[3].r, content="255") // bottom-right white
      inspect(img.pixels[0].a, content="255")
    }
    Err(_) => inspect(false, content="true")
  }
}

///|
test "bmp 32-bit top-down alpha and zero-alpha opaque" {
  // 1x2 top-down (negative height): half-transparent red, opaque blue.
  let raster = [0, 0, 255, 128, 255, 0, 0, 255]
  let data = bytes_of(bmp_header(1, -2, 32, raster.length()) + raster)
  match @moonbead.decode_bmp(data) {
    Ok(img) => {
      inspect(img.pixels[0].r, content="255")
      inspect(img.pixels[0].a, content="128")
      inspect(img.pixels[1].b, content="255")
      inspect(img.pixels[1].a, content="255")
    }
    Err(_) => inspect(false, content="true")
  }
  // Uniformly zero alpha means opaque, not invisible.
  let zero_alpha = [0, 0, 255, 0]
  let data2 = bytes_of(bmp_header(1, 1, 32, 4) + zero_alpha)
  match @moonbead.decode_bmp(data2) {
    Ok(img) => inspect(img.pixels[0].a, content="255")
    Err(_) => inspect(false, content="true")
  }
}

///|
test "bmp malformed input errors instead of crashing" {
  inspect(@moonbead.decode_bmp(b"BM") is Err(_), content="true")
  let short_raster = bytes_of(bmp_header(4, 4, 24, 3) + [0, 0, 0])
  inspect(@moonbead.decode_bmp(short_raster) is Err(_), content="true")
  let eight_bit = bytes_of(bmp_header(1, 1, 8, 4) + [0, 0, 0, 0])
  match @moonbead.decode_bmp(eight_bit) {
    Err(e) => inspect(e.message().contains("8-bit"), content="true")
    Ok(_) => inspect(false, content="true")
  }
  let compressed = bmp_header(1, 1, 24, 4) + [0, 0, 0, 0]
  compressed[30] = 1 // BI_RLE8
  inspect(@moonbead.decode_bmp(bytes_of(compressed)) is Err(_), content="true")
}

///|
test "decode_image sniffs format and rejects png" {
  inspect(
    @moonbead.decode_image(b"P6\n1 1\n255\n\x01\x02\x03") is Ok(_),
    content="true",
  )
  let png = bytes_of([137, 80, 78, 71, 13, 10, 26, 10])
  match @moonbead.decode_image(png) {
    Err(e) => inspect(e.message().contains("unsupported"), content="true")
    Ok(_) => inspect(false, content="true")
  }
}

///|
test "encode_ppm round-trips through decode" {
  let pixels = [
    @moonbead.Pixel::solid(220, 40, 40),
    @moonbead.Pixel::solid(1, 2, 3),
  ]
  let encoded = @moonbead.encode_ppm(pixels, 2, 1)
  match @moonbead.decode_pnm(encoded) {
    Ok(img) => {
      inspect(img.pixels[0].r, content="220")
      inspect(img.pixels[1].b, content="3")
    }
    Err(_) => inspect(false, content="true")
  }
  inspect(@moonbead.encode_ppm(pixels, 0, 1).length(), content="0")
  // Short buffer pads black instead of crashing.
  let padded = @moonbead.encode_ppm(pixels, 3, 1)
  match @moonbead.decode_pnm(padded) {
    Ok(img) => inspect(img.pixels[2].r, content="0")
    Err(_) => inspect(false, content="true")
  }
}

///|
test "resize box average exact values and alpha" {
  let pixels = [
    @moonbead.Pixel::solid(0, 0, 0),
    @moonbead.Pixel::solid(100, 100, 100),
    @moonbead.Pixel::solid(200, 200, 200),
    ({ r: 255, g: 255, b: 255, a: 0, } : @moonbead.Pixel),
  ]
  let one = @moonbead.resize_pixels(pixels, 2, 2, 1, 1)
  inspect(one.length(), content="1")
  inspect(one[0].r, content="139") // (0+100+200+255)/4 = 138.75
  inspect(one[0].a, content="191") // (255*3+0)/4 = 191.25
  inspect(@moonbead.resize_pixels(pixels, 2, 2, 0, 1).length(), content="0")
  inspect(@moonbead.resize_pixels(pixels, 4, 4, 1, 1).length(), content="0")
}

///|
test "resize nearest preserves pixel art exactly" {
  let pixels = [
    @moonbead.Pixel::solid(255, 0, 0),
    @moonbead.Pixel::solid(0, 255, 0),
    @moonbead.Pixel::solid(0, 0, 255),
    @moonbead.Pixel::solid(255, 255, 255),
  ]
  let same = @moonbead.resize_pixels(pixels, 2, 2, 2, 2, mode=Nearest)
  inspect(same[0].r, content="255")
  inspect(same[3].b, content="255")
  let big = @moonbead.resize_pixels(pixels, 2, 2, 4, 4, mode=Nearest)
  // No invented colors: every output pixel is a source pixel.
  for p in big {
    let known = (p.r == 255 && p.g == 0) ||
      (p.g == 255 && p.b == 0) ||
      (p.b == 255 && p.r == 0) ||
      (p.r == 255 && p.g == 255)
    inspect(known, content="true")
  }
  inspect(big[0].r, content="255")
  inspect(big[15].r, content="255")
}

///|
test "fit_grid preserves aspect and never upscales" {
  let (w1, h1) = @moonbead.fit_grid(400, 300, 100, 100)
  inspect(w1, content="100")
  inspect(h1, content="75")
  let (w2, h2) = @moonbead.fit_grid(300, 400, 100, 100)
  inspect(w2, content="75")
  inspect(h2, content="100")
  let (w3, h3) = @moonbead.fit_grid(50, 40, 100, 100)
  inspect(w3, content="50")
  inspect(h3, content="40")
  let (w4, h4) = @moonbead.fit_grid(1000, 10, 100, 100)
  inspect(w4, content="100")
  inspect(h4, content="1")
  let (w5, _) = @moonbead.fit_grid(0, 10, 100, 100)
  inspect(w5, content="0")
}

///|
test "resize_to_fit board pipeline and invalid input" {
  let pixels : Array[@moonbead.Pixel] = []
  for _ in 0..<(200 * 100) {
    pixels.push(@moonbead.Pixel::solid(200, 30, 30))
  }
  let img : @moonbead.DecodedImage = { width: 200, height: 100, pixels, }
  let fitted = @moonbead.resize_to_fit(img, 100, 100)
  inspect(fitted.width, content="100")
  inspect(fitted.height, content="50")
  inspect(fitted.pixels.length(), content="5000")
  inspect(fitted.pixels[0].r, content="200")
  let bad : @moonbead.DecodedImage = { width: 10, height: 10, pixels: [], }
  inspect(@moonbead.resize_to_fit(bad, 100, 100).width, content="0")
}

///|
test "bayer dithering deterministic texture, fs mode equals legacy" {
  let palette = [
    @moonbead.BeadColor::new("K", "black", @moonbead.Rgb::new(0, 0, 0)),
    @moonbead.BeadColor::new("W", "white", @moonbead.Rgb::new(255, 255, 255)),
  ]
  let pixels : Array[@moonbead.Pixel] = []
  for _ in 0..<(16 * 16) {
    pixels.push(@moonbead.Pixel::solid(128, 128, 128))
  }
  let plain = @moonbead.quantize(pixels, 16, 16, 16, 16, palette)
  let bayer = @moonbead.quantize(
    pixels,
    16,
    16,
    16,
    16,
    palette,
    dither_mode=Bayer,
  )
  let bayer2 = @moonbead.quantize(
    pixels,
    16,
    16,
    16,
    16,
    palette,
    dither_mode=Bayer,
  )
  inspect(bayer.cells == bayer2.cells, content="true")
  // Mid-gray: plain picks one side everywhere, Bayer mixes both.
  inspect(@moonbead.used_color_count(plain), content="1")
  inspect(@moonbead.used_color_count(bayer), content="2")
  let legacy = @moonbead.quantize(pixels, 16, 16, 16, 16, palette, dither=true)
  let fs_mode = @moonbead.quantize(
    pixels,
    16,
    16,
    16,
    16,
    palette,
    dither_mode=FloydSteinberg,
  )
  inspect(legacy.cells == fs_mode.cells, content="true")
}

///|
test "svg export structure codes guides escaping" {
  let palette = [
    @moonbead.BeadColor::new("H1", "white", @moonbead.Rgb::new(255, 255, 255)),
    @moonbead.BeadColor::new("A<&", "odd", @moonbead.Rgb::new(20, 20, 20)),
  ]
  let pattern : @moonbead.Pattern = {
    width: 12,
    height: 2,
    cells: [
      0, 1, -1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
    ],
  }
  let svg = @moonbead.export_svg(pattern, palette)
  inspect(svg.contains("<svg"), content="true")
  inspect(svg.contains("</svg>"), content="true")
  inspect(svg.contains(">H1<"), content="true")
  inspect(svg.contains("A&lt;&amp;"), content="true")
  inspect(svg.contains("#E53935"), content="true") // red guide lines
  inspect(svg.contains("#EEEEEE"), content="true") // empty cell
  inspect(svg.contains(">12<"), content="true") // column coordinate
  inspect(svg.contains("#FFFFFF"), content="true")
  let bare = @moonbead.export_svg(pattern, palette, show_codes=false)
  inspect(bare.contains(">H1<"), content="false")
}

///|
test "generic palette 216 websafe unique labeled generic" {
  let palette = @moonbead.generic_palette()
  inspect(palette.length(), content="216")
  inspect(palette[0].code, content="G001")
  inspect(palette[0].rgb.r, content="0")
  inspect(palette[215].code, content="G216")
  inspect(palette[215].rgb.r, content="255")
  inspect(palette[215].name.contains("generic"), content="true")
  let seen : Array[String] = []
  for entry in palette {
    inspect(seen.contains(entry.code), content="false")
    seen.push(entry.code)
  }
  // Pure red exists in the grid and maps to itself.
  inspect(
    @moonbead.nearest_code(palette, @moonbead.Rgb::new(255, 0, 0)).length() > 0,
    content="true",
  )
}

///|
test "gray and full generic palettes" {
  let gray = @moonbead.gray_palette()
  inspect(gray.length(), content="24")
  inspect(gray[0].code, content="GY00")
  inspect(gray[0].rgb.r, content="0")
  inspect(gray[23].code, content="GY23")
  inspect(gray[23].rgb.r, content="255")
  inspect(@moonbead.generic_full_palette().length(), content="240")
}

///|
test "end to end ppm to chart svg json counts agree" {
  // 4x2 PPM: red white black transparent-ish blue / green yellow red white
  let data = b"P6\n4 2\n255\n\xdc\x28\x28\xff\xff\xff\x14\x14\x14\x32\x5a\xc8\x3c\xaa\x50\xfa\xdc\x3c\xdc\x28\x28\xff\xff\xff"
  match @moonbead.decode_image(data) {
    Ok(img) => {
      let fitted = @moonbead.resize_to_fit(img, 100, 100)
      let palette = @moonbead.generic_full_palette()
      let pattern = @moonbead.quantize(
        fitted.pixels,
        fitted.width,
        fitted.height,
        fitted.width,
        fitted.height,
        palette,
      )
      inspect(@moonbead.total_beads(pattern), content="8")
      let counts = @moonbead.bead_counts(pattern, palette)
      let mut sum = 0
      for c in counts {
        sum += c.count
      }
      inspect(sum, content="8")
      inspect(
        @moonbead.export_json(pattern, palette).contains("\"total_beads\": 8"),
        content="true",
      )
      inspect(
        @moonbead.export_svg(pattern, palette).contains("<svg"),
        content="true",
      )
    }
    Err(_) => inspect(false, content="true")
  }
}
