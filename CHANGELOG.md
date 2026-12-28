# Changelog

All notable changes to MoonBead are recorded here.
Format follows Keep a Changelog; versions follow SemVer.

## [0.2.0] - 2026-12-28

### Added
- Palette CSV import/export (`parse_palette_csv`, `palette_to_csv`)
  with rejected-line reporting and duplicate-code protection.
- `parse_hex` / `Rgb::to_hex` for `#RRGGBB` colors.
- Pattern transforms: `flip_horizontal`, `flip_vertical`,
  `rotate90`, `crop_empty`, plus `cell_at` / `code_at` accessors.
- Fidelity metrics: `mean_delta_e` / `max_delta_e` against source
  pixels, so chart quality is measurable before buying beads.
- GitHub Actions CI: `moon check --deny-warn`, `moon test`,
  example run on every push and pull request.
- Tests: 13 -> 18, including pseudo-random invariant checks
  (counts conservation, color-limit cap, transform preservation).

### Changed
- `quantize` caches nearest-color lookups by packed RGB; flat
  artwork no longer pays a full CIEDE2000 chart scan per cell.
  Results are unchanged.

## [0.1.0] - 2026-12-28

### Added
- sRGB -> CIELAB conversion and full CIEDE2000 delta E, verified
  against Sharma, Wu & Dalal (2005) reference pairs.
- Bead palette with subset constraint and deterministic
  nearest-color mapping.
- Grid quantization (area average, alpha threshold) with optional
  Floyd-Steinberg dithering, off by default.
- Cross-brand color code references, background modes
  (keep / transparent / remove-border flood fill / fill),
  color limiting by closest-pair merging.
- Bead statistics, finished-size calculation, JSON and text
  coordinate export, pegboard pagination with global coordinates.
- Runnable demo (`moon run cmd/main`) and 13 tests.
