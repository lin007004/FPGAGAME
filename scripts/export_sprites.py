from pathlib import Path
import json

root = Path(__file__).resolve().parents[1]
source = json.loads((root / 'art/sprites.json').read_text(encoding='utf-8'))
palette = source['palette']
assets = [source['sprites'][name] for name in ('player', 'walker', 'rusher', 'boss')]

pixels = []
for rows in assets:
    height, width = len(rows), max(map(len, rows))
    if max(height, width) > 32:
        raise ValueError(f'Sprite too large: {width}x{height}')
    for y in range(32):
        for x in range(32):
            sy = y - (32-height)//2
            sx = x - (32-width)//2
            char = rows[sy][sx] if 0 <= sy < height and 0 <= sx < len(rows[sy]) else '.'
            if char == '.':
                pixels.append('0000')
            else:
                rgb = palette[char]
                pixels.append('1' + rgb[0]+rgb[2]+rgb[4])
out = root / 'rtl/sprites.mem'
out.write_text('\n'.join(pixels)+'\n', encoding='ascii')
