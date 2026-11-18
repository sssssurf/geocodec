"""Execute pinned upstream Maidenhead converters. Used only to rebuild fixtures."""
import hashlib
import importlib.util
import json
from pathlib import Path
import random
import sys


root = Path(__file__).resolve().parents[1]
data = root / 'data/maidenhead'
sys.dont_write_bytecode = True


def load(name):
    source = data / ('reference_' + name + '.py')
    spec = importlib.util.spec_from_file_location(name, source)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


decoder = load('to_location')
encoder = load('to_maiden')
randomizer = random.Random(20261118)
decodings = []
for length in (2, 4, 6, 8, 10):
    codes = set()
    while len(codes) < 30:
        code = ''.join(randomizer.choice('ABCDEFGHIJKLMNOPQR' if pair == 0 else
                       'ABCDEFGHIJKLMNOPQRSTUVWX' if pair % 2 == 0 else '0123456789')
                       for pair in range(length // 2) for axis in range(2))
        codes.add(code)
    codes.update(['AA00AA00AA'[:length], 'RR99XX99XX'[:length], 'IO91WM41QS'[:length]])
    for code in sorted(codes):
        (south, west), (north, east), (lat, lon) = decoder.to_location_rect(code)
        decodings.append(dict(code=code, south=south, west=west, north=north, east=east,
                              center_lat=lat, center_lng=lon))
points = [(51.5074, -0.1278), (-33.8688, 151.2093), (39.9042, 116.4074),
          (64.1466, -21.9426), (-89.9943, 179.9913), (89.9967, -179.9931)]
encodings = [dict(lat=lat, lng=lon, length=length,
                  code=encoder.to_maiden(lat, lon, precision=length // 2).upper())
             for lat, lon in points for length in (2, 4, 6, 8, 10)]
sources = {p.name: hashlib.sha256(p.read_bytes()).hexdigest()
           for p in sorted(data.glob('reference_*.py'))}
fixture = dict(reference=dict(project='space-physics/maidenhead',
               commit='b074ba344cdedbac7923332402ea02abc15dafc7', license='MIT',
               url='https://github.com/space-physics/maidenhead', sha256=sources),
               decodings=decodings, encodings=encodings,
               encoding_scope=dict(compared_lengths=[4, 6, 8, 10],
                 excluded_length=2, reason='Pinned upstream to_maiden precision=1 gives RP for London, while its decoder places London in IO. All six raw length-2 outputs are retained; bounds and center re-encoding still cover length 2.'))
(data / 'reference.json').write_bytes((json.dumps(fixture, indent=2) + '\n').encode())
print(f'Recorded {len(decodings)} decoded rectangles and {len(encodings)} encodings')
