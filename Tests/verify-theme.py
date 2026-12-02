"""Audita colores fuera del tema y contraste de los pares de texto principales."""
from pathlib import Path
import re
root = Path(__file__).resolve().parents[1]
theme = root / 'ReusoLab/View/Style/AppTheme.swift'
for p in (root / 'ReusoLab').rglob('*.swift'):
    if p == theme:
        continue
    assert not re.search(r'\b(?:UI)?Color\s*\(|\.(?:black|white|gray|red|green|blue|orange|purple|yellow)\b|AppTheme\.(?:aqua|violet|panel)\b|foregroundStyle\(\.secondary\)', p.read_text()), f'Color fuera del tema: {p}'
colors = {k:int(v,16) for k,v in re.findall(r'static let (\w+) = Color\(hex: 0x([0-9A-F]+)\)', theme.read_text())}
def luminance(n):
    channels = [((n >> shift) & 255) / 255 for shift in (16,8,0)]
    linear = [v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4 for v in channels]
    return sum(v * weight for v,weight in zip(linear, [.2126,.7152,.0722]))
pairs = [('textPrimary','background'), ('textSecondary','background'), ('textSecondary','surface'), ('onPrimary','primary'), ('textPrimary','kraft'), ('textSecondary','disabledBackground'), ('error','background'), ('primary','background')]
for foreground, background in pairs:
    low,high = sorted([luminance(colors[foreground]), luminance(colors[background])])
    ratio = (high + .05)/(low + .05)
    assert ratio >= 4.5, f'Contraste insuficiente: {foreground}/{background} = {ratio:.2f}'
    print(f'{foreground}/{background}: {ratio:.2f}:1')
print('PASS: colores centralizados y contraste de texto >= 4.5:1.')
