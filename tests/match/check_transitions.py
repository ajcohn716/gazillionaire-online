"""Compare button-driven transitions with the seed-1234 TCP fixture."""
import hashlib
from pathlib import Path
import sys

# Button IDs and direct operation names differ. Compare revision, week, seat,
# both phases, cumulative opponent turns, random draw count and first winner.
expected = '849e0650afe1a5dce5307f376669063b9b5135f62c9d113e1397cec5ee49b60f'
rows = []
for line in Path(sys.argv[1]).read_text().splitlines():
    if line.startswith('step '):
        fields = line.split()
        if len(fields) != 11:
            raise SystemExit('Malformed step')
        rows.append(' '.join(fields[:5] + fields[7:]))
if len(rows) != 3237 or hashlib.sha256(('\n'.join(rows)+'\n').encode()).hexdigest() != expected:
    raise SystemExit(f'Unexpected transition trace ({len(rows)} steps)')
print('PASS all 3237 transitions matched the TCP fixture')
