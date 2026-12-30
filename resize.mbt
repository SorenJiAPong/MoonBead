///|
/// How `resize_pixels` maps source pixels onto the target grid.
pub(all) enum ResizeMode {
  /// Average every source pixel a target cell covers. Best for
  /// downscaling photos: no detail is dropped, colors stay true.
  BoxAverage
  /// Take the single source pixel nearest each target cell center.
  /// Best for pixel art, where averaging would blur the hard edges
  /// and invent colors that are not in the source.
  Nearest
}

///|
/// Resize a pixel matrix to `target_width` x `target_height`,
/// returning a new row-major matrix of exactly that size. Alpha is
/// averaged (box) or copied (nearest) along with color, so
/// transparent regions survive the resize and still quantize to
/// empty cells. Upscaling works too. A short source buffer or any
/// non-positive dimension yields an empty array instead of a crash,
/// matching `quantize`'s input contract.
pub fn resize_pixels(
  pixels : Array[Pixel],
  src_width : Int32,
  src_height : Int32,
  target_width : Int32,
  target_height : Int32,
  mode~ : ResizeMode = BoxAverage,
) -> Array[Pixel] {
  let out : Array[Pixel] = []
  if src_width <= 0 ||
    src_height <= 0 ||
    target_width <= 0 ||
    target_height <= 0 {
    return out
  }
  if src_height > pixels.length() / src_width {
    return out
  }
  for ty in 0..<target_height {
    for tx in 0..<target_width {
      match mode {
        Nearest => {
          // Center-aligned nearest: target cell centers map into
          // source space, so identity resize is exact and edges do
          // not drift by half a pixel.
          let sx = min_int(
            src_width - 1,
            (2 * tx + 1) * src_width / (2 * target_width),
          )
          let sy = min_int(
            src_height - 1,
            (2 * ty + 1) * src_height / (2 * target_height),
          )
          let p = pixels[sy * src_width + sx]
          out.push({
            r: clamp255(p.r),
            g: clamp255(p.g),
            b: clamp255(p.b),
            a: clamp255(p.a),
          })
        }
        BoxAverage => {
          let x0 = tx * src_width / target_width
          let x1 = max_int(x0 + 1, (tx + 1) * src_width / target_width)
          let y0 = ty * src_height / target_height
          let y1 = max_int(y0 + 1, (ty + 1) * src_height / target_height)
          let mut sr = 0.0
          let mut sg = 0.0
          let mut sb = 0.0
          let mut sa = 0.0
          let mut n = 0.0
          for y in y0..<min_int(y1, src_height) {
            for x in x0..<min_int(x1, src_width) {
              let p = pixels[y * src_width + x]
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
          out.push({
            r: round_clamp(sr / n),
            g: round_clamp(sg / n),
            b: round_clamp(sb / n),
            a: round_clamp(sa / n),
          })
        }
      }
    }
  }
  out
}

///|
/// Largest grid that fits inside `max_width` x `max_height` (a
/// pegboard, say 100x100) while preserving the source aspect ratio.
/// Never upscales: a source already inside the box keeps its size,
/// because inventing cells cannot add detail. Non-positive input
/// yields (0, 0).
pub fn fit_grid(
  src_width : Int32,
  src_height : Int32,
  max_width : Int32,
  max_height : Int32,
) -> (Int32, Int32) {
  if src_width <= 0 || src_height <= 0 || max_width <= 0 || max_height <= 0 {
    return (0, 0)
  }
  if src_width <= max_width && src_height <= max_height {
    return (src_width, src_height)
  }
  // Compare aspect ratios by cross-multiplication in Double so huge
  // dimensions cannot overflow Int32.
  let width_limited = max_width.to_double() * src_height.to_double() <=
    max_height.to_double() * src_width.to_double()
  if width_limited {
    let h = (src_height.to_double() *
      max_width.to_double() /
      src_width.to_double())
      .round()
      .to_int()
    (max_width, max_int(1, min_int(max_height, h)))
  } else {
    let w = (src_width.to_double() *
      max_height.to_double() /
      src_height.to_double())
      .round()
      .to_int()
    (max_int(1, min_int(max_width, w)), max_height)
  }
}

///|
/// Resize a decoded image to fit a pegboard-sized box, preserving
/// aspect ratio: the one-call path from photo to board-ready pixels.
/// The result's dimensions are `fit_grid` of the input. An image
/// with non-positive dimensions or a short pixel buffer comes back
/// as a 0x0 image.
pub fn resize_to_fit(
  image : DecodedImage,
  max_width : Int32,
  max_height : Int32,
  mode~ : ResizeMode = BoxAverage,
) -> DecodedImage {
  let (w, h) = fit_grid(image.width, image.height, max_width, max_height)
  if w <= 0 || h <= 0 {
    return { width: 0, height: 0, pixels: [], }
  }
  let pixels = resize_pixels(
    image.pixels,
    image.width,
    image.height,
    w,
    h,
    mode~,
  )
  if pixels.length() == 0 {
    { width: 0, height: 0, pixels, }
  } else {
    { width: w, height: h, pixels, }
  }
}
