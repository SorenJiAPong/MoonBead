///|
/// CIEDE2000 color difference between two CIELAB colors (kL = kC = kH = 1).
///
/// Implemented following Sharma, Wu & Dalal (2005),
/// "The CIEDE2000 Color-Difference Formula: Implementation Notes,
/// Supplementary Test Data, and Mathematical Observations".
/// The regression tests use that paper's published reference pairs.
pub fn delta_e_2000(c1 : Lab, c2 : Lab) -> Double {
  let c1_ab = (c1.a * c1.a + c1.b * c1.b).sqrt()
  let c2_ab = (c2.a * c2.a + c2.b * c2.b).sqrt()
  let c_ab_mean = (c1_ab + c2_ab) / 2.0
  let c_ab_mean7 = pow7(c_ab_mean)
  let g = 0.5 * (1.0 - (c_ab_mean7 / (c_ab_mean7 + 6103515625.0)).sqrt())
  let a1p = c1.a * (1.0 + g)
  let a2p = c2.a * (1.0 + g)
  let c1p = (a1p * a1p + c1.b * c1.b).sqrt()
  let c2p = (a2p * a2p + c2.b * c2.b).sqrt()
  let h1p = hue_angle(c1.b, a1p)
  let h2p = hue_angle(c2.b, a2p)
  let dlp = c2.l - c1.l
  let dcp = c2p - c1p
  let dhp = if c1p * c2p == 0.0 {
    0.0
  } else if (h2p - h1p).abs() <= 180.0 {
    h2p - h1p
  } else if h2p - h1p > 180.0 {
    h2p - h1p - 360.0
  } else {
    h2p - h1p + 360.0
  }
  let dhp_big = 2.0 * (c1p * c2p).sqrt() * @math.sin(deg2rad(dhp) / 2.0)
  let lp_mean = (c1.l + c2.l) / 2.0
  let cp_mean = (c1p + c2p) / 2.0
  let hp_mean = if c1p * c2p == 0.0 {
    h1p + h2p
  } else if (h1p - h2p).abs() <= 180.0 {
    (h1p + h2p) / 2.0
  } else if h1p + h2p < 360.0 {
    (h1p + h2p + 360.0) / 2.0
  } else {
    (h1p + h2p - 360.0) / 2.0
  }
  let t = 1.0 -
    0.17 * @math.cos(deg2rad(hp_mean - 30.0)) +
    0.24 * @math.cos(deg2rad(2.0 * hp_mean)) +
    0.32 * @math.cos(deg2rad(3.0 * hp_mean + 6.0)) -
    0.20 * @math.cos(deg2rad(4.0 * hp_mean - 63.0))
  let d_theta_arg = (hp_mean - 275.0) / 25.0
  let d_theta = 30.0 * @math.exp(-(d_theta_arg * d_theta_arg))
  let cp_mean7 = pow7(cp_mean)
  let rc = 2.0 * (cp_mean7 / (cp_mean7 + 6103515625.0)).sqrt()
  let lp_dev = lp_mean - 50.0
  let sl = 1.0 + 0.015 * (lp_dev * lp_dev) / (20.0 + lp_dev * lp_dev).sqrt()
  let sc = 1.0 + 0.045 * cp_mean
  let sh = 1.0 + 0.015 * cp_mean * t
  let rt = -@math.sin(deg2rad(2.0 * d_theta)) * rc
  let term_l = dlp / sl
  let term_c = dcp / sc
  let term_h = dhp_big / sh
  (term_l * term_l + term_c * term_c + term_h * term_h + rt * term_c * term_h).sqrt()
}

///|
fn deg2rad(deg : Double) -> Double {
  deg * @math.PI / 180.0
}

///|
/// Hue angle in degrees, in [0, 360). Zero when both components are zero.
fn hue_angle(b : Double, ap : Double) -> Double {
  if ap == 0.0 && b == 0.0 {
    0.0
  } else {
    let deg = @math.atan2(b, ap) * 180.0 / @math.PI
    if deg < 0.0 {
      deg + 360.0
    } else {
      deg
    }
  }
}

///|
/// x^7 by multiplication: `pow` is the hot spot when nearest-color
/// search runs CIEDE2000 millions of times, and integer powers do
/// not need the general transcendental path.
fn pow7(x : Double) -> Double {
  let x2 = x * x
  let x4 = x2 * x2
  x4 * x2 * x
}
