///|
/// One entry of a bead color chart: a vendor color code, a display name,
/// its reference sRGB value and the precomputed CIELAB value used for
/// nearest-color search.
pub(all) struct BeadColor {
  code : String
  name : String
  rgb : Rgb
  lab : Lab
}

///|
/// Construct a chart entry; Lab is precomputed once here so nearest-
/// color search never reconverts chart colors.
pub fn BeadColor::new(code : String, name : String, rgb : Rgb) -> BeadColor {
  { code, name, rgb, lab: rgb.to_lab(), }
}

///|
/// A small built-in demo chart so the example and tests run out of the box.
/// Real charts (hundreds of vendor codes) are supplied by the caller as
/// data; this library does not bundle or scrape any vendor's full chart.
pub fn demo_palette() -> Array[BeadColor] {
  [
    BeadColor::new("H1", "white", Rgb::new(255, 255, 255)),
    BeadColor::new("H2", "light gray", Rgb::new(192, 192, 192)),
    BeadColor::new("H6", "dark gray", Rgb::new(96, 96, 96)),
    BeadColor::new("H7", "black", Rgb::new(20, 20, 20)),
    BeadColor::new("A1", "red", Rgb::new(220, 40, 40)),
    BeadColor::new("A2", "pink", Rgb::new(245, 160, 180)),
    BeadColor::new("B1", "orange", Rgb::new(245, 140, 40)),
    BeadColor::new("B2", "yellow", Rgb::new(250, 220, 60)),
    BeadColor::new("C1", "green", Rgb::new(60, 170, 80)),
    BeadColor::new("D1", "blue", Rgb::new(50, 90, 200)),
    BeadColor::new("D2", "sky", Rgb::new(120, 190, 240)),
    BeadColor::new("E1", "purple", Rgb::new(130, 80, 180)),
    BeadColor::new("F1", "brown", Rgb::new(140, 90, 55)),
    BeadColor::new("F2", "skin", Rgb::new(245, 205, 175)),
  ]
}

///|
/// Restrict a chart to the codes the crafter actually owns (palette subset
/// constraint). Codes not present in the chart are ignored; the chart order
/// is preserved so results stay deterministic.
pub fn palette_subset(
  palette : Array[BeadColor],
  codes : Array[String],
) -> Array[BeadColor] {
  let out : Array[BeadColor] = []
  for entry in palette {
    if codes.contains(entry.code) {
      out.push(entry)
    }
  }
  out
}

///|
/// Index of the chart entry closest to `target` by CIEDE2000.
/// Returns -1 for an empty palette. Ties resolve to the earliest entry,
/// so mapping is deterministic for a given chart order.
pub fn nearest_index(palette : Array[BeadColor], target : Lab) -> Int32 {
  let mut best = -1
  let mut best_d = 0.0
  for i, entry in palette {
    let d = delta_e_2000(target, entry.lab)
    if best < 0 || d < best_d {
      best = i
      best_d = d
    }
  }
  best
}

///|
/// Map an sRGB color to the nearest bead color code, or "" if the
/// palette is empty.
///
/// Example:
///   let code = @moonbead.nearest_code(palette, @moonbead.Rgb::new(220, 40, 40))
///   // code is the perceptually closest chart entry, e.g. "A1"
pub fn nearest_code(palette : Array[BeadColor], rgb : Rgb) -> String {
  let idx = nearest_index(palette, rgb.to_lab())
  if idx < 0 {
    ""
  } else {
    palette[idx].code
  }
}
