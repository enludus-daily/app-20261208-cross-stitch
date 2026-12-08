"""色つきのお絵かきロジックの解き手（行と列の推理だけ）。

各列（行）について、あり得る置き方をすべて考え、どの置き方でも同じになるマスを決める。
これを行と列で決まらなくなるまでくり返す。全部のマスが決まれば「推理だけで解ける」（解もひとつ）。
Swift の Solver（App/Sources/Model/Solver.swift）と同じ決まり。
"""


def clues(line):
    """[(色, 長さ)]。0 は空き。"""
    out = []
    prev = 0
    for v in line:
        if v == 0:
            prev = 0
            continue
        if v == prev:
            out[-1][1] += 1
        else:
            out.append([v, 1])
        prev = v
    return [tuple(c) for c in out]


def solve_line(clue, possible):
    """possible: 各マスにあり得る値の集合。新しい集合の並びを返す（矛盾なら None）。"""
    n = len(possible)
    k = len(clue)
    # reach[i][j]：マス i から、j 番目からの塊を最後まで置けるか
    reach = [[False] * (k + 1) for _ in range(n + 2)]
    reach[n][k] = True

    def fits(i, j):
        """塊 j を i から置けるなら、次の状態 (i', j+1) を返す"""
        c, l = clue[j]
        if i + l > n:
            return None
        for x in range(i, i + l):
            if c not in possible[x]:
                return None
        end = i + l
        if j + 1 < k and clue[j + 1][0] == c:
            if end >= n or 0 not in possible[end]:
                return None
            return end + 1
        return end

    for i in range(n, -1, -1):
        for j in range(k, -1, -1):
            if i == n and j == k:
                continue
            ok = False
            if i < n and 0 in possible[i] and reach[i + 1][j]:
                ok = True
            if not ok and j < k:
                nxt = fits(i, j)
                if nxt is not None and reach[nxt][j + 1]:
                    ok = True
            reach[i][j] = ok
    if not reach[0][0]:
        return None
    # 前から、届く状態だけたどって、マスにあり得る値を集める
    seen = [[False] * (k + 1) for _ in range(n + 2)]
    seen[0][0] = True
    newp = [set() for _ in range(n)]
    for i in range(n + 1):
        for j in range(k + 1):
            if not seen[i][j] or not reach[i][j]:
                continue
            if i < n and 0 in possible[i] and reach[i + 1][j]:
                newp[i].add(0)
                seen[i + 1][j] = True
            if j < k:
                nxt = fits(i, j)
                if nxt is not None and reach[nxt][j + 1]:
                    c, l = clue[j]
                    for x in range(i, i + l):
                        newp[x].add(c)
                    if nxt > i + l:
                        newp[i + l].add(0)
                    seen[nxt][j + 1] = True
    return newp


def solve(rows_clues, cols_clues, colors):
    """推理だけで解く。(解けたか, 回した周の数, 決めた手の数) を返す"""
    h, w = len(rows_clues), len(cols_clues)
    allv = {0} | set(colors)
    grid = [[set(allv) for _ in range(w)] for _ in range(h)]
    passes = 0
    changed = True
    while changed:
        changed = False
        passes += 1
        for r in range(h):
            res = solve_line(rows_clues[r], grid[r])
            if res is None:
                return False, passes
            for c in range(w):
                if res[c] != grid[r][c]:
                    grid[r][c] = res[c]
                    changed = True
        for c in range(w):
            col = [grid[r][c] for r in range(h)]
            res = solve_line(cols_clues[c], col)
            if res is None:
                return False, passes
            for r in range(h):
                if res[r] != grid[r][c]:
                    grid[r][c] = res[r]
                    changed = True
    done = all(len(grid[r][c]) == 1 for r in range(h) for c in range(w))
    return done, passes
