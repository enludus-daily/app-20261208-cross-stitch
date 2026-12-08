"""アイコン：生成りの布の上のぶなの刺繍枠に、クロスステッチのハート（1024×1024、透過なし）"""
from PIL import Image, ImageDraw
import os
S = 1024
img = Image.new('RGB', (S, S), (242, 232, 213))
d = ImageDraw.Draw(img)
for y in range(0, S, 12):
    d.line([(0, y), (S, y)], fill=(230, 217, 192), width=2)
for x in range(0, S, 12):
    d.line([(x, 0), (x, S)], fill=(234, 222, 199), width=2)
c, R = S // 2, 400
d.ellipse([c - R, c - R + 20, c + R, c + R + 20], fill=(250, 244, 232))
# 枠
d.ellipse([c - R - 10, c - R + 10, c + R + 10, c + R + 30], outline=(168, 116, 63), width=14)
d.ellipse([c - R + 10, c - R + 30, c + R - 10, c + R + 10], outline=(210, 160, 106), width=46)
# 金具
d.rounded_rectangle([c - 46, c - R - 40, c + 46, c - R + 40], radius=12, fill=(201, 160, 72))
d.rectangle([c - 14, c - R - 80, c + 14, c - R - 40], fill=(180, 140, 60))
heart = [
    "..........",
    ".rrr..rrr.",
    "rpprrrrrrr",
    "rprrrrrrrr",
    "rrrrrrrrrr",
    ".rrrrrrrr.",
    "..rrrrrr..",
    "...rrrr...",
    "....rr....",
]
cell = 52
ox, oy = c - cell * 5, c - cell * 4 - 10
col = {'r': (212, 71, 95), 'p': (240, 154, 173)}
for r, row in enumerate(heart):
    for k, ch in enumerate(row):
        if ch == '.':
            continue
        x0, y0 = ox + k * cell + 9, oy + r * cell + 9
        x1, y1 = x0 + cell - 18, y0 + cell - 18
        rgb = col[ch]
        dark = tuple(int(v * 0.82) for v in rgb)
        d.line([(x0, y1), (x1, y0)], fill=dark, width=14)
        d.line([(x0, y0), (x1, y1)], fill=rgb, width=14)
out = os.path.join(os.path.dirname(__file__), '..', '..', 'App/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png')
img.save(out)
print('ok', out)
