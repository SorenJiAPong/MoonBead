///|
/// MoonBead command-line converter (native target): read a PPM/PGM
/// or BMP file, fit it to a pegboard, quantize against the demo
/// chart, and write an SVG chart plus a JSON export next to it.
///
/// Usage:
///
///   moon run --target native examples/cli -- <input.ppm|input.bmp> [board]
///
/// `board` is the pegboard size (default 100, i.e. 100x100). For
/// `heart.ppm` the outputs are `heart.svg` and `heart.json`; the
/// bead shopping list is printed to stdout. File IO uses
/// `moonbitlang/core/async/fs`, which is native-only, so other
/// targets get a stub main that explains how to run it — the
/// library itself stays target-independent.

///|
#cfg(target="native")
async fn main {
  let args = @env.args()
  if args.length() < 2 {
    println(
      "usage: moon run --target native examples/cli -- <input.ppm|input.bmp> [board]",
    )
    return
  }
  let input = args[1]
  let board = if args.length() > 2 { parse_positive(args[2], 100) } else { 100 }
  let data = @fs.read_binary(input) catch {
    _ => {
      println("cannot read file: \{input}")
      return
    }
  }
  let image = match @moonbead.decode_image(data) {
    Ok(img) => img
    Err(e) => {
      println("decode failed: \{e.message()}")
      return
    }
  }
  let fitted = @moonbead.resize_to_fit(image, board, board)
  let palette = @moonbead.demo_palette()
  let pattern = @moonbead.quantize(
    fitted.pixels,
    fitted.width,
    fitted.height,
    fitted.width,
    fitted.height,
    palette,
  )
  let base = strip_extension(input)
  let svg_path = base + ".svg"
  let json_path = base + ".json"
  try {
    @fs.write_text(svg_path, @moonbead.export_svg(pattern, palette))
    @fs.write_text(json_path, @moonbead.export_json(pattern, palette))
  } catch {
    _ => {
      println("cannot write output files for: \{input}")
      return
    }
  }
  println(
    "\{input}: \{image.width}x\{image.height} -> \{fitted.width}x\{fitted.height} chart, \{@moonbead.total_beads(pattern)} beads",
  )
  for entry in @moonbead.bead_counts(pattern, palette) {
    println("  \{entry.code}: \{entry.count}")
  }
  println("wrote \{svg_path} and \{json_path}")
}

///|
#cfg(not(target="native"))
fn main {
  // Reference the native-only imports so non-native builds stay
  // warning-free; the real converter is the native main above.
  let _kind : @fs.FileKind = Unknown
  let _args = @env.args()
  let _palette = @moonbead.demo_palette()
  println(
    "examples/cli needs the native target: moon run --target native examples/cli -- <input.ppm|input.bmp> [board]",
  )
}

///|
#cfg(target="native")
fn parse_positive(text : String, fallback : Int32) -> Int32 {
  let mut value = 0
  for ch in text {
    if ch >= '0' && ch <= '9' {
      value = value * 10 + (ch.to_int() - 48)
    } else {
      return fallback
    }
  }
  if value > 0 {
    value
  } else {
    fallback
  }
}

///|
#cfg(target="native")
fn strip_extension(path : String) -> String {
  let mut dot = -1
  let mut i = 0
  for ch in path {
    if ch == '.' {
      dot = i
    }
    if ch == '/' {
      dot = -1
    }
    i += 1
  }
  if dot > 0 {
    path[:dot].to_owned()
  } else {
    path
  }
}
