"""図案を整えて（推理だけで解けるか確かめ、だめなら少しだけ直す）、Swift のデータと見本の画像を書き出す。

使い方: python3 scripts/patterns/gen.py
- App/Sources/Model/PatternData.swift を書き出す
- scripts/patterns/preview.png に全部の図案を並べる（目で確かめる用）
"""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from solver import clues, solve
from fix import fix
from small import SMALL
from large import MEDIUM, LARGE
from palette import PALETTE
from render import render

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))

# 季節の図案（Pro）
SEASONAL = {'snowman', 'pine', 'mitten', 'pumpkin', 'sock', 'mug', 'gift', 'candle', 'watermelon', 'icecream'}

def main():
    out, items = [], []
    for group, size in ((SMALL, 10), (MEDIUM, 15), (LARGE, 20)):
        for pid, ja, en, art in group:
            rows = art.strip('\n').split('\n')
            assert len(rows) == size and all(len(r) == size for r in rows), pid
            ok, fixed = fix(rows)
            assert ok, pid
            changed = sum(a[i] != b[i] for a, b in zip(rows, fixed) for i in range(size))
            assert changed <= 4, (pid, changed)
            keys = sorted({ch for r in fixed for ch in r if ch != '.'})
            idx = {k: i + 1 for i, k in enumerate(keys)}
            g = [[idx.get(ch, 0) for ch in r] for r in fixed]
            rc = [clues(r) for r in g]
            cc = [clues([g[r][c] for r in range(size)]) for c in range(size)]
            solved, passes = solve(rc, cc, list(idx.values()))
            assert solved, pid
            if changed: print(f'{pid}: {changed} マス直した')
            items.append((pid, ja, en, '\n'.join(fixed)))
            out.append((pid, ja, en, size, keys, fixed, pid in SEASONAL))
    lines = ['// scripts/patterns/gen.py が作る。手で直さない（図案は scripts/patterns/*.py）。', '',
             'enum PatternData {', '    static let all: [Pattern] = [']
    for pid, ja, en, size, keys, rows, seasonal in out:
        threads = ', '.join(f'.{k_name(k)}' for k in keys)
        art = ', '.join(f'"{r}"' for r in rows)
        lines.append(f'        Pattern(id: "{pid}", ja: "{ja}", en: "{en}", seasonal: {str(seasonal).lower()}, threads: [{threads}], art: [{art}]),')
    lines += ['    ]', '}', '']
    open(os.path.join(ROOT, 'App/Sources/Model/PatternData.swift'), 'w').write('\n'.join(lines))
    render(items, os.path.join(os.path.dirname(__file__), 'preview.png'))
    print(f'{len(out)} 枚（10×10 {len(SMALL)}・15×15 {len(MEDIUM)}・20×20 {len(LARGE)}）')

NAMES = {'r': 'rose', 'p': 'blush', 'o': 'terracotta', 'y': 'mustard', 'g': 'sage', 'G': 'forest', 'b': 'cornflower',
         'n': 'navy', 'l': 'lavender', 'w': 'walnut', 'k': 'charcoal', 't': 'teal', 's': 'sky', 'e': 'silver'}
def k_name(k): return NAMES[k]

if __name__ == '__main__':
    main()
