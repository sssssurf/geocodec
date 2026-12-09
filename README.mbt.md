# geocodec

Version **0.12.1** tightens DMS parsing and exact viewport containment.
Positive uncertainty envelopes round outward, even below grid resolution.
The shared rectangle query is checked against 1,080 independent reference cases.
[December acceptance and reproducible scenarios](docs/十二月验收.md)

Use moonc `1.0.0-rc1` or newer. [Official toolchain download](https://www.moonbitlang.com/download/)


Version 0.6.0 fixes the formal acceptance finding: `(40.6,129.7)` at length 8
now yields **8QGFJP22+**. All 766 pinned official OLC vectors run continuously,
including all 13 encoding mismatches reproduced against 0.5.0. Coordinates are
quantized from their shortest round-trip decimal spelling with integer decimal
arithmetic, preserving adjacent floating-point values on either side of a
boundary. See [conformance evidence](docs/pluscode-conformance.md) and the
[formal review response](docs/正式验收修正说明.md).


[![CI](https://github.com/sssssurf/geocodec/actions/workflows/ci.yml/badge.svg)](https://github.com/ssssurf/geocodec/actions/workflows/ci.yml)

Location codes for MoonBit: Geohash, Plus Codes, Maidenhead locators, `geo:`
URIs and degrees/minutes/seconds.

`geocodec` converts between the short codes people read, print and text. A
Geohash/Plus Code/Maidenhead string denotes a cell with an extent; a decimal
pair, DMS pair or `geo:` URI denotes a point, optionally with `u=`. The parser
returns a `Location` that keeps the notation, the representative point, the
exact region, the resolution, the uncertainty and the original text, so a
conversion can say what it lost instead of silently returning a centre.

```moonbit nocheck
let p = @geocodec.LatLng::new(39.9042, 116.4074).unwrap()
@geocodec.geohash_encode(p, 9)                 // Some("wx4g0bm6c")
@geocodec.pluscode_encode(p, code_length=10)   // Some("8PFRWC34+MX")
@geocodec.maidenhead_encode(p, precision=8)    // Some("OM89EV87")
```

## Coverage

| Notation | Encoding | Decoding | Bounds | Extras |
| --- | --- | --- | --- | --- |
| Geohash | 1–12 characters | centre | yes | neighbours, covering, precision for metres |
| Plus Codes | 2, 4, 6, 8, 10–15 digits | centre | yes | box covering, shorten/recover, neighbors |
| Maidenhead | 2, 4, 6, 8, 10 characters | centre | yes | box covering, neighbors |
| Geo URI | RFC 5870 | RFC 5870 | — | altitude, uncertainty, CRS |
| DMS | format | parse | — | symbols, `d/m/s`, colons, hemispheres |

Plus `LatLng`, `BoundingBox` (antimeridian aware), the `Location` model
(`kind`, `region`, `resolution_m`, `uncertainty_m`, `area_m2`, `raw`),
`parse_location`, `parse_codes` for free text, `describe_code` for automatic
grid detection and `describe_cell(code, format)` when the grid is known,
`Location::to_geouri` for a bounded cell→point conversion,
`Location::to_cell` for explicit point→cell quantisation, and `cell_cover`
for box coverage in the selected grid.

## Install and run

Add the library from your MoonBit project's root:

```bash
moon add sssssurf/geocodec
```

### Quick start with Mooncakes

For a clean project, pin the published version:

```bash
moon new geocodec-demo --user example
cd geocodec-demo
moon add sssssurf/geocodec@0.12.1
```

Replace `cmd/main/moon.pkg` with:

```text
import {
  "sssssurf/geocodec",
}

pkgtype(kind: "executable")
```

Replace `cmd/main/main.mbt` with:

```moonbit nocheck
fn main {
  let point = @geocodec.LatLng::new(40.6, 129.7).unwrap()
  println(@geocodec.pluscode_encode(point, code_length=8).unwrap())
  let location = @geocodec.parse_location("geo:48.198634,16.371648;u=40").unwrap()
  println(location.to_geouri())
  let box = @geocodec.BoundingBox::new(-1.0, 179.0, 1.0, -179.0).unwrap()
  println(@geocodec.cell_cover(box, @geocodec.PlusCode, 2, max_cells=2).unwrap().join(","))
}
```

Run `moon run --target js cmd/main` from the project root. Expected output:

```text
8QGFJP22+
geo:48.198634,16.371648;u=40
62000000+,6V000000+
```

In a checkout of this repository, run the CLI and public API example:

```bash
moon run --target js cmd/main -- demo
moon run --target js examples/safety
```

The CLI has the subcommands `parse`, `geohash`, `plus`, `maidenhead`, `bbox`,
`geouri`, `dms`, `scan`, `cover`, `cover-grid`, `info`, `neighbors`, `convert`,
`json` and `demo`. `json`
emits one line for scripts and AI agents. See `README.md` in the repository for
recorded output, the runnable `examples/basic` package and the `benchmarks`
package.

## Grid neighbors

```moonbit nocheck
let neighbors = @geocodec.cell_neighbors("IO91WM", @geocodec.Maidenhead).unwrap()
println(neighbors[4]) // IO91XM, the east neighbor
```

Use `cell_neighbors` with any of the three grid formats or call `neighbors()`
on a `Location` already described as a cell. The eight slots are SW, S, SE, W,
E, NW, N, NE. Longitude wraps at the date line, and latitude clamps at the
poles. Point formats and incomplete Plus Codes return `None`.

## Viewport coverage

Use `cell_cover(box, format, precision, max_cells=1000)` for the distinct
keys that points in the closed rectangle encode to. West greater than east
crosses the date line. The result is ordered by latitude then canonical
longitude. The API checks the whole result against the budget and returns
`Err(CellBudgetExceeded)` without emitting partial keys.

## One model, two families

Geohash, Plus Codes and Maidenhead denote **cells**. Decimal and DMS pairs and
`geo:` URIs denote **points**, optionally with explicit uncertainty.

| Field | Meaning |
| --- | --- |
| format / kind | notation and Cell/Point |
| point / region | representative point and exact cell or conservative u envelope |
| resolution_m | approximate cell size, point uncertainty diameter, or 0 |
| uncertainty_m | `Double?`: None means unknown; Some(0) means explicit zero |
| cell_radius_m | optional geometric cell radius; independent of source accuracy |
| area_m2 | approximate or nominal envelope area |
| altitude_m / crs / raw | source altitude, CRS label and original notation |

`Location::convert_to_cell(format, precision)` returns a `LocationConversion`
containing `source`, `target`, `center_shift_bound_m` and an optional
`uncertainty_bound_m`. Converting a 40 m uncertain point to a 13.8 m cell
does not improve its accuracy: the original 40 m survives in source, and the
bound relative to the new centre is about 47.428 m. An unspecified source
accuracy remains unspecified. Both `to_cell` and `convert_to_cell` propagate
this state into the target, including chained conversions. `uncertainty_known()`
is derived from the optional bound; `uncertainty_bounds()` returns None when
no physical-position envelope is known.

Use `describe_cell("dr", @geocodec.GeoHash)` for a known Geohash. Bare `dr`
also matches Maidenhead, which takes precedence in automatic detection.

`to_geouri` on a decoded cell emits a covering radius rounded outwards.
Converted locations use the propagated bound and omit u when accuracy is unknown. It loses rectangle shape. Point geo URIs retain their
original text, including explicit u=0 and input precision. Unsupported CRSs are
rejected by **both** `geouri_parse` and `parse_location` before any WGS84 value
is returned. `Location`, `GeoUri` and `LocationConversion` are readonly to
consumers. `geouri_format` preserves the validated URI, including tiny positive u.

The full semantics and conversion-loss table are in
[docs/location-model.md](docs/location-model.md). The resubmission response is
in [docs/初审补充说明.md](docs/初审补充说明.md).

## Boundaries

This is the notation layer only. It does not implement UTM/MGRS, ellipsoidal
geodesics, datum transformations (GCJ-02/BD-09), address lookup or polygon
operations; those belong to separate projection/geodesy layers.

## Tests

882 test blocks: published vectors, round-trips at every precision, deterministic
property tests, cover checks, unified-model conversion checks and a robustness
pass over malformed input. CI checks, builds and tests `js`, `wasm`, `wasm-gc`
and `native`. Native builds require a C compiler. CI also runs the examples,
CLI checks and `moon bench`.

The IARU 2017 ten-character Maidenhead subdivision is 24 by 24. Version 0.8.0
used an incorrect final cell size. Re-encode affected ten-character locators
from their original coordinates when migrating to 0.9.0. Shorter locators retain
the same subdivision scheme.

## License

Apache-2.0. Official OLC test fixtures retain their license and provenance;
see THIRD_PARTY_NOTICES.md. Formulas come from the OLC specification, RFC 5870, the geohash
description and the IARU locator scheme; no code was ported.
