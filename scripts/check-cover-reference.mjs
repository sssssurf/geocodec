// Independent BigInt reference for exact viewport keys. No network or runtime dependency.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
const cases = [];
const grids = [
  ['geohash', Array.from({length:12}, (_, i) => i + 1)],
  ['plus', [2,4,6,8,10,11,12,13,14,15]],
  ['maidenhead', [2,4,6,8,10]],
];
const locAlphabet = 'ABCDEFGHIJKLMNOPQRSTUVWX';
const olcAlphabet = '23456789CFGHJMPQRVWX';
const ghAlphabet = '0123456789bcdefghjkmnpqrstuvwxyz';
const numberText = v => v.toFixed(14).replace(/\.?0+$/, '') || '0';

function ordinal(text, start, extent, count) {
  const [whole, frac = ''] = text.replace(/^-/, '').split('.');
  const denom = 10n ** BigInt(frac.length);
  const magnitude = BigInt(whole + frac);
  const signed = text.startsWith('-') ? -magnitude : magnitude;
  const result = (signed - BigInt(start) * denom) * BigInt(count) / (BigInt(extent) * denom);
  return Math.min(count - 1, Number(result));
}
function axes(format, p) {
  if (format === 'geohash') return [2 ** Math.floor(5*p/2), 2 ** Math.ceil(5*p/2)];
  if (format === 'maidenhead') {
    const n = [18,180,4320,43200,1036800][p/2-1];
    return [n,n];
  }
  if (p <= 10) return [9 * 20 ** (p/2-1), 18 * 20 ** (p/2-1)];
  return [1440000 * 5 ** (p-10), 2880000 * 4 ** (p-10)];
}
function key(format, p, row, col) {
  if (format === 'geohash') {
    const lat = row.toString(2).padStart(Math.floor(5*p/2), '0');
    const lng = col.toString(2).padStart(Math.ceil(5*p/2), '0');
    const bits = [...lng].map((digit, i) => digit + (lat[i] || '')).join('');
    return bits.match(/.{5}/g).map(digits => ghAlphabet[parseInt(digits, 2)]).join('');
  }
  if (format === 'maidenhead') {
    let result = '';
    for (let i=p/2-1; i>=0; i--) {
      const radix = [18,10,24,10,24][i];
      const alphabet = i%2 ? '0123456789' : locAlphabet;
      result = alphabet[col%radix] + alphabet[row%radix] + result;
      col = Math.floor(col/radix);
      row = Math.floor(row/radix);
    }
    return result;
  }
  let result = '';
  for (let i=10; i<p; i++) {
    result = olcAlphabet[row%5*4 + col%4] + result;
    row = Math.floor(row/5);
    col = Math.floor(col/4);
  }
  for (let i=0; i<Math.min(5,p/2); i++) {
    result = olcAlphabet[row%20] + olcAlphabet[col%20] + result;
    row = Math.floor(row/20);
    col = Math.floor(col/20);
  }
  result = result.padEnd(8, '0');
  return result.slice(0,8) + '+' + result.slice(8);
}
function record(format, p, rows, cols, south, west, north, east) {
  const limits = [south,west,north,east].map(numberText);
  const y0 = ordinal(limits[0], -90, 180, rows);
  const y1 = ordinal(limits[2], -90, 180, rows);
  const x0 = west === 180 ? 0 : ordinal(limits[1], -180, 360, cols);
  const x1 = ordinal(limits[3], -180, 360, cols);
  const columns = new Set();
  if (west === 180 && east === 180) columns.add(0);
  else {
    const wrap = west !== 180 && west > east;
    const end = x1 + (wrap ? cols : 0);
    assert.ok(end-x0 <= 60);
    for (let i=x0; i<=end; i++) columns.add(i%cols);
    if (east === 180) columns.add(0);
  }
  const keys = [];
  for (let y=y0; y<=y1; y++) {
    for (const x of [...columns].sort((a,b) => a-b)) keys.push(key(format,p,y,x));
  }
  assert.ok(keys.length > 0 && keys.length < 100);
  cases.push([format,p,...limits,keys.join(',')].join('|'));
}
let seed = 4132609;
function pick(maximum) {
  seed = (Math.imul(seed,1664525)+1013904223) >>> 0;
  return Math.floor(seed * maximum / 2**32);
}
for (const [format,precisions] of grids) {
  for (const p of precisions) {
    const [rows,cols] = axes(format,p);
    const lat = i => -90 + i*180/rows;
    const lng = i => -180 + i*360/cols;
    for (let i=0; i<36; i++) {
      const row=pick(rows), col=pick(cols);
      record(format,p,rows,cols,lat(row+.125),lng(col+.125),
        lat(Math.min(rows,row+1.75)),lng(Math.min(cols,col+2.75)));
    }
    record(format,p,rows,cols,lat(rows-.75),lng(cols-.75),90,lng(.75));
    record(format,p,rows,cols,lat(.125),lng(cols-.75),lat(1.75),180);
    record(format,p,rows,cols,lat(.125),180,lat(1.75),lng(.75));
    record(format,p,rows,cols,0,180,0,180);
  }
}
assert.equal(cases.length,1080);

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const directory = path.join(root, '.cache/cover-reference');
const manifest = fs.readFileSync(path.join(root, 'moon.mod'), 'utf8');
const version = manifest.match(/^version\s*=\s*"([^"]+)"/m)[1];
fs.mkdirSync(directory, { recursive: true });
fs.writeFileSync(path.join(directory, 'cover-oracle.txt'), cases.join('\n') + '\n');
fs.writeFileSync(path.join(directory, 'moon.mod'),
  'name = "acceptance/geocodec-reference"\nimport { "sssssurf/geocodec@' + version + '", }\n');
fs.writeFileSync(path.join(directory, 'moon.pkg'), 'import { "sssssurf/geocodec", } for "test"\n');
fs.writeFileSync(path.join(directory, 'moon.work'),
  'members = ' + JSON.stringify(['.', root.replaceAll('\\', '/')]) + '\n');
fs.writeFileSync(path.join(directory, 'package.json'), '{"type":"commonjs"}\n');
fs.writeFileSync(path.join(directory, 'viewport_test.mbt'), String.raw`///|
extern "js" fn oracle_cases() -> String =
  #| () => require('node:fs').readFileSync('cover-oracle.txt', 'utf8')

///|
test "exact reference viewport keys at 27 precisions" {
  let mut count = 0
  for line in oracle_cases().split("\n") {
    if line.is_empty() { continue }
    let fields = line.split("|").map(fn(v) { v.to_owned() }).collect()
    let format : @geocodec.LocationFormat = match fields[0] {
      "geohash" => GeoHash
      "plus" => PlusCode
      _ => Maidenhead
    }
    let precision = @geocodec.parse_decimal(fields[1]).unwrap().to_int()
    let box = @geocodec.BoundingBox::new(@geocodec.parse_decimal(fields[2]).unwrap(), @geocodec.parse_decimal(fields[3]).unwrap(),
      @geocodec.parse_decimal(fields[4]).unwrap(), @geocodec.parse_decimal(fields[5]).unwrap()).unwrap()
    let expected = fields[6].split(",").map(fn(v) { v.to_owned() }).collect()
    assert_eq(@geocodec.cell_cover(box, format, precision, max_cells=expected.length()), Ok(expected))
    if expected.length() > 1 {
      assert_eq(@geocodec.cell_cover(box, format, precision, max_cells=expected.length()-1), Err(CellBudgetExceeded))
    }
    count += 1
  }
  assert_eq(count, 1080)
}
`);
const check = spawnSync('moon', ['test', '--target', 'js', '--package', 'acceptance/geocodec-reference'], {
  cwd: directory, encoding: 'utf8', stdio: ['ignore', 'pipe', 'inherit'],
});
if (check.error) throw check.error;
assert.equal(check.status, 0, check.stdout);
assert.match(check.stdout, /Total tests: 1, passed: 1, failed: 0\./);
console.log('Independent viewport reference: 1,080 rectangles across 27 format/precision combinations');
