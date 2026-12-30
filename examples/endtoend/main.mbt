///|
/// End-to-end MoonBead pipeline: image bytes in, bead chart out.
///
/// The embedded bytes are a binary PPM (P6) of a 12x10 heart; the
/// same image ships next to this file as `sample.ppm` in ASCII P3
/// form for inspection with external tools. The pipeline decodes
/// the image, fits it to a 100x100 pegboard, quantizes against the
/// demo chart, and prints the text chart, shopping list, and the
/// sizes of the SVG / JSON exports a caller would save to disk.
///
/// Run from the repository root:
///
///   moon run examples/endtoend
fn main {
  let sample_ppm = b"P6\x0a12 10\x0a255\x0a\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff" +
    b"\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff" +
    b"\xff\xff\xff\x14\x14\x14\x14\x14\x14\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\x14\x14" +
    b"\x14\x14\x14\x14\xff\xff\xff\xff\xff\xff\xff\xff\xff\x14\x14\x14\xdc((\xdc((\x14\x14\x14" +
    b"\xff\xff\xff\xff\xff\xff\x14\x14\x14\xdc((\xdc((\x14\x14\x14\xff\xff\xff\x14\x14\x14\xdc((" +
    b"\xdc((\xdc((\xdc((\x14\x14\x14\x14\x14\x14\xdc((\xdc((\xdc((\xdc((\x14\x14\x14\x14\x14\x14" +
    b"\xdc((\xf5\xa0\xb4\xdc((\xdc((\xdc((\xdc((\xdc((\xdc((\xf5\xa0\xb4\xdc((\x14\x14\x14\xff\xff" +
    b"\xff\x14\x14\x14\xdc((\xdc((\xdc((\xdc((\xdc((\xdc((\xdc((\xdc((\x14\x14\x14\xff\xff\xff" +
    b"\xff\xff\xff\xff\xff\xff\x14\x14\x14\xdc((\xdc((\xdc((\xdc((\xdc((\xdc((\x14\x14\x14\xff\xff" +
    b"\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\x14\x14\x14\xdc((\xdc((\xdc((\xdc((" +
    b"\x14\x14\x14\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff" +
    b"\xff\x14\x14\x14\xdc((\xdc((\x14\x14\x14\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff" +
    b"\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\x14\x14\x14\x14\x14\x14\xff\xff" +
    b"\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff"
  let image = match @moonbead.decode_image(sample_ppm) {
    Ok(img) => img
    Err(e) => {
      println("decode failed: \{e.message()}")
      return
    }
  }
  println("Decoded PPM: \{image.width}x\{image.height}")
  let fitted = @moonbead.resize_to_fit(image, 100, 100)
  println("Fitted to 100x100 board: \{fitted.width}x\{fitted.height}")
  let palette = @moonbead.demo_palette()
  let pattern = @moonbead.quantize(
    fitted.pixels,
    fitted.width,
    fitted.height,
    fitted.width,
    fitted.height,
    palette,
  )
  println(@moonbead.export_text(pattern, palette))
  println("Bead shopping list:")
  for entry in @moonbead.bead_counts(pattern, palette) {
    println("  \{entry.code}: \{entry.count}")
  }
  println("Total beads: \{@moonbead.total_beads(pattern)}")
  let svg = @moonbead.export_svg(pattern, palette)
  println("SVG chart: \{svg.length()} bytes (open in a browser to bead from)")
  let json = @moonbead.export_json(pattern, palette)
  println("JSON export: \{json.length()} bytes")
  let generic = @moonbead.generic_full_palette()
  println("Generic chart entries: \{generic.length()}")
}
