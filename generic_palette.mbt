///|
/// A large built-in *generic* chart: the 216 web-safe colors (each
/// channel in {0, 51, 102, 153, 204, 255}) with systematic codes
/// `G001`..`G216` and names like `generic #FF0000`. These codes are
/// this library's own labels for a mathematical color grid — they
/// are not any vendor's bead codes and must not be presented as
/// such. The chart exists so quantization, dithering and color
/// limiting can be exercised at realistic chart scale (hundreds of
/// entries) without bundling a scraped vendor chart; real projects
/// should load the chart of the beads actually owned via
/// `parse_palette_csv`. Ordering is r-major, then g, then b, so the
/// chart is identical on every call and platform.
pub fn generic_palette() -> Array[BeadColor] {
  let steps = [0, 51, 102, 153, 204, 255]
  let out : Array[BeadColor] = []
  let mut n = 0
  for r in steps {
    for g in steps {
      for b in steps {
        n += 1
        let rgb = Rgb::new(r, g, b)
        out.push(BeadColor::new("G" + pad3(n), "generic " + rgb.to_hex(), rgb))
      }
    }
  }
  out
}

///|
/// A 24-step neutral gray ramp, codes `GY00` (black) to `GY23`
/// (white), evenly spaced in sRGB. Black-and-white and grayscale
/// artwork (a whole fuse-bead genre) quantizes poorly against a
/// color chart with only two or three grays; this ramp gives those
/// gradients somewhere to land. Like `generic_palette`, the codes
/// are generic labels, not vendor codes.
pub fn gray_palette() -> Array[BeadColor] {
  let out : Array[BeadColor] = []
  for i in 0..<24 {
    let v = i * 255 / 23
    let rgb = Rgb::new(v, v, v)
    out.push(
      BeadColor::new("GY" + pad2(i), "generic gray " + rgb.to_hex(), rgb),
    )
  }
  out
}

///|
/// The generic chart plus the gray ramp (240 entries): a realistic-
/// scale stand-in chart for demos, benchmarks and pipeline tests.
pub fn generic_full_palette() -> Array[BeadColor] {
  let out = generic_palette()
  for entry in gray_palette() {
    out.push(entry)
  }
  out
}

///|
fn pad3(n : Int32) -> String {
  if n < 10 {
    "00" + n.to_string()
  } else if n < 100 {
    "0" + n.to_string()
  } else {
    n.to_string()
  }
}

///|
fn pad2(n : Int32) -> String {
  if n < 10 {
    "0" + n.to_string()
  } else {
    n.to_string()
  }
}
