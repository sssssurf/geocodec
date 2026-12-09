// Exercise the actual CLI consumed by map applications, independently of the
// library tests. No network, publishing or credentials are involved.
import fs from 'node:fs';
import path from 'node:path';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const directory = path.join(root, '.cache/semantic-checks');
fs.mkdirSync(directory, { recursive: true });
let sequence = 0;
function run(args, cwd = root, expectSuccess = true) {
  const file = path.join(directory, `${sequence++}.log`);
  const fd = fs.openSync(file, 'w');
  const errFile = file + '.stderr';
  const errFd = fs.openSync(errFile, 'w');
  let result;
  try { result = spawnSync('moon', args, { cwd, stdio: ['ignore', fd, errFd] }); }
  finally { fs.closeSync(fd); fs.closeSync(errFd); }
  if (result.error) throw result.error;
  const output = fs.readFileSync(file, 'utf8').replace(/\r\n/g, '\n').trim();
  const diagnostics = fs.readFileSync(errFile, 'utf8').replace(/\r\n/g, '\n').trim();
  if (diagnostics && expectSuccess) process.stderr.write(diagnostics + '\n');
  assert.equal(result.status === 0, expectSuccess, output + '\n' + diagnostics);
  return result.status === 0 ? output : output + '\n' + diagnostics;
}
function cli(...args) { return run(['run', '--target', 'js', 'cmd/main', '--', ...args]); }
const unknown = JSON.parse(cli('json', 'geo:1,2'));
assert.equal(unknown.uncertainty_m, null);
assert.equal(unknown.uncertainty_known, false);
assert.equal(unknown.cell_radius_m, null);
assert.equal(unknown.crs, 'wgs84');
assert.equal(unknown.as_geouri, 'geo:1,2');
const exact = JSON.parse(cli('json', 'geo:1,2;u=0'));
assert.equal(exact.uncertainty_m, 0);
assert.equal(exact.uncertainty_known, true);
assert.equal(exact.as_geouri, 'geo:1,2;u=0');
assert.equal(exact.south, exact.north);
assert.equal(exact.west, exact.east);
const subGrid = JSON.parse(cli('json', 'geo:50,17;u=0.0000000000001'));
assert.equal(subGrid.uncertainty_m, 1e-13);
assert.ok(subGrid.south < 50 && subGrid.north > 50);
assert.ok(subGrid.west < 17 && subGrid.east > 17);
assert.ok(JSON.parse(cli('json', '30 0 0 N,179.9 59 59 E')).error);
const tiny = 'geo:1.123456789123,2.987654321987;u=0.0000001';
const precise = JSON.parse(cli('json', tiny));
assert.ok(precise.uncertainty_m > 0 && precise.uncertainty_m < 0.000001);
assert.equal(precise.lat, 1.123456789123);
assert.equal(precise.as_geouri, tiny);
for (const crs of ['custom-grid', 'gcj02', 'epsg-3857']) {
  assert.ok(JSON.parse(cli('json', `geo:1,2;crs=${crs}`)).error);
  assert.equal(cli('geouri', `geo:1,2;crs=${crs}`), 'geouri: not a valid geo: URI');
}
const conversion = cli('convert', 'geo:1,2', 'plus', '10');
assert.equal((conversion.match(/uncertainty_m: \(unspecified\)/g) || []).length, 2);
assert.ok(!/as_geouri: .*;u=/.test(conversion));
const known = cli('convert', 'geo:48.198634,16.371648;u=40', 'plus', '15');
const targetBound = known.split('converted:')[1].match(/^uncertainty_m: ([\d.]+)/m);
assert.ok(Number(targetBound?.[1]) >= 40);
const collision = cli('convert', 'geo:40.77,-73.95;u=40', 'geohash', '2').split('converted:')[1];
assert.match(collision, /^\s*format: geohash\n/);
assert.match(collision, /^region: 39\.375000,-78\.750000,45\.000000,-67\.500000$/m);
assert.match(collision, /^raw: dr$/m);
const pole = JSON.parse(cli('json', 'C2X2X2X2+X2R'));
assert.equal(pole.north, 90);
assert.equal(pole.west, -180);
for (const uri of ['geo:090,0', 'geo:90.0000000000000001,0', 'geo:0,180.0000000000000001']) {
  assert.ok(JSON.parse(cli('json', uri)).error);
}
const decimal = JSON.parse(cli('json', '1.123456789123,2.123456789123'));
assert.equal(decimal.as_geouri, 'geo:1.123456789123,2.123456789123');
const maidenhead = cli('maidenhead', '51.5074', '-0.1278', '10');
assert.match(maidenhead, /^maidenhead: IO91WM41PS$/m);
const locatorPole = JSON.parse(cli('json', 'RR99XX99XX'));
assert.equal(locatorPole.format, 'maidenhead');
assert.equal(locatorPole.north, 90);
assert.equal(locatorPole.east, 180);
// The same code can designate different grids. Verify the entire CLI result,
// including all directional slots and duplicate slots at a polar row.
const directions = ['SW', 'S', 'SE', 'W', 'E', 'NW', 'N', 'NE'];
for (const [format, code, expected] of [
  ['geohash', 'dr', ['dn', 'dq', 'dw', 'dp', 'dx', 'f0', 'f2', 'f8']],
  ['maidenhead', 'dr', ['CQ', 'DQ', 'EQ', 'CR', 'ER', 'CR', 'DR', 'ER']],
  ['plus', '8FVC9G8F+6X', [
    '8FVC9G8F+5W', '8FVC9G8F+5X', '8FVC9G8G+52', '8FVC9G8F+6W',
    '8FVC9G8G+62', '8FVC9G8F+7W', '8FVC9G8F+7X', '8FVC9G8G+72',
  ]],
]) {
  const lines = expected.map((value, index) => directions[index] + ': ' + value);
  assert.equal(cli('neighbors', code, format), ['neighbors: 8', ...lines].join('\n'));
}
assert.equal(cli('neighbors', '9G8F+6X', 'plus'), 'neighbors: invalid or incomplete grid code');
assert.equal(cli('neighbors', 'geo:1,2', 'geo-uri'), 'neighbors: format must be geohash, plus or maidenhead');
for (const [format, precision, expected] of [
  ['geohash', '1', ['2', 'r', '8', 'x']],
  ['plus', '2', ['62000000+', '6V000000+']],
  ['maidenhead', '2', ['AI', 'RI', 'AJ', 'RJ']],
]) {
  const input = ['cover-grid', format, '-1', '179', '1', '-179', precision];
  assert.equal(cli(...input, String(expected.length)), ['cells: ' + expected.length, ...expected].join('\n'));
  assert.equal(cli(...input, String(expected.length - 1)), 'cover-grid: cell budget exceeded');
}
assert.equal(cli('cover-grid', 'plus', '-90', '-180', '90', '180', '15', '2147483647'),
  'cover-grid: cell budget exceeded');
assert.equal(cli('cover-grid', 'plus', '0', '0', '0', '0', '2.5'), 'cover-grid: invalid grid precision');
assert.equal(cli('cover-grid', 'plus', '0', '0', '0', '0', '2', '2147483648'),
  'cover-grid: invalid cell budget');
assert.equal(cli('cover-grid', 'plus', '90', '0', '-90', '0', '2'), 'cover-grid: not a valid box');
const example = run(['run', '--target', 'js', 'examples/safety']);
assert.equal(example, fs.readFileSync(path.join(root, 'examples/safety/expected.txt'), 'utf8').trim());

// A separate package cannot forge the validated CRS/accuracy state. This also
// prevents externally replacing None with zero via a functional struct update.
const consumer = path.join(directory, 'consumer');
fs.mkdirSync(consumer, { recursive: true });
const version = fs.readFileSync(path.join(root, 'moon.mod'), 'utf8').match(/version\s*=\s*"([^"]+)"/)[1];
fs.writeFileSync(path.join(consumer, 'moon.mod'),
  `name = "safety/consumer"\nimport { "sssssurf/geocodec@${version}", }\n`);
fs.writeFileSync(path.join(consumer, 'moon.pkg'),
  'import { "sssssurf/geocodec", }\npkgtype(kind: "executable")\n');
fs.writeFileSync(path.join(consumer, 'moon.work'),
  `members = [".", "${root.replaceAll('\\', '/')}"]\n`);
const readme = fs.readFileSync(path.join(root, 'README.md'), 'utf8');
const quickStart = readme.split('### Quick start with Mooncakes')[1]?.split(/^## /m)[0];
const program = quickStart?.match(/```moonbit\r?\n([\s\S]*?)```/)?.[1];
const expected = [...(quickStart?.matchAll(/```text\r?\n([\s\S]*?)```/g) ?? [])].at(-1)?.[1];
assert.ok(program && expected, 'README quick start must contain code and expected output');
fs.writeFileSync(path.join(consumer, 'main.mbt'), program);
assert.equal(run(['run', '--target', 'js', '.'], consumer), expected.replaceAll('\r\n', '\n').trim());
for (const forged of [
  'fn main { let loc = @geocodec.parse_location("geo:1,2").unwrap(); let bad = { ..loc, uncertainty_m: Some(0.0) }; println(bad.raw) }',
  'fn main { let uri = @geocodec.geouri_parse("geo:1,2").unwrap(); let bad = { ..uri, crs: Some("custom-grid") }; println(bad.raw) }',
]) {
  fs.writeFileSync(path.join(consumer, 'main.mbt'), forged + '\n');
  const rejected = run(['check', '--target', 'js'], consumer, false);
  assert.match(rejected, /readonly|read.only|not.*public|cannot.*creat|cannot.*construct/i);
}
fs.writeFileSync(path.join(consumer, 'main.mbt'), program);
const report = { status: 'passed', checks: ['CLI null versus zero', 'tiny positive u and coordinate precision',
  'outward positive uncertainty and rejected mixed fractional DMS',
  'unsupported CRS in JSON/geouri', 'unknown and known conversion bounds',
  'typed Geohash conversion and exact polar bounds', 'WGS84 decimal limits before rounding',
  'decimal point keeps its coordinates in geo URI',
  'ten-character Maidenhead and polar rectangle',
  'three CLI grids, polar direction slots, and rejected short Plus Codes',
  'three date-line cover modes, exact budgets, and invalid request diagnostics',
  'public safety example and README quick start', 'external Location and GeoUri forgery rejected'],
  date: new Date().toISOString() };
fs.writeFileSync(path.join(directory, 'report.json'), JSON.stringify(report, null, 2) + '\n');
console.log('Semantic consumer checks passed');
