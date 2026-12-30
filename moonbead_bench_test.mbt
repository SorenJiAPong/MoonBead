///|
/// Benchmarks, run with `moon bench`. Inputs are built once outside
/// the timed closure so the numbers measure the library call, not
/// fixture construction.

///|
fn bench_gradient_pixels(
  width : Int32,
  height : Int32,
) -> Array[@moonbead.Pixel] {
  let pixels : Array[@moonbead.Pixel] = []
  for y in 0..<height {
    for x in 0..<width {
      pixels.push(
        @moonbead.Pixel::solid(
          x * 255 / max(1, width - 1),
          y * 255 / max(1, height - 1),
          (x + y) * 255 / max(1, width + height - 2),
        ),
      )
    }
  }
  pixels
}

///|
fn max(a : Int32, b : Int32) -> Int32 {
  if a > b {
    a
  } else {
    b
  }
}

///|
test "bench quantize 100x100 generic 240 palette" (it : @bench.T) {
  let pixels = bench_gradient_pixels(100, 100)
  let palette = @moonbead.generic_full_palette()
  it.bench(fn() {
    it.keep(@moonbead.quantize(pixels, 100, 100, 100, 100, palette))
  })
}

///|
test "bench quantize 100x100 demo palette bayer" (it : @bench.T) {
  let pixels = bench_gradient_pixels(100, 100)
  let palette = @moonbead.demo_palette()
  it.bench(fn() {
    it.keep(
      @moonbead.quantize(pixels, 100, 100, 100, 100, palette, dither_mode=Bayer),
    )
  })
}

///|
test "bench ciede2000 batch 10000" (it : @bench.T) {
  let a : @moonbead.Lab = { l: 50.0, a: 2.5, b: -30.0, }
  let b : @moonbead.Lab = { l: 55.0, a: -10.0, b: 20.0, }
  it.bench(fn() {
    let mut sum = 0.0
    for _ in 0..<10000 {
      sum += @moonbead.delta_e_2000(a, b)
    }
    it.keep(sum)
  })
}

///|
test "bench decode ppm 100x100" (it : @bench.T) {
  let pixels = bench_gradient_pixels(100, 100)
  let encoded = @moonbead.encode_ppm(pixels, 100, 100)
  it.bench(fn() { it.keep(@moonbead.decode_image(encoded)) })
}

///|
test "bench export svg 100x100" (it : @bench.T) {
  let pixels = bench_gradient_pixels(100, 100)
  let palette = @moonbead.demo_palette()
  let pattern = @moonbead.quantize(pixels, 100, 100, 100, 100, palette)
  it.bench(fn() { it.keep(@moonbead.export_svg(pattern, palette)) })
}
