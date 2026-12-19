# usage: python3 montage.py out.png cols name=label ...
import sys
from PIL import Image, ImageDraw, ImageFont
out, cols = sys.argv[1], int(sys.argv[2])
items = [a.split('=', 1) for a in sys.argv[3:]]
import glob
fp = (glob.glob('/home/user/iguana-hunter/godot/fonts/*.[ot]tf') + glob.glob('/usr/share/fonts/**/*CJK*', recursive=True))[0]
font = ImageFont.truetype(fp, 26)
S = 400; rows = (len(items) + cols - 1) // cols
W = Image.new('RGB', (cols * S, rows * (S + 40)), 'white'); d = ImageDraw.Draw(W)
for i, (n, lab) in enumerate(items):
    im = Image.open(f'/tmp/farm/sheet/farm_{n}.png').convert('RGB')
    x, y = (i % cols) * S, (i // cols) * (S + 40)
    W.paste(im, (x, y)); d.text((x + S / 2, y + S + 20), lab, fill='black', font=font, anchor='mm')
W.save(out)
