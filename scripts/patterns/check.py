import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from solver import clues, solve
from small import SMALL

def parse(art):
    rows = [r for r in art.strip('\n').split('\n')]
    return rows

def check(items, size):
    bad = []
    for pid, ja, en, art in items:
        rows = parse(art)
        if len(rows) != size or any(len(r) != size for r in rows):
            print('SIZE', pid, [len(r) for r in rows]); bad.append(pid); continue
        keys = sorted({ch for r in rows for ch in r if ch != '.'})
        idx = {k: i + 1 for i, k in enumerate(keys)}
        g = [[idx.get(ch, 0) for ch in r] for r in rows]
        rc = [clues(r) for r in g]
        cc = [clues([g[r][c] for r in range(size)]) for c in range(size)]
        ok, passes = solve(rc, cc, list(idx.values()))
        print(('OK ' if ok else 'NG '), pid, passes, ''.join(keys))
        if not ok: bad.append(pid)
    return bad

if __name__ == '__main__':
    print('bad:', check(SMALL, 10))
