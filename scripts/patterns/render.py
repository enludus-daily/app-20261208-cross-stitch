import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from PIL import Image, ImageDraw
from palette import PALETTE
def render(items, out, cell=12):
    n = len(items); cols = 6
    size = max(len(a.strip().split('\n')) for *_, a in items)
    tile = size * cell + 16
    img = Image.new('RGB', (cols * tile, ((n + cols - 1) // cols) * tile), (244, 236, 223))
    d = ImageDraw.Draw(img)
    for i, (pid, ja, en, art) in enumerate(items):
        rows = art.strip('\n').split('\n')
        ox, oy = (i % cols) * tile + 8, (i // cols) * tile + 8
        for r, row in enumerate(rows):
            for c, ch in enumerate(row):
                if ch == '.': continue
                d.rectangle([ox + c * cell, oy + r * cell, ox + c * cell + cell - 2, oy + r * cell + cell - 2], fill=PALETTE[ch][0])
    img.save(out)
