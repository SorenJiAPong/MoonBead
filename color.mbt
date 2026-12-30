///|
/// An sRGB color with 8-bit channels (0-255).
pub(all) struct Rgb {
  r : Int32
  g : Int32
  b : Int32
}

///|
/// A CIELAB color (D65 illuminant).
pub(all) struct Lab {
  l : Double
  a : Double
  b : Double
}

///|
fn clamp255(v : Int32) -> Int32 {
  if v < 0 {
    0
  } else if v > 255 {
    255
  } else {
    v
  }
}

///|
/// Construct an Rgb, clamping each channel into 0-255.
pub fn Rgb::new(r : Int32, g : Int32, b : Int32) -> Rgb {
  { r: clamp255(r), g: clamp255(g), b: clamp255(b), }
}

///|
/// sRGB electro-optical transfer function: 8-bit channel to linear light.
fn srgb_to_linear(channel : Int32) -> Double {
  let c = clamp255(channel).to_double() / 255.0
  if c <= 0.04045 {
    c / 12.92
  } else {
    @math.pow((c + 0.055) / 1.055, 2.4)
  }
}

///|
/// CIE f(t) helper for XYZ -> Lab conversion.
fn lab_f(t : Double) -> Double {
  let delta = 6.0 / 29.0
  if t > delta * delta * delta {
    @math.pow(t, 1.0 / 3.0)
  } else {
    t / (3.0 * delta * delta) + 4.0 / 29.0
  }
}

///|
/// Convert sRGB to CIELAB (D65, 2 degree observer).
/// Path: sRGB -> linear RGB -> CIE XYZ (sRGB D65 matrix) -> CIELAB.
pub fn Rgb::to_lab(self : Rgb) -> Lab {
  let r = srgb_to_linear(self.r)
  let g = srgb_to_linear(self.g)
  let b = srgb_to_linear(self.b)
  // sRGB D65 matrix, XYZ scaled so that white Y = 100.
  let x = (r * 0.4124564 + g * 0.3575761 + b * 0.1804375) * 100.0
  let y = (r * 0.2126729 + g * 0.7151522 + b * 0.0721750) * 100.0
  let z = (r * 0.0193339 + g * 0.1191920 + b * 0.9503041) * 100.0
  // D65 reference white.
  let fx = lab_f(x / 95.0489)
  let fy = lab_f(y / 100.0)
  let fz = lab_f(z / 108.8840)
  { l: 116.0 * fy - 16.0, a: 500.0 * (fx - fy), b: 200.0 * (fy - fz), }
}
