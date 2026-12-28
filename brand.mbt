///|
/// Cross-brand color code references.
///
/// Major fuse-bead brands (MARD, COCO, Manman/漫漫, Panpan/盼盼,
/// Mixiaowo/咪小窝, ...) largely share one standard color set, but each
/// brand numbers the same physical color differently. A pattern charted
/// in one brand's codes is useless to a crafter who owns another brand
/// unless every code can be translated.
///
/// This module defines the *structure* of that translation table. The
/// real per-brand tables are caller-supplied data: this library does not
/// bundle or scrape any vendor's full chart, and the demo table below is
/// illustrative only (its alias codes are invented for the demo palette,
/// not real vendor mappings).

///|
/// One brand's code for a color, e.g. { brand: "MARD", code: "H7" }.
pub(all) struct BrandCode {
  brand : String
  code : String
}

///|
/// All known codes for one physical color: a canonical code (the one the
/// pattern was charted in) plus the equivalent code in each other brand.
pub(all) struct CrossRef {
  canonical : String
  aliases : Array[BrandCode]
}

///|
/// Translate a code from one brand to another through the table.
/// Returns "" when the color or the target brand is not in the table,
/// so callers can surface "no equivalent" instead of silently
/// substituting a wrong color. Translating within the same brand
/// returns the code unchanged if it exists in the table.
pub fn cross_code(
  refs : Array[CrossRef],
  from_brand : String,
  from_code : String,
  to_brand : String,
) -> String {
  for entry in refs {
    for bc in entry.aliases {
      if bc.brand == from_brand && bc.code == from_code {
        if from_brand == to_brand {
          return from_code
        }
        for target in entry.aliases {
          if target.brand == to_brand {
            return target.code
          }
        }
        return ""
      }
    }
  }
  ""
}

///|
/// The canonical code for a brand code, or "" if unknown. Useful when a
/// chart mixes codes from several brands and must be normalized first.
pub fn canonical_code(
  refs : Array[CrossRef],
  brand : String,
  code : String,
) -> String {
  for entry in refs {
    for bc in entry.aliases {
      if bc.brand == brand && bc.code == code {
        return entry.canonical
      }
    }
  }
  ""
}

///|
/// Brands covered by the table, in first-seen order, without duplicates.
pub fn ref_brands(refs : Array[CrossRef]) -> Array[String] {
  let out : Array[String] = []
  for entry in refs {
    for bc in entry.aliases {
      if !out.contains(bc.brand) {
        out.push(bc.brand)
      }
    }
  }
  out
}

///|
/// How many colors in the table have an equivalent in `brand`.
/// Crafters use this to check coverage before buying a second brand:
/// a table where only half the colors translate is a warning sign.
pub fn brand_coverage(refs : Array[CrossRef], brand : String) -> Int32 {
  let mut n = 0
  for entry in refs {
    let mut found = false
    for bc in entry.aliases {
      if bc.brand == brand {
        found = true
      }
    }
    if found {
      n += 1
    }
  }
  n
}

///|
/// Illustrative cross-reference table for the demo palette.
/// WARNING: alias codes are invented to demonstrate the structure;
/// they are NOT real MARD/COCO/Manman/Panpan/Mixiaowo mappings.
/// Real tables must be supplied by the caller from their own chart data.
pub fn demo_cross_refs() -> Array[CrossRef] {
  [
    {
      canonical: "H1",
      aliases: [
        { brand: "MARD", code: "H1", },
        { brand: "COCO", code: "C01", },
        { brand: "Manman", code: "M01", },
      ],
    },
    {
      canonical: "H7",
      aliases: [
        { brand: "MARD", code: "H7", },
        { brand: "COCO", code: "C02", },
        { brand: "Panpan", code: "P02", },
      ],
    },
    {
      canonical: "A1",
      aliases: [
        { brand: "MARD", code: "A1", },
        { brand: "COCO", code: "C03", },
        { brand: "Mixiaowo", code: "X03", },
      ],
    },
  ]
}
