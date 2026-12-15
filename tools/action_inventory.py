"""Generate local review candidates, including transitive UI callback paths.

Conservative name-based analysis. Aliases, dynamic dispatch and platform
callbacks still require manual review. Never use this as a network allowlist.
"""
from pathlib import Path
import re
import csv

from paths import ROOT

signature = re.compile(r'^      (?:public|private|internal|protected) function (\w+)\(', re.M)
write = re.compile(r'(?<!\w)(?:this\.)?g\b(?:\.\w+|\[[^;\n]*?\])*\s*(?:[+*/-]?=(?!=)|\+\+|--)')
call = re.compile(r'\b(\w+)\(')
rng = re.compile(r'Math\.random\(|\bf_rnd\(')
async_call = re.compile(r'\b(?:setTimeout|setInterval|addEventListener|Timer)\(')


def inventory(text):
    matches = list(signature.finditer(text))
    names = {m[1] for m in matches}
    routines = {}
    for i, m in enumerate(matches):
        end = matches[i + 1].start() if i + 1 < len(matches) else len(text)
        body = text[m.end():end]
        name = m[1]
        if name in routines:
            raise ValueError(f'Duplicate routine {name}')
        routines[name] = (text.count('\n', 0, m.start()) + 1, len(write.findall(body)),
                          bool(rng.search(body)), bool(async_call.search(body)),
                          set(call.findall(body)) & names)
    affected = {n for n, (_, w, r, _, _) in routines.items() if w or r}
    while True:
        previous = len(affected)
        affected.update(n for n, data in routines.items() if data[-1] & affected)
        if len(affected) == previous:
            break
    for n, (line, writes, draws, timers, calls) in routines.items():
        if n.startswith('frm_') or n in affected or timers:
            yield n, line, writes, draws, timers, ','.join(sorted(calls & affected))


if __name__ == '__main__':
    rows = list(inventory((ROOT/'app/src/Gazillionaire.as').read_text()))
    with (ROOT/'build/action-inventory.tsv').open('w') as f:
        writer = csv.writer(f, delimiter='\t')
        writer.writerow(['routine', 'line', 'possible_writes', 'rng', 'async', 'state_callees'])
        writer.writerows(rows)
    print(len(rows), 'review candidates,', sum(bool(row[2]) for row in rows), 'possible direct writers')
