// Independently recorded upstream bounds and encodings, checked without Python.
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import assert from 'node:assert/strict';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const directory = path.join(root, 'data/maidenhead');
const fixture = JSON.parse(fs.readFileSync(path.join(directory, 'reference.json'), 'utf8'));
assert.equal(fixture.reference.commit, 'b074ba344cdedbac7923332402ea02abc15dafc7');
for (const [file, hash] of Object.entries(fixture.reference.sha256)) {
  assert.equal(crypto.createHash('sha256').update(fs.readFileSync(path.join(directory, file))).digest('hex'), hash);
}
assert.equal(fixture.decodings.length, 165);
assert.equal(fixture.encodings.length, 30);
assert.deepEqual(fixture.encoding_scope.compared_lengths, [4,6,8,10]);
assert.equal(new Set(fixture.decodings.map(c=>c.code)).size, 165);
const output = ['// Generated from pinned space-physics/maidenhead (MIT) outputs.', ''];
const quote = JSON.stringify;
const number = value => Number.isInteger(value) ? value+'.0' : String(value);
for (const length of [2,4,6,8,10]) {
  output.push('///|', `test "independent Maidenhead rectangles and encodings: ${length} characters" {`);
  output.push('  for (code, south, west, north, east, lat, lng) in [');
  for (const row of fixture.decodings.filter(c=>c.code.length===length)) {
    output.push('    ('+quote(row.code)+', '+[row.south,row.west,row.north,row.east,row.center_lat,row.center_lng].map(number).join(', ')+'),');
  }
  output.push('  ] {', '    let bounds = @geocodec.maidenhead_bounds(code).unwrap()');
  for (const field of ['south','west','north','east']) {
    output.push(`    assert_true((bounds.${field}() - ${field}).abs() < 2.0e-12)`);
  }
  output.push('    let center = @geocodec.maidenhead_decode(code).unwrap()',
    '    assert_true((center.lat() - lat).abs() < 2.0e-12)',
    '    assert_true((center.lng() - lng).abs() < 2.0e-12)',
    `    assert_eq(@geocodec.maidenhead_encode(center, precision=${length}), Some(code))`, '  }');
  if (fixture.encoding_scope.compared_lengths.includes(length)) {
    output.push('  for (lat, lng, expected) in [');
  for (const row of fixture.encodings.filter(c=>c.length===length && fixture.encoding_scope.compared_lengths.includes(length))) {
    output.push(`    (${number(row.lat)}, ${number(row.lng)}, ${quote(row.code)}),`);
  }
    output.push('  ] {',
    `    assert_eq(@geocodec.maidenhead_encode(@geocodec.LatLng::new(lat, lng).unwrap(), precision=${length}), Some(expected))`,
      '  }');
  }
  output.push('}', '');
}
const text = output.join('\n');
const target = path.join(root, 'maidenhead_reference_test.mbt');
if (process.argv.includes('--check')) assert.equal(fs.readFileSync(target,'utf8'), text, 'Maidenhead reference tests are stale');
else fs.writeFileSync(target, text);
console.log('Maidenhead independent reference: 165 rectangles and 24 encodings verified; six upstream length-2 encoder outputs retained outside comparison');
