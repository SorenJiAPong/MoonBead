///|
/// One input pixel. The core library takes a pixel matrix, not an image
/// file: decoding PNG/JPEG is the caller's job, which keeps this library
/// free of format dependencies and trivially testable.
pub(all) struct Pixel {
  r : Int32
  g : Int32
  b : Int32
  a : Int32
}

///|
/// An opaque pixel (alpha 255). Channels are clamped into 0-255,
/// matching `Rgb::new`, so out-of-range input cannot skew the
/// area average in `quantize`.
pub fn Pixel::solid(r : Int32, g : Int32, b : Int32) -> Pixel {
  { r: clamp255(r), g: clamp255(g), b: clamp255(b), a: 255, }
}

///|
/// A quantized bead pattern: `cells` is row-major, one entry per grid cell,
/// holding the palette index or -1 for an empty (transparent) cell.
pub(all) struct Pattern {
  width : Int32
  height : Int32
  cells : Array[Int32]
}

///|
/// Dithering strategy for `quantize`.
pub(all) enum DitherMode {
  /// No dithering: each cell independently maps to its nearest
  /// chart color. Cleanest for flat cartoon-style artwork.
  NoDither
  /// Floyd-Steinberg error diffusion: quantization error is pushed
  /// into not-yet-processed neighbors, smoothing gradients at the
  /// cost of speckle.
  FloydSteinberg
  /// Bayer 4x4 ordered dithering: a fixed threshold pattern offsets
  /// each cell before mapping. Fully deterministic and spatially
  /// regular — the speckle forms a stable texture instead of
  /// wandering, which some crafters prefer on large flat areas.
  Bayer
}

///|
/// Quantize a pixel matrix onto a bead grid.
///
/// Each grid cell averages the source pixels it covers (area average);
/// cells whose average alpha is below 128 become empty (-1). When
/// `dither` is true (or `dither_mode` selects a strategy),
/// dithering is applied in sRGB space before nearest-color mapping,
/// which smooths gradients at the cost of speckle. Dithering is off
/// by default: flat cartoon-style artwork usually looks cleaner
/// without it. The legacy `dither=true` means Floyd-Steinberg and
/// takes precedence over `dither_mode`.
///
/// `pixels` must hold at least `src_width * src_height` entries
/// (row-major); a short buffer or non-positive dimension yields an
/// empty 0x0 pattern instead of an out-of-bounds crash, matching how
/// `mean_delta_e` reports size mismatches rather than guessing.
///
/// Example:
///   let pattern = @moonbead.quantize(pixels, 1200, 1000, 100, 83, palette)
///   // pattern.width == 100, cells hold palette indices or -1
pub fn quantize(
  pixels : Array[Pixel],
  src_width : Int32,
  src_height : Int32,
  grid_width : Int32,
  grid_height : Int32,
  palette : Array[BeadColor],
  dither~ : Bool = false,
  dither_mode~ : DitherMode = NoDither,
) -> Pattern {
  let mode = if dither { FloydSteinberg } else { dither_mode }
  let cells : Array[Int32] = []
  if src_width <= 0 || src_height <= 0 || grid_width <= 0 || grid_height <= 0 {
    return { width: 0, height: 0, cells, }
  }
  // Reject a buffer too short for the declared source size. Written
  // as a division so huge dimensions cannot overflow the product.
  if src_height > pixels.length() / src_width {
    return { width: 0, height: 0, cells, }
  }
  // Area-average each cell into floating point RGB + alpha.
  let work_r : Array[Double] = []
  let work_g : Array[Double] = []
  let work_b : Array[Double] = []
  let work_a : Array[Double] = []
  for gy in 0..<grid_height {
    let y0 = gy * src_height / grid_height
    let y1 = max_int(y0 + 1, (gy + 1) * src_height / grid_height)
    for gx in 0..<grid_width {
      let x0 = gx * src_width / grid_width
      let x1 = max_int(x0 + 1, (gx + 1) * src_width / grid_width)
      let mut sr = 0.0
      let mut sg = 0.0
      let mut sb = 0.0
      let mut sa = 0.0
      let mut n = 0.0
      for y in y0..<min_int(y1, src_height) {
        for x in x0..<min_int(x1, src_width) {
          let p = pixels[y * src_width + x]
          // Clamp like Pixel::solid/Rgb::new: struct literals can
          // carry out-of-range channels that would skew the average.
          sr += clamp255(p.r).to_double()
          sg += clamp255(p.g).to_double()
          sb += clamp255(p.b).to_double()
          sa += clamp255(p.a).to_double()
          n += 1.0
        }
      }
      if n == 0.0 {
        n = 1.0
      }
      work_r.push(sr / n)
      work_g.push(sg / n)
      work_b.push(sb / n)
      work_a.push(sa / n)
    }
  }
  // Nearest-color cache keyed by packed RGB. Flat artwork reuses the
  // same averaged colors across thousands of cells; without the cache
  // every cell pays a full CIEDE2000 scan over the whole chart.
  // Dithering perturbs colors per cell, so the cache simply misses
  // more often there; results are identical either way.
  let cache_keys : Array[Int32] = []
  let cache_vals : Array[Int32] = []
  for gy in 0..<grid_height {
    for gx in 0..<grid_width {
      let i = gy * grid_width + gx
      if work_a[i] < 128.0 {
        cells.push(-1)
        continue
      }
      let offset = match mode {
        Bayer => bayer_offset(gx, gy)
        _ => 0.0
      }
      let rgb = Rgb::new(
        round_clamp(work_r[i] + offset),
        round_clamp(work_g[i] + offset),
        round_clamp(work_b[i] + offset),
      )
      let key = rgb.r * 65536 + rgb.g * 256 + rgb.b
      let mut idx = -2
      for k in 0..<cache_keys.length() {
        if cache_keys[k] == key {
          idx = cache_vals[k]
          break
        }
      }
      if idx == -2 {
        idx = nearest_index(palette, rgb.to_lab())
        cache_keys.push(key)
        cache_vals.push(idx)
      }
      cells.push(idx)
      if mode is FloydSteinberg && idx >= 0 {
        let chosen = palette[idx].rgb
        let er = work_r[i] - chosen.r.to_double()
        let eg = work_g[i] - chosen.g.to_double()
        let eb = work_b[i] - chosen.b.to_double()
        diffuse(
          work_r,
          work_g,
          work_b,
          grid_width,
          grid_height,
          gx + 1,
          gy,
          er,
          eg,
          eb,
          7.0 / 16.0,
        )
        diffuse(
          work_r,
          work_g,
          work_b,
          grid_width,
          grid_height,
          gx - 1,
          gy + 1,
          er,
          eg,
          eb,
          3.0 / 16.0,
        )
        diffuse(
          work_r,
          work_g,
          work_b,
          grid_width,
          grid_height,
          gx,
          gy + 1,
          er,
          eg,
          eb,
          5.0 / 16.0,
        )
        diffuse(
          work_r,
          work_g,
          work_b,
          grid_width,
          grid_height,
          gx + 1,
          gy + 1,
          er,
          eg,
          eb,
          1.0 / 16.0,
        )
      }
    }
  }
  { width: grid_width, height: grid_height, cells, }
}

///|
fn diffuse(
  work_r : Array[Double],
  work_g : Array[Double],
  work_b : Array[Double],
  width : Int32,
  height : Int32,
  x : Int32,
  y : Int32,
  er : Double,
  eg : Double,
  eb : Double,
  factor : Double,
) -> Unit {
  if x >= 0 && x < width && y >= 0 && y < height {
    let i = y * width + x
    work_r[i] = work_r[i] + er * factor
    work_g[i] = work_g[i] + eg * factor
    work_b[i] = work_b[i] + eb * factor
  }
}

///|
fn round_clamp(v : Double) -> Int32 {
  let r = (v + 0.5).floor().to_int()
  if r < 0 {
    0
  } else if r > 255 {
    255
  } else {
    r
  }
}

///|
fn min_int(a : Int32, b : Int32) -> Int32 {
  if a < b {
    a
  } else {
    b
  }
}

///|
fn max_int(a : Int32, b : Int32) -> Int32 {
  if a > b {
    a
  } else {
    b
  }
}

///|
/// Bayer 4x4 ordered-dither offset for a cell, in sRGB units. The
/// threshold matrix is the classic recursive Bayer pattern; the
/// offset spans roughly -28..+28 so a mid-gray cell against a
/// black/white chart alternates in a regular texture while colors
/// already on the chart (error well under the offset range) stay
/// put in most cells. Same input always yields the same offset:
/// no randomness anywhere in the pipeline.
fn bayer_offset(x : Int32, y : Int32) -> Double {
  let matrix = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
  let rank = matrix[y % 4 * 4 + x % 4].to_double()
  (rank / 15.0 - 0.5) * 56.0
}
