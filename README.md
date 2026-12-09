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


[![CI](https://github.com/sssssurf/geocodec/actions/workflows/ci.yml/badge.svg)](https://github.com/sssssurf/geocodec/actions/workflows/ci.yml)

Location codes for MoonBit: Geohash, Plus Codes, Maidenhead locators, `geo:`
URIs and degrees/minutes/seconds.

A cell code identifies a region; coordinate text identifies a point.
`parse_location` returns a `Location` carrying both the representative point and
its original semantics. It keeps region, resolution, uncertainty and source
text, and distinguishes unspecified accuracy from explicit zero uncertainty.
Conversions return a record retaining the source as well as the target.

```moonbit
let p = @geocodec.LatLng::new(39.9042, 116.4074).unwrap()
@geocodec.geohash_encode(p, 9)                 // Some("wx4g0bm6c")
@geocodec.pluscode_encode(p, code_length=10)   // Some("8PFRWC34+MX")
@geocodec.maidenhead_encode(p, precision=8)    // Some("OM89EV87")
```

## 0.5.0 review correction

Unknown accuracy is now a nullable value in the API and JSON, never numerical
zero. Unsupported CRSs are rejected at every URI parser entry point. See
[the reviewer response](docs/初审补充说明.md) and
[the API migration](docs/location-model.md#050-迁移).

```bash
moon run --target js examples/safety
node scripts/check-semantics.mjs
```

## 中文简介

`geocodec` 是一个纯 MoonBit 的「地点短码」库：支持 Geohash、Plus Codes
（Open Location Code）、Maidenhead 网格、RFC 5870 `geo:` URI 和度分秒，提供
单元边界、相邻单元、geohash 区域覆盖、自由文本中的代码扫描、单元地面尺寸报告。
它不依赖第三方包，不联网、不读文件，所有对外函数都是全函数。它**不**做
UTM/MGRS 投影、椭球测地线或坐标系转换——这些属于投影/测地线层，不在本库的
范围里。

## What it covers

| Notation | Standard / origin | Encode | Decode | Bounds | Extras |
| --- | --- | --- | --- | --- | --- |
| Geohash | Niemeyer, 2008 | 1–12 chars | centre | yes | neighbours, precision for metres, box covering |
| Plus Codes | Open Location Code | 2, 4, 6, 8, 10–15 digits | centre | yes | box covering, shorten/recover, neighbors |
| Maidenhead | IARU locator scheme | 2, 4, 6, 8, 10 chars | centre | yes | box covering, neighbors |
| Geo URI | RFC 5870 | format | parse | — | altitude, `u=`, `crs=` |
| DMS | conventional | format | parse | — | `°`, `'`, `"`, `d/m/s`, `:`, hemispheres |

On top of the codecs:

- `LatLng` and `BoundingBox`, both validated; boxes may cross the antimeridian.
- `Location`: the unified value. It keeps the notation, whether it is a cell or
  a point, the representative point, the exact region, the resolution, the
  uncertainty, the altitude/CRS and the original text.
- `parse_location`, which recognises any of the notations above from one string.
- `parse_codes`, which scans free text and returns every code it finds.
- `describe_code`, which reports the notation, the region, the ground size in
  metres and the approximate area in square metres.
- `Location::to_geouri`, which converts a cell to a point plus `;u=<covering radius>` instead of silently dropping the cell.
- `cell_cover`, which enumerates the keys for a bounding box in any of the
  three grids with a caller-supplied budget.
- A CLI that exposes every operation for a reviewer or a shell script, plus a
  one-line JSON form for scripts and AI agents.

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

`to_geouri` on a decoded cell emits a covering radius rounded outwards.
Converted locations use the propagated bound and omit u when accuracy is unknown. It loses rectangle shape. Point geo URIs retain their
original text, including explicit u=0 and input precision. Unsupported CRSs are
rejected by **both** `geouri_parse` and `parse_location` before any WGS84 value
is returned. `Location`, `GeoUri` and `LocationConversion` are readonly to
consumers. `geouri_format` preserves the validated URI, including tiny positive u.

The full semantics and conversion-loss table are in
[docs/location-model.md](docs/location-model.md). The resubmission response is
in [docs/初审补充说明.md](docs/初审补充说明.md).

## Install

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

```moonbit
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

`moon.mod` declares no third-party dependencies. Core imports ship with MoonBit.
In a checkout of this repository, run `moon run --target js examples/safety`
to exercise the public API and the review cases.

## Library examples

### Geohash

```moonbit
let p = @geocodec.LatLng::new(57.64911, 10.40744).unwrap()
let code = @geocodec.geohash_encode(p, 11).unwrap()      // "u4pruydqqvj"
let box = @geocodec.geohash_bounds(code).unwrap()
let neighbours = @geocodec.geohash_neighbors("ezs42").unwrap() // 8 cells
let nearby = @geocodec.geohash_adjacent("ezs42", 1, -1).unwrap()
```

`geohash_cover` returns the keys that points in the box can encode to at the
requested precision, with a limit on the number of distinct cells. The same
split rule governs `geohash_encode`. A box ending at `180` includes the key for
the shared `-180` meridian. Use `describe_cell(code, GeoHash)` when the grid is
known. An ambiguous bare string such as `dr` is interpreted as Maidenhead by
automatic detection.

```moonbit
let beijing = @geocodec.BoundingBox::new(39.90, 116.40, 39.91, 116.41).unwrap()
let cells = @geocodec.geohash_cover(beijing, 7, max_cells=100).unwrap()
```

### Plus Codes

```moonbit
let zurich = @geocodec.LatLng::new(47.365590, 8.524997).unwrap()
let full = @geocodec.pluscode_encode(zurich, code_length=10).unwrap()
// "8FVC9G8F+6X"
let near = @geocodec.LatLng::new(47.37, 8.52).unwrap()
let short = @geocodec.pluscode_shorten(full, near).unwrap()
let again = @geocodec.pluscode_recover(short, near).unwrap()
assert_eq(again, full)
```

The encoder and decoder work in the integer grid the OLC specification defines
(`20^3 * 5^5` and `20^3 * 4^5` units per degree), so a 15-digit code decodes to
exactly the cell it was encoded from rather than to a float approximation.

### Maidenhead

```moonbit
let london = @geocodec.LatLng::new(51.5074, -0.1278).unwrap()
@geocodec.maidenhead_encode(london, precision=6)  // Some("IO91WM")
@geocodec.maidenhead_bounds("IO91WM")             // 5' x 2.5' cell
@geocodec.maidenhead_adjacent("IO91WM", 1, 0)      // Some("IO91XM")
```

### Neighbors in any grid

```moonbit
let neighbors = @geocodec.cell_neighbors("IO91WM", @geocodec.Maidenhead).unwrap()
let cell = @geocodec.describe_cell("dr", @geocodec.GeoHash).unwrap()
let nearby = cell.neighbors().unwrap()
```

The eight slots are SW, S, SE, W, E, NW, N, NE. Longitude wraps at the date
line, and latitude clamps to the polar row, where slots can repeat. The
`Location` method keeps the cell's format when its code is ambiguous, such as
`dr`. The lookup returns `None` for point formats, invalid codes and short
Plus Codes that still need a reference point.

### Any supported notation, semantics retained

```moonbit
@geocodec.parse_location("8FVC9G8F+6X")      // plus-code
@geocodec.parse_location("IO91WM")           // maidenhead
@geocodec.parse_location("wx4g0b")           // geohash
@geocodec.parse_location("geo:48.198634,16.371648;u=40")
```

### Scanning a sentence

```moonbit
let text =
  "Meet at 8FVC9G8F+6X near IO91WM, or send geo:48.198634,16.371648;u=40 and wx4g0b."
let found = @geocodec.parse_codes(text)
// 4 results: plus-code, maidenhead, geo-uri, geohash
```

Short English words such as "meet" and "send" are legal geohash strings, and a
bare number such as "12345" can also decode as one. The scanner therefore
requires a digit and a letter in a token before treating it as a geohash, and
requires at least five characters. This rule is in the API docs and covered by
a test; it trades a few exotic all-letter or all-digit geohashes for a much
lower false-positive rate in prose.

### Describing a cell

```moonbit
let loc = @geocodec.describe_code("8FVC9G8F+6X").unwrap()
// loc.kind == Cell
// loc.resolution_m ~ 13.8
// loc.uncertainty_m == Some(approximately 8.4)
// loc.area_m2 ~ 130
// loc.to_geouri() == "geo:47.3655625,8.5249375;u=8.433"
```

## Command line

```text
$ moon run --target js cmd/main -- parse "8FVC9G8F+6X"
format: plus-code
kind: cell
point: 47.365562, 8.524938
dms: 47°21′56.02″N 8°31′29.78″E
region: 47.365500,8.524875,47.365625,8.525000
resolution_m: 13.822
uncertainty_m: 8.431896802176563
cell_radius_m: 8.431896802176563
uncertainty_known: true
area_m2: 130.268
altitude_m: (none)
crs: wgs84
raw: 8FVC9G8F+6X
as_geouri: geo:47.3655625,8.5249375;u=8.433

$ moon run --target js cmd/main -- scan "Meet at 8FVC9G8F+6X near IO91WM, or send geo:48.198634,16.371648;u=40 and wx4g0b."
found: 4
plus-code: 47.365562, 8.524938 [cell, 13.8 m]
maidenhead: 51.520833, -0.125000 [cell, 5772.2 m]
geo-uri: 48.198634, 16.371648 [point, 80.0 m]
geohash: 39.905090, 116.405640 [cell, 938.2 m]

$ moon run --target js cmd/main -- neighbors IO91WM maidenhead
neighbors: 8
SW: IO91VL
S: IO91WL
SE: IO91XL
W: IO91VM
E: IO91XM
NW: IO91VN
N: IO91WN
NE: IO91XN
```

The full command list:

```text
parse, geohash, plus, maidenhead, bbox, geouri, dms,
scan, cover, cover-grid, info, neighbors, convert, json, demo
```

### Cover a map viewport

Generate candidate index keys for a closed rectangle. Precision means code
characters for Geohash and Maidenhead, and significant digits for Plus Codes.
If the unique keys exceed the supplied budget, the query returns
`CellBudgetExceeded`. Use the original rectangle to filter individual
records, since an outer grid cell can extend beyond the viewport.

```text
$ moon run --target js cmd/main -- cover-grid plus -1 179 1 -179 2 2
cells: 2
62000000+
6V000000+

$ moon run --target js cmd/main -- cover-grid maidenhead -1 179 1 -179 2 3
cover-grid: cell budget exceeded
```

West greater than east crosses the antimeridian. Keys are ordered south to
north, then by canonical longitude from -180° toward +180°. A grid boundary
uses the same cell assignment as the point encoder, and the closed +180°
edge includes the canonical -180° key. The original Geohash `cover` command
and `geohash_cover` API retain their results and ordering.

The CLI finds its subcommand after any runtime/script path a backend inserts, so
the same invocation works for `js`, `wasm-gc` and `native` targets.

For scripts and AI agents, `json` emits one line with the same model:

```text
$ moon run --target js cmd/main -- json "8FVC9G8F+6X"
{"format":"plus-code","kind":"cell","lat":47.365562499999996,"lng":8.5249375,"south":47.3655,"west":8.524875,"north":47.365625,"east":8.525,"resolution_m":13.821750000458835,"uncertainty_m":8.431896802176563,"cell_radius_m":8.431896802176563,"uncertainty_known":true,"area_m2":130.26838798611738,"altitude_m":null,"crs":"wgs84","raw":"8FVC9G8F+6X","as_geouri":"geo:47.3655625,8.5249375;u=8.433"}
```

## Examples and benchmarks

A runnable library example (not just the CLI):

```text
$ moon run --target js examples/basic
format: plus-code
kind: cell
point: 47.365562, 8.524938
region: 47.365500,8.524875,47.365625,8.525000
resolution_m: 13.822
uncertainty_m: 8.432
as_geouri: geo:47.3655625,8.5249375;u=8.433
as_geohash6: u0qj3y (828.4 m)
scanned: 3
  plus-code 47.365562, 8.524938
  maidenhead 51.520833, -0.125000
  geo-uri 48.198634, 16.371648
```

The benchmark package covers the hot paths (encoding, parsing, conversion,
covering, scanning). Run it from its directory:

```text
$ cd benchmarks && moon bench
bench: geohash encode        ~278 ns
bench: plus code encode      ~242 ns
bench: maidenhead encode     ~92 ns
bench: parse a plus code     ~2.7 µs
bench: parse a geo uri       ~2.4 µs
bench: cell to geo uri       ~759 ns
bench: point to plus cell    ~3.1 µs
bench: geohash cover         ~22.9 µs
bench: scan a sentence       ~14.8 µs
bench: region containment    ~15 ns
```

The numbers are from the local `moonc 0.10.0` run recorded in
`docs/reproducible-demo.md`; they are regression indicators, not a promise about
another machine.

## Design notes

### Plus Codes in an integer grid

The first ten OLC digits are five latitude/longitude pairs in base 20; digits
eleven to fifteen refine the cell with a 5x4 grid. Doing that with repeated
floating-point additions loses precision exactly where the cells are smallest.
This implementation converts the point to `Int64` units first (latitude
`20^3 * 5^5 = 25,000,000` per degree, longitude `20^3 * 4^5 = 8,192,000`), does
all pair and grid arithmetic with integers, and converts back once. The
15-digit round-trip is therefore exact by construction.

### Covering without unbounded work

`cell_cover` combines disjoint column ranges with the row count and checks
them against the caller's budget before generating keys. A request exceeding
that budget returns `Err(CellBudgetExceeded)`. The legacy `geohash_cover`
reports the same failure as `None`.

### Antimeridian-aware boxes

`BoundingBox` allows `west > east` to mean "crosses 180°". `contains` has two
branches, `width` adds a full turn, and the centre is normalised. Containment
uses a `1e-9` degree tolerance so a point exactly on a decimal cell edge is not
lost to floating-point representation (1e-9 degrees is about 0.1 mm).

### Total functions

Every parser checks length, character set and numeric range and returns
`Option`; the decimal parser is hand-written to avoid a raising standard
function. `parse_dms("1e999")`, `geo:0,0;u=1e999` and a 10,000-character token
all return `None` without an exception.

## Scope and related work

This library stops at the notation layer:

- **No map projection.** UTM, UPS and MGRS are not implemented.
- **No ellipsoidal geodesics.** Distances, bearings and datum shifts are not
  implemented; `geocodec` is about where a code points, not how far away it is.
- **No datum transformation.** Coordinates are WGS84; NAD27, ETRS89 and
  GCJ-02/BD-09 are out of scope.
- **No address lookup.** It does not turn "Paris" into a point, or a point into
  a street address.
- **No polygon operations.** `BoundingBox` answers containment, intersection and
  centre; point-in-polygon, buffering and tiling are other libraries' work.

These are deliberate exclusions, not missing features. The library is an
independent implementation of the notation layer: no source code was ported, and
the formulas come from the public specifications listed below.

## Tests

```text
$ moon test --target js
Total tests: 882, passed: 882, failed: 0.

$ moon test --target wasm-gc
Total tests: 882, passed: 882, failed: 0.
```

The suite is in five layers:

1. **Published vectors.** `u4pruydqqvj` and `ezs42` for geohash,
   `849VCWC8+R9` and `8FVC9G8F+6X` for Plus Codes, `IO91WM` for Maidenhead,
   and the integer-grid round-trip at 10/11/15 digits.
2. **Round-trips.** Every codec, every precision, both hemispheres, the date
   line and the poles.
3. **Property tests.** Forty deterministic pseudo-random points run through
   all three cell codecs; covers of ten random boxes are checked cell by cell.
4. **Unified model.** Cell vs point kinds, region containment, the `u=` envelope,
   `to_geouri`'s covering bound radius, and the no-invented-precision rule for
   decimal/DMS.
5. **Robustness.** Garbage strings, non-ASCII text, 10,000-character input and
   extreme numbers go through every parser without a panic.

CI enforces moonc `1.0.0-rc1` or newer. It checks, builds and tests `js`,
`wasm`, `wasm-gc` and `native`, and verifies the example outputs.
Native builds require a C compiler.

## Repository layout

```text
geo_math.mbt      angles, normalisation, fixed-point formatting
text.mbt          ASCII helpers and the exception-free decimal parser
latlng.mbt        LatLng, BoundingBox, antimeridian-aware containment
dms.mbt           degrees/minutes/seconds parsing and formatting
geohash.mbt       geohash encode/decode/bounds/neighbours/cover
grid_cover.mbt    shared row ranges, unique column segments and budget checks
pluscode.mbt      Open Location Code encode/decode/shorten/recover/neighbours
maidenhead.mbt    Maidenhead locators
geouri.mbt        RFC 5870 parser and formatter
parse.mbt         one-string detection and free-text scanning
location.mbt      the unified Location model and its conversions
location_format.mbt  notation names
cmd/main/         the CLI
benchmarks/       moon bench hot paths
examples/basic/   runnable library example
docs/             model notes, reproducible demo and development retrospective
```

## Status

The current release is 0.12.1. For bug reports, include the input code and the
notation you expected.

## License

Apache-2.0. See `LICENSE`.

## References

- Open Location Code specification and reference implementations:
  <https://github.com/google/open-location-code>
- RFC 5870, *A Uniform Resource Identifier for Geographic Locations*:
  <https://www.rfc-editor.org/rfc/rfc5870>
- G. Niemeyer, geohash (2008), as described in the geohash specification.
- IARU Maidenhead locator system.
- The MoonBit core library documentation for `math` and string handling.


Continuously checked boundary example:

```text
$ moon run --target js cmd/main -- plus 40.6 129.7 8
plus: 8QGFJP22+
point: 40.600000, 129.700000
dms: 40°36′00.00″N 129°42′00.00″E
bounds: 40.600000,129.700000,40.602500,129.702500
center: 40.601250, 129.701250
```
