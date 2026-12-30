# Changelog

All notable changes to MoonBead are recorded here.
Format follows Keep a Changelog; versions follow SemVer.

## [0.4.0] - 2026-12-30

### Added
- Image decoding (`image.mbt`): pure-MoonBit PPM/PGM (P2/P3/P5/P6,
  comments, maxval scaling, 16-bit samples) and BMP (24/32-bit
  uncompressed, bottom-up/top-down, row padding, zero-alpha treated
  as opaque) decoders returning `Result[DecodedImage, ImageError]`;
  malformed input errors with a message instead of crashing, and
  oversized headers are rejected before allocating. `decode_image`
  sniffs the format; `encode_ppm` writes binary PPM back out.
- Resize (`resize.mbt`): `resize_pixels` with box-average and
  nearest-neighbor modes, `fit_grid` aspect-preserving board fit
  (never upscales), `resize_to_fit` one-call photo-to-board resize.
- Bayer 4x4 ordered dithering via `quantize(..., dither_mode=Bayer)`,
  alongside the existing Floyd-Steinberg (`dither=true` keeps its
  meaning and takes precedence).
- SVG chart export (`svg.mbt`): per-cell color rects with the code
  printed inside, coordinates, grid lines and red guides every 10
  cells, XML escaping, contrast-chosen code text. Opens in any
  browser.
- Generic charts (`generic_palette.mbt`): 216 web-safe colors
  (`G001`..`G216`), a 24-step gray ramp (`GY00`..`GY23`), and the
  combined 240-entry chart. Codes are explicitly generic labels,
  not vendor codes.
- Examples: `examples/endtoend` (embedded PPM bytes through decode,
  fit, quantize, text/SVG/JSON export, with `sample.ppm` data file)
  and `examples/cli` (native-target file converter: PPM/BMP file in,
  SVG + JSON files out, shopping list on stdout).
- Benchmarks (`moonbead_bench_test.mbt`, run `moon bench`):
  quantize, CIEDE2000 batch, PPM decode, SVG export.

### Changed
- CIEDE2000 hot path avoids general `pow` for integer powers
  (measured ~2.4x faster on the 10k batch benchmark); SVG export
  joins string parts pairwise instead of quadratic concatenation
  (100x100 chart: ~1.37 s -> ~15 ms, release/native).
- Tests: 29 -> 48 (decoders incl. malformed input, resize modes,
  fit-grid, Bayer determinism, SVG structure/escaping, generic
  charts, end-to-end pipeline).

## [0.3.1] - 2026-12-30

### Fixed
- Hand-built `Pattern` values whose `cells` do not cover the
  declared grid no longer crash readers (`cell_at`, text/JSON/page
  export, background removal, smart-board positions, session
  guides): uncovered cells read as empty, matching the fidelity
  metrics' defensive stance.
- JSON export escapes color codes (quotes, backslashes, control
  characters) and its `total_beads` now always equals the palette
  count sum, even with out-of-palette cell indices.
- Palette CSV supports RFC-4180-style quoted fields, so names with
  commas or quotes round-trip through `palette_to_csv` /
  `parse_palette_csv`; `parse_hex` rejects a double leading `#`.
- `positions_by_color` and `similar_color_warnings` group by
  palette index instead of code string, so duplicate codes in a
  hand-built palette cannot double-count cells or invent pairs.
- `quantize` clamps literal pixel channels/alpha like
  `Pixel::solid`; `Rgb::to_lab` clamps literal channels;
  progress-save row counts reject overflow instead of wrapping.
- Deterministic tie-breaking (palette order) in `bead_counts`,
  `remaining_counts` and `similar_color_warnings`.
- Tests: 28 -> 29 (inconsistent-pattern robustness, JSON escaping,
  CSV quoting, duplicate codes).

## [0.3.0] - 2026-12-30

### Added
- GitHub Actions CI (`.github/workflows/ci.yml`): Ubuntu/macOS/
  Windows matrix running `moon check --deny-warn`, `moon build`,
  `moon test --target all` and `--release`.
- Minimal runnable example (`examples/minimal`, `moon run
  examples/minimal`) and README project-structure / verification
  sections.
- Tests: 23 -> 28 (achromatic CIEDE2000, large-chart export
  separators and empty cells, CSV malformed-row rejection,
  malformed progress saves, empty-pattern edges, warning sort
  order, limiting to one color).
- Crafting-session support (`session.mbt`): progress save/restore
  (`mark_rows_done`, `mark_code_done`, `export_progress` /
  `import_progress`, `remaining_counts`, `export_remaining_text`,
  `progress_ratio`) for beading half-and-half across sittings.
- Anti-misread guides: `row_guide` / `column_guide` run-length
  spelling and `export_text_guided` four-sided coordinates with a
  current-row marker.
- `similar_color_warnings` flags used color pairs closer than a
  CIEDE2000 threshold (tray confusion risk); `codes_by_usage`
  orders codes most-used first.
- Tests: 20 -> 23 (progress round-trip, guides, similar colors).

### Fixed
- `quantize` now rejects a pixel buffer shorter than the declared
  `src_width * src_height` (empty 0x0 pattern) instead of crashing
  out of bounds; the check is overflow-safe for huge dimensions.
  `Pixel::solid` clamps channels into 0-255 like `Rgb::new`.
  Boundary cases added to the quantize edge-case test.
- `mean_delta_e` / `max_delta_e` now also reject a hand-built
  `Pattern` whose `cells` do not cover the declared grid (truncated
  cells scored only part of the grid; overlong cells read `source`
  out of bounds), returning -1.0 like other size mismatches. The
  shape check is overflow-safe; no-bead patterns are documented as
  0.0 for both metrics. Boundary cases added to the fidelity test.

## [0.2.0] - 2026-12-28

### Added
- Palette CSV import/export (`parse_palette_csv`, `palette_to_csv`)
  with rejected-line reporting and duplicate-code protection.
- `parse_hex` / `Rgb::to_hex` for `#RRGGBB` colors.
- Pattern transforms: `flip_horizontal`, `flip_vertical`,
  `rotate90`, `crop_empty`, plus `cell_at` / `code_at` accessors.
- Fidelity metrics: `mean_delta_e` / `max_delta_e` against source
  pixels, so chart quality is measurable before buying beads.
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
