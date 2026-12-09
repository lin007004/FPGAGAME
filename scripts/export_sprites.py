from pathlib import Path
import json

root = Path(__file__).resolve().parents[1]
source = json.loads((root / 'art/sprites.json').read_text(encoding='utf-8'))
palette = source['palette']
assets = [source['sprites'][name] for name in ('player', 'walker', 'rusher', 'boss', 'spitter')]


def frame(rows, split, pose):
    height, width = len(rows), max(map(len, rows))
    canvas = [list('.' * 32) for _ in range(32)]
    left = (32 - width) // 2
    top = (32 - height) // 2
    for y, row in enumerate(rows):
        for x, char in enumerate(row):
            if char == '.':
                continue
            dx = dy = 0
            if pose in (1, 2, 3, 4):
                stride = 1 if pose <= 2 else -1
                if y >= split:
                    side = -stride if x < width // 2 else stride
                    dx = -side if pose in (1, 3) else 0
                    dy = side if y > split else 0
                elif pose in (2, 4):
                    dy = -1
            elif pose == 5 and y < split:
                dx, dy = -2, 2
            elif pose == 6 and y < split:
                dx, dy = 3, -1
            elif pose == 7 and y < split:
                dx = 1
            px, py = left+x+dx, top+y+dy
            if 0 <= px < 32 and 0 <= py < 32:
                canvas[py][px] = char
    return canvas

pixels = []
for rows, split in zip(assets, (15, 14, 14, 24, 16), strict=True):
    for pose in range(8):
        for row in frame(rows, split, pose):
            for char in row:
                if char == '.':
                    pixels.append('0000')
                else:
                    rgb = palette[char]
                    pixels.append('1' + rgb[0]+rgb[2]+rgb[4])
pixels.extend(['0000'] * (48*1024-len(pixels)))
out = root / 'rtl/sprites.mem'
out.write_text('\n'.join(pixels)+'\n', encoding='ascii')
