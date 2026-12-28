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
