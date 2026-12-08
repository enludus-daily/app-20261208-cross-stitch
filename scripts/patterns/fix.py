"""解けない図案を、なるべく少ないマスの変更で解けるようにする案を出す（貪欲）。"""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from solver import clues, solve_line

def grid_state(g, cols):
    h, w = len(g), len(g[0])
    rc = [clues(r) for r in g]
    cc = [clues([g[r][c] for r in range(h)]) for c in range(w)]
    allv = {0} | set(cols)
    grid = [[set(allv) for _ in range(w)] for _ in range(h)]
    changed = True
    while changed:
        changed = False
        for r in range(h):
            res = solve_line(rc[r], grid[r])
            for c in range(w):
                if res[c] != grid[r][c]: grid[r][c] = res[c]; changed = True
        for c in range(w):
            res = solve_line(cc[c], [grid[r][c] for r in range(h)])
            for r in range(h):
                if res[r] != grid[r][c]: grid[r][c] = res[r]; changed = True
    return [(r, c) for r in range(h) for c in range(w) if len(grid[r][c]) > 1]

def fix(rows, max_changes=4):
    keys = sorted({ch for r in rows for ch in r if ch != '.'})
    idx = {k: i + 1 for i, k in enumerate(keys)}
    inv = {v: k for k, v in idx.items()}; inv[0] = '.'
    g = [[idx.get(ch, 0) for ch in r] for r in rows]
    cols = list(idx.values())
    for _ in range(max_changes):
        und = grid_state(g, cols)
        if not und: break
        best = None
        cand = set()
        for (r, c) in und:
            for dr in (-1, 0, 1):
                for dc in (-1, 0, 1):
                    rr, cc_ = r + dr, c + dc
                    if 0 <= rr < len(g) and 0 <= cc_ < len(g[0]): cand.add((rr, cc_))
        for (r, c) in cand:
            old = g[r][c]
            # 近くの色か空きに変える
            near = {g[r2][c2] for r2 in range(max(0,r-1), min(len(g),r+2)) for c2 in range(max(0,c-1), min(len(g[0]),c+2))}
            for v in near | {0}:
                if v == old: continue
                g[r][c] = v
                n = len(grid_state(g, cols))
                if best is None or n < best[0]: best = (n, r, c, v)
                g[r][c] = old
        _, r, c, v = best
        g[r][c] = v
    ok = not grid_state(g, cols)
    return ok, [''.join(inv[v] for v in row) for row in g]

if __name__ == '__main__':
    from small import SMALL
    names = sys.argv[1:]
    for pid, ja, en, art in SMALL:
        if pid not in names: continue
        rows = art.strip('\n').split('\n')
        ok, out = fix(rows)
        print(pid, ok)
        for a, b in zip(rows, out): print(a, ' ', b, '' if a == b else '*')
