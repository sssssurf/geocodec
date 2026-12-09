# Changelog

All notable changes to this project are recorded here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [0.12.1] - 2026-12-09

- Reject DMS inputs that mix a fractional component with smaller units, or
  use signs within the angle. Check the complete angle against the axis limit.
- Round positive-uncertainty envelope coordinates outwards, including tiny
  radii that previously collapsed to a point.
- Use exact closed-region comparisons for containment at grid and date-line
  boundaries. Points immediately outside a viewport are excluded.
- Run an independent reference for 1,080 viewport cases in all 27 grid and
  precision combinations as part of CI.

## [0.12.0] - 2026-12-08

- Add `cell_cover` and `cover-grid` for Geohash, Plus Code and Maidenhead
  viewports, including antimeridian crossings and the closed date-line edge.
  Count unique cells before encoding and report invalid precision, invalid
  budget, unsupported grid or budget exhaustion separately.
- Emit only the requested Plus Code digits, avoiding temporary full-length
  strings when rendering large batches of grid keys.
- Keep the legacy Geohash API and CLI, and run all three new cover workflows
  including a rejected request in the acceptance example and CI.

## [0.11.1] - 2026-12-08

- Shift Plus Code cells using exact row and column units. Large offsets at
  15-digit precision no longer drift through rounded bounding-box widths.
- Decode each neighbor query once and share compass order across the three
  grids. Test all supported precisions at both poles and the date line.
- Verify complete CLI neighbor output for all three formats, including
  ambiguous codes and short Plus Codes that require a reference point.

## [0.11.0] - 2026-12-04

- Add `maidenhead_adjacent` and `maidenhead_neighbors` for all five locator
  precisions. Integer grid offsets wrap at the antimeridian and clamp at the
  poles, including at full precision and with large offsets.
- Add `cell_neighbors`, `Location::neighbors` and the CLI `neighbors` command
  for explicitly selected Geohash, Plus Code and Maidenhead cells. The eight
  direction slots have a consistent order, and point locations are rejected.

## [0.10.0] - 2026-11-19

- Preserve legal geo URI value punctuation during free-text scanning, including
  balanced prose wrappers and distinct metadata at the same coordinates.
- Return no results for nonpositive scan budgets (previously at least one).
- Tokenize lazily, stop as soon as the budget is reached, and use hashed
  deduplication while retaining source order. Add a long-suffix benchmark.

## [0.9.0] - 2026-11-18

- Correct the fifth Maidenhead pair to 24 subdivisions, replacing the incorrect
  ten-character cell size. Re-encode stored ten-character codes from coordinates.
- Use integer mixed-radix endpoints to keep polar bounds and parent prefixes
  consistent. Share exact decimal quantization with Plus Codes.
- Add pinned MIT-licensed development references, 165 independent rectangles,
  24 encoding comparisons, boundary regression and public consumer checks.

## [0.8.0] - 2026-11-17

- Preserve the requested grid type even when the code matches two formats.
  Add `describe_cell(code, format)` for explicit format selection.
- Decode both Plus Code edges from integer grid endpoints. Use the same split
  comparisons for Geohash encoding and covering, including the date-line key.
- Validate RFC 5870 decimal coordinate limits before rounding. Preserve exact
  point coordinates and finite large bounds in generated geo URIs.

## [0.7.0] - 2026-11-09

- Use correctly rounded text conversion and exercise real decimal/geo URI entry
  paths for applicable original OLC vectors, preserving all766 published rows.
- Fix Int32 cover-budget overflow, overlapping date-line cover segments, and
  consistent ±180 containment/intersection in both box and location APIs.
- Reject conflicting/misordered DMS units and direction signs; distinguish seconds s.
- Reject nonfinite derived uncertainty or propagation atomically rather than
  silently converting a known bound to unknown.
- Full audit release: 850 tests and independent package-consumer checks.

## [0.6.0] - 2026-11-07

- Fix (40.6,129.7), length 8: 8QGFJP22+ replaces the incorrect prior cell.
- Quantize the shortest round-trip decimal coordinate using integer decimal
  carries, exact negative floor, and exponent handling; no global epsilon.
- Add 766 pinned original Google OLC vectors: 302 encoding, 420 decoding,
  25 validity and 19 shortening/recovery. Retain all 13 pre-fix encoding failures.
- Add adjacent-double boundary and quantizer regressions; 841 tests total.
- CI checks fixture hashes, offline generation, all targets and the actual CLI
  boundary result. Extend the public safety example for registry consumers.
- Record formal rejection and the November repair separately from 0.5.0 evidence.

## [0.5.0] - 2026-10-28

- Breaking: Location.uncertainty_m is Double?; None replaces the numeric-zero
  placeholder. JSON emits null for unknown and 0 only for explicit zero.
- Add independent cell_radius_m, derived uncertainty_known() and optional
  uncertainty_bounds(); make validated model types readonly to consumers.
- Reject unsupported CRS at geouri_parse as well as parse_location.
- Propagate unknown/known source bounds through to_cell, conversion targets and
  repeated conversions; emit propagated u, never the finer target-grid radius.
- Preserve exact validated URI text in geouri_format, including tiny u and
  altitude precision; validate RFC parameter ordering and extension syntax.
- Preserve co-located scan results with differing accuracy or altitude.
- Add ten test blocks, a public safety example, CLI consumer checks and negative
  compilation tests preventing external model forgery; update review materials.

## [0.4.0] - 2026-10-27

- Add LocationConversion retaining source/target and propagated uncertainty.
- Distinguish unspecified accuracy from explicit zero; retain point URI text.
- Use conservative cell-to-URI bounds with outward rounding and polar envelopes.
- Reject unsupported CRSs in the WGS84 model and malformed/duplicate URI fields.
- Normalize extreme finite longitudes without an unbounded subtraction loop.
- Add conversion, high-precision corner coverage and polar regression checks.
- Update the application, model design, reviewer response and recorded evidence.

## [0.3.0] - 2026-10-26

### Added

- CLI `json <code>`: one-line JSON with `format`, `kind`, `lat`, `lng`,
  `south`, `west`, `north`, `east`, `resolution_m`, `uncertainty_m`, `area_m2`,
  `altitude_m`, `crs`, `raw` and `as_geouri`, for scripts and AI agents.
- `examples/basic`: a runnable library example (parse, inspect, convert, scan).
- `benchmarks/`: ten `moon bench` cases covering encode, parse, cell conversions,
  covering, scanning and containment.
- CI now runs the example and the benchmark package in addition to the four
  target test matrix.

### Changed

- 59 test blocks (was 55).
- README/demo/application updated with the JSON output, example output and
  benchmark table.
- Version bumped to 0.3.0.

## [0.2.1] - 2026-10-26

### Added

- `Location::to_cell(format, precision)`: explicit point→cell quantisation. It
  returns a new `Location` for the containing cell, so callers can compare the
  new `resolution_m`/`uncertainty_m` with the source's.
- `Location::is_point`.
- CLI `convert <code> <geohash|plus|maidenhead> <precision>`, which prints the
  source and the quantised cell side by side.
- A point→cell example in `docs/location-model.md` showing the 40 m `u=` being
  replaced by a 13.822 m cell (8.323 m uncertainty).

### Changed

- 55 test blocks (was 53).
- README, reproducible demo and the application form describe the explicit
  `to_cell` step and the CLI `convert` command.

## [0.2.0] - 2026-10-26

### Added

- **Unified `Location` model.** Parsing now distinguishes a cell (Geohash, Plus
  Code, Maidenhead) from a point (decimal, DMS, `geo:` URI) and keeps the
  notation, representative point, exact region, resolution, uncertainty, area,
  altitude/CRS and original text. `LocationKind` is `Cell` or `Point`.
- `Location::center`, `bounds`, `is_cell`, `contains_point`, `contains`,
  `intersects` and `to_geouri`.
- `Location::to_geouri` converts a cell to a centre plus `;u=<half diagonal>`,
  making the rectangle→circle loss explicit instead of dropping the cell.
- `docs/location-model.md`: the model, its invariants, the conversion-loss table
  and worked examples.

### Changed

- **Breaking:** `parse_location`, `parse_codes` and `describe_code` now return
  `Location` instead of a bare point or `CodeInfo`; `CodeInfo` is removed.
  Callers that only need a point use `Location::center`.
- The CLI `parse`, `info` and `scan` commands print the kind, region, resolution,
  uncertainty, area and `as_geouri`.
- 53 test blocks (was 48).
- Version bumped to 0.2.0.

### Notes

- The model does not invent precision from decimal digits: a decimal or DMS pair
  is a point with resolution 0, and `u=` is the only uncertainty `geo:` defines.
- A point with `u=` larger than the target cell should stay a point; encoding it
  as a cell would pretend to more accuracy than the source had.

## [0.1.0] - 2026-10-23

First release. The whole module is new in this round.

### Added

- `LatLng` and `BoundingBox`: validated WGS84 points, antimeridian-aware
  containment/intersection/centre, fixed-point rendering.
- `parse_dms` and `format_dms`: decimal degrees and degrees/minutes/seconds in
  the common human spellings (`° ' "`, `d/m/s`, `:`, hemisphere suffixes).
- Geohash: encode at 1–12 characters, decode to centre, cell bounds, eight
  neighbours, arbitrary adjacent cells, precision selection for a target size,
  and `geohash_cover` for the cells covering a bounding box with a cell budget.
- Open Location Code / Plus Codes: encode at 2–15 significant digits, decode,
  cell bounds, validation of full/short/padded codes, `shorten`, `recover`, and
  the eight neighbours. The implementation works in the integer grid from the
  specification.
- Maidenhead locators: encode/decode/bounds at 2–10 characters, including
  extended squares.
- RFC 5870 `geo:` URI parsing and formatting with altitude, `u=` uncertainty and
  `crs=`.
- `parse_location`, which recognises any of the notations above from one string,
  and `parse_codes`, which scans free text for codes with a documented
  false-positive guard.
- `describe_code`: notation, centre, bounds, ground size in metres and
  approximate area for a cell.
- `cmd/main`: 11 subcommands (`parse`, `geohash`, `plus`, `maidenhead`, `bbox`,
  `geouri`, `dms`, `scan`, `cover`, `info`, `demo`).
- 48 test blocks: published vectors, per-precision round-trips, deterministic
  property tests, cover checks and a robustness pass. `js` and `wasm-gc` targets
  pass locally; CI adds `wasm` and `native`.
- Documentation: `README.md`, `README.mbt.md`,
  `docs/reproducible-demo.md`, `docs/development-retrospective.md`.

### Notes

- No runtime dependencies; only the MoonBit core `math` package.
- No code was ported. Formulas come from OLC, RFC 5870, the geohash description
  and the IARU locator scheme; see the references in `README.md`.
- Scope is the notation layer only. UTM/MGRS, ellipsoidal geodesics and datum
  conversions are deliberately excluded because they belong to a separate
  projection/geodesy layer; see the scope section in the README.
- Short all-letter or all-digit geohashes are not recognised by `parse_codes`
  (which needs both a digit and a letter); direct calls to `parse_location`
  accept them.
