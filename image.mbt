///|
/// A decoded raster image: row-major RGBA pixels, top row first.
/// This is exactly the input shape `quantize` consumes, so a decoded
/// image feeds the pipeline without any adapter code.
pub(all) struct DecodedImage {
  width : Int32
  height : Int32
  pixels : Array[Pixel]
}

///|
/// Why image decoding failed. Decoding never crashes on malformed
/// input: truncated files, bad headers and unsupported variants all
/// come back as one of these values with a human-readable detail.
pub(all) enum ImageError {
  UnsupportedFormat(String)
  UnsupportedVariant(String)
  InvalidHeader(String)
  Truncated(String)
}

///|
/// Human-readable description of a decoding failure, suitable for
/// showing to the person who supplied the file.
pub fn ImageError::message(self : ImageError) -> String {
  match self {
    UnsupportedFormat(detail) => "unsupported image format: " + detail
    UnsupportedVariant(detail) => "unsupported image variant: " + detail
    InvalidHeader(detail) => "invalid image header: " + detail
    Truncated(detail) => "truncated image data: " + detail
  }
}

///|
/// Upper bound on decoded pixels. A header claiming more than this is
/// rejected before allocating, so a corrupt or hostile file cannot
/// force a multi-gigabyte allocation. 64 megapixels is far beyond
/// any bead chart source photo a caller would downscale from.
fn max_image_pixels() -> Int32 {
  64000000
}

///|
fn check_dimensions(width : Int32, height : Int32) -> Result[Unit, ImageError] {
  if width <= 0 || height <= 0 {
    Err(
      InvalidHeader(
        "dimensions must be positive, got " +
        width.to_string() +
        "x" +
        height.to_string(),
      ),
    )
  } else if height > max_image_pixels() / width {
    Err(
      InvalidHeader(
        "image too large: " + width.to_string() + "x" + height.to_string(),
      ),
    )
  } else {
    Ok(())
  }
}

///|
/// Decode an image by sniffing its magic bytes: PPM/PGM (P2/P3/P5/P6)
/// and BMP are supported. Anything else is `UnsupportedFormat` —
/// PNG/JPEG decoding stays with the caller, who can hand the pixels
/// to `quantize` directly.
pub fn decode_image(data : Bytes) -> Result[DecodedImage, ImageError] {
  if data.length() >= 2 && data[0] == b'P' {
    decode_pnm(data)
  } else if data.length() >= 2 && data[0] == b'B' && data[1] == b'M' {
    decode_bmp(data)
  } else {
    Err(
      UnsupportedFormat(
        "only PPM/PGM (P2/P3/P5/P6) and BMP are decoded by this library",
      ),
    )
  }
}

///|
/// Decode a Netpbm image: PPM (P3 ASCII / P6 binary, RGB) and PGM
/// (P2 ASCII / P5 binary, grayscale). Header comments (`# ...`) are
/// accepted anywhere whitespace is. `maxval` may be 1..65535; samples
/// are scaled to 0..255 (two-byte big-endian samples when
/// `maxval > 255`, per the Netpbm spec). Alpha is 255 throughout:
/// Netpbm has no alpha channel.
pub fn decode_pnm(data : Bytes) -> Result[DecodedImage, ImageError] {
  if data.length() < 2 || data[0] != b'P' {
    return Err(UnsupportedFormat("missing PNM magic number"))
  }
  let kind = data[1]
  let ascii = kind == b'2' || kind == b'3'
  let gray = kind == b'2' || kind == b'5'
  if !(ascii || kind == b'5' || kind == b'6') {
    return Err(
      UnsupportedVariant(
        "P" + kind.to_int().to_string() + " (only P2/P3/P5/P6 are supported)",
      ),
    )
  }
  // Header tokens: width, height, maxval.
  let mut pos = 2
  let width = match read_pnm_int(data, pos) {
    Ok((value, next)) => {
      pos = next
      value
    }
    Err(e) => return Err(e)
  }
  let height = match read_pnm_int(data, pos) {
    Ok((value, next)) => {
      pos = next
      value
    }
    Err(e) => return Err(e)
  }
  let maxval = match read_pnm_int(data, pos) {
    Ok((value, next)) => {
      pos = next
      value
    }
    Err(e) => return Err(e)
  }
  if maxval <= 0 || maxval > 65535 {
    return Err(InvalidHeader("maxval out of range: " + maxval.to_string()))
  }
  match check_dimensions(width, height) {
    Ok(_) => ()
    Err(e) => return Err(e)
  }
  let channels = if gray { 1 } else { 3 }
  let count = width * height
  let pixels : Array[Pixel] = []
  if ascii {
    for _ in 0..<count {
      let samples = [0, 0, 0]
      for c in 0..<channels {
        match read_pnm_int(data, pos) {
          Ok((value, next)) => {
            pos = next
            if value < 0 || value > maxval {
              return Err(
                InvalidHeader(
                  "sample " +
                  value.to_string() +
                  " exceeds maxval " +
                  maxval.to_string(),
                ),
              )
            }
            samples[c] = scale_sample(value, maxval)
          }
          Err(e) => return Err(e)
        }
      }
      pixels.push(pixel_from_samples(samples, gray))
    }
  } else {
    // Binary raster starts after exactly one whitespace byte.
    if pos >= data.length() {
      return Err(Truncated("no raster after header"))
    }
    pos += 1
    let bytes_per_sample = if maxval > 255 { 2 } else { 1 }
    let needed = count * channels * bytes_per_sample
    if data.length() - pos < needed {
      return Err(
        Truncated(
          "raster needs " +
          needed.to_string() +
          " bytes, only " +
          (data.length() - pos).to_string() +
          " present",
        ),
      )
    }
    for _ in 0..<count {
      let samples = [0, 0, 0]
      for c in 0..<channels {
        let value = if bytes_per_sample == 2 {
          data[pos].to_int() * 256 + data[pos + 1].to_int()
        } else {
          data[pos].to_int()
        }
        pos += bytes_per_sample
        samples[c] = scale_sample(min_int(value, maxval), maxval)
      }
      pixels.push(pixel_from_samples(samples, gray))
    }
  }
  Ok({ width, height, pixels, })
}

///|
fn pixel_from_samples(samples : Array[Int32], gray : Bool) -> Pixel {
  if gray {
    Pixel::solid(samples[0], samples[0], samples[0])
  } else {
    Pixel::solid(samples[0], samples[1], samples[2])
  }
}

///|
/// Scale a sample in 0..maxval to 0..255, rounding to nearest.
fn scale_sample(value : Int32, maxval : Int32) -> Int32 {
  if maxval == 255 {
    value
  } else {
    (value * 255 + maxval / 2) / maxval
  }
}

///|
/// Read one whitespace/comment-separated decimal integer starting the
/// scan at `pos`; returns the value and the position just past it.
/// A leading `-` is accepted so negative dimensions surface as a
/// clear header error instead of a parse failure.
fn read_pnm_int(
  data : Bytes,
  start : Int32,
) -> Result[(Int32, Int32), ImageError] {
  let mut pos = start
  // Skip whitespace and `#` comments (to end of line).
  while pos < data.length() {
    let b = data[pos]
    if b == b'#' {
      while pos < data.length() && data[pos] != b'\n' {
        pos += 1
      }
    } else if is_space_byte(b) {
      pos += 1
    } else {
      break
    }
  }
  if pos >= data.length() {
    return Err(Truncated("expected a number, found end of data"))
  }
  let mut negative = false
  if data[pos] == b'-' {
    negative = true
    pos += 1
  }
  let mut value = 0
  let mut digits = 0
  while pos < data.length() && data[pos] >= b'0' && data[pos] <= b'9' {
    // Cap accumulation well below Int32 overflow; anything this big
    // is rejected by the dimension/maxval checks anyway.
    if value < 100000000 {
      value = value * 10 + (data[pos].to_int() - 48)
    }
    digits += 1
    pos += 1
  }
  if digits == 0 {
    return Err(InvalidHeader("expected a number at byte " + start.to_string()))
  }
  Ok((if negative { -value } else { value }, pos))
}

///|
fn is_space_byte(b : Byte) -> Bool {
  b == b' ' || b == b'\t' || b == b'\n' || b == b'\r'
}

///|
/// Decode an uncompressed Windows BMP: 24-bit BGR or 32-bit BGRA,
/// BITMAPINFOHEADER (40 bytes) or later, bottom-up or top-down.
/// Compressed, palettized and other bit depths are
/// `UnsupportedVariant`. For 32-bit files whose alpha channel is
/// uniformly zero (a common writer bug), alpha is treated as opaque
/// instead of making the whole chart empty.
pub fn decode_bmp(data : Bytes) -> Result[DecodedImage, ImageError] {
  if data.length() < 54 {
    return Err(
      Truncated(
        "BMP header needs at least 54 bytes, got " + data.length().to_string(),
      ),
    )
  }
  if data[0] != b'B' || data[1] != b'M' {
    return Err(UnsupportedFormat("missing BM magic number"))
  }
  let data_offset = read_u32le(data, 10)
  let dib_size = read_u32le(data, 14)
  if dib_size < 40 {
    return Err(
      UnsupportedVariant(
        "DIB header of " +
        dib_size.to_string() +
        " bytes (only BITMAPINFOHEADER and later)",
      ),
    )
  }
  let width = read_i32le(data, 18)
  let raw_height = read_i32le(data, 22)
  let planes = read_u16le(data, 26)
  let bpp = read_u16le(data, 28)
  let compression = read_u32le(data, 30)
  if planes != 1 {
    return Err(
      InvalidHeader("color planes must be 1, got " + planes.to_string()),
    )
  }
  if bpp != 24 && bpp != 32 {
    return Err(
      UnsupportedVariant(
        bpp.to_string() + "-bit BMP (only 24/32-bit are supported)",
      ),
    )
  }
  if compression != 0 {
    return Err(
      UnsupportedVariant(
        "compressed BMP (compression=" + compression.to_string() + ")",
      ),
    )
  }
  let top_down = raw_height < 0
  let height = if top_down { -raw_height } else { raw_height }
  match check_dimensions(width, height) {
    Ok(_) => ()
    Err(e) => return Err(e)
  }
  if data_offset < 14 + dib_size || data_offset > data.length() {
    return Err(
      InvalidHeader(
        "pixel data offset " + data_offset.to_string() + " is out of range",
      ),
    )
  }
  let bytes_per_pixel = bpp / 8
  // Rows are padded to a multiple of 4 bytes.
  let stride = (bpp * width + 31) / 32 * 4
  let needed = stride * height
  if data.length() - data_offset < needed {
    return Err(
      Truncated(
        "pixel data needs " +
        needed.to_string() +
        " bytes, only " +
        (data.length() - data_offset).to_string() +
        " present",
      ),
    )
  }
  // Uniformly-zero alpha in a 32-bit BMP means "no alpha", not
  // "fully transparent".
  let mut any_alpha = false
  if bpp == 32 {
    for row in 0..<height {
      for col in 0..<width {
        if data[data_offset + row * stride + col * 4 + 3] != b'\x00' {
          any_alpha = true
        }
      }
    }
  }
  let pixels : Array[Pixel] = []
  for y in 0..<height {
    let file_row = if top_down { y } else { height - 1 - y }
    for x in 0..<width {
      let i = data_offset + file_row * stride + x * bytes_per_pixel
      let b = data[i].to_int()
      let g = data[i + 1].to_int()
      let r = data[i + 2].to_int()
      let a = if bpp == 32 && any_alpha { data[i + 3].to_int() } else { 255 }
      pixels.push({ r, g, b, a, })
    }
  }
  Ok({ width, height, pixels, })
}

///|
fn read_u16le(data : Bytes, offset : Int32) -> Int32 {
  data[offset].to_int() + data[offset + 1].to_int() * 256
}

///|
fn read_u32le(data : Bytes, offset : Int32) -> Int32 {
  // Saturate instead of overflowing Int32: a header field this large
  // is rejected by the range checks that consume it.
  if data[offset + 3] >= b'\x80' {
    2147483647
  } else {
    data[offset].to_int() +
    data[offset + 1].to_int() * 256 +
    data[offset + 2].to_int() * 65536 +
    data[offset + 3].to_int() * 16777216
  }
}

///|
fn read_i32le(data : Bytes, offset : Int32) -> Int32 {
  let lower = data[offset].to_int() +
    data[offset + 1].to_int() * 256 +
    data[offset + 2].to_int() * 65536
  let top = data[offset + 3].to_int()
  if top >= 128 {
    // Two's complement, computed without overflowing Int32. The
    // extreme -2^31 saturates to -2^31+1, which the dimension check
    // rejects either way.
    lower -
    (256 - top) * 16777216 +
    (if top == 128 && lower == 0 { 1 } else { 0 })
  } else {
    lower + top * 16777216
  }
}

///|
/// Encode pixels as a binary PPM (P6, maxval 255). Alpha is dropped:
/// PPM has no alpha channel. A short pixel buffer encodes the
/// missing tail as black rather than crashing, and non-positive
/// dimensions encode as an empty byte string. `decode_pnm` of the
/// result reproduces the RGB channels exactly.
pub fn encode_ppm(
  pixels : Array[Pixel],
  width : Int32,
  height : Int32,
) -> Bytes {
  if width <= 0 || height <= 0 {
    return b""
  }
  let header = "P6\n" + width.to_string() + " " + height.to_string() + "\n255\n"
  let bytes : Array[Byte] = []
  for ch in header {
    bytes.push(ch.to_int().to_byte())
  }
  for i in 0..<(width * height) {
    let p = if i < pixels.length() { pixels[i] } else { Pixel::solid(0, 0, 0) }
    bytes.push(clamp255(p.r).to_byte())
    bytes.push(clamp255(p.g).to_byte())
    bytes.push(clamp255(p.b).to_byte())
  }
  Bytes::from_array(bytes)
}
