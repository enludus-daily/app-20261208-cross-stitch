import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from fix import fix, grid_state
def test(art):
    rows = art.strip('\n').split('\n')
    keys = sorted({ch for r in rows for ch in r if ch != '.'})
    idx = {k: i + 1 for i, k in enumerate(keys)}
    g = [[idx.get(ch, 0) for ch in r] for r in rows]
    und = grid_state(g, list(idx.values()))
    print('OK' if not und else f'NG {len(und)} {und[:8]}')
    if und:
        ok, out = fix(rows)
        print('fix', ok); [print(a, ' ', b, '' if a == b else '*') for a, b in zip(rows, out)]
for a in sys.stdin.read().split('---'):
    if a.strip(): test(a)
