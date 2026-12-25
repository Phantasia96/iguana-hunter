"""手繪感貼圖產生器：python3 make_textures.py（輸出在同一個資料夾）。
所有雜訊都是週期性的（FFT 模糊），所以貼圖可以無縫重複。"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.dirname(os.path.abspath(__file__))
R = np.random.default_rng(7)


def noise(n, scale, aniso=(1.0, 1.0)):
    """週期性的平滑雜訊，0..1。scale 是模糊半徑佔圖寬的比例；aniso 分別放大 y、x 方向（木紋）。"""
    w = R.standard_normal((n, n))
    sy, sx = scale * n * aniso[0], scale * n * aniso[1]
    fy = np.fft.fftfreq(n)[:, None]
    fx = np.fft.fftfreq(n)[None, :]
    g = np.exp(-2 * np.pi ** 2 * (sy * sy * fy * fy + sx * sx * fx * fx))
    v = np.real(np.fft.ifft2(np.fft.fft2(w) * g))
    v = (v - v.min()) / (v.max() - v.min() + 1e-9)
    return v


def fbm(n, base, octaves=4, aniso=(1.0, 1.0)):
    v = np.zeros((n, n))
    a = 1.0
    s = base
    tot = 0
    for _ in range(octaves):
        v += noise(n, s, aniso) * a
        tot += a
        a *= 0.5
        s *= 0.5
    return v / tot


def lerp(a, b, t):
    return a + (b - a) * t[..., None]


def strokes(img, n, colors, length, width, angle=None, jitter=0.4, alpha=110):
    """在圖上畫短短的筆刷（會繞到另一邊，保持無縫）。"""
    size = img.size[0]
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for _ in range(n):
        x, y = R.uniform(0, size, 2)
        a = angle if angle is not None else R.uniform(0, np.pi)
        a += R.normal(0, jitter)
        L = length * R.uniform(0.6, 1.4)
        c = colors[R.integers(len(colors))]
        c = tuple(int(np.clip(v + R.normal(0, 10), 0, 255)) for v in c) + (alpha,)
        dx, dy = np.cos(a) * L / 2, np.sin(a) * L / 2
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                d.line([(x - dx + ox, y - dy + oy), (x + dx + ox, y + dy + oy)], fill=c, width=int(width * R.uniform(0.7, 1.3)))
    img.alpha_composite(layer)


def save(arr, name):
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).save(os.path.join(OUT, name))


def planks(n=512, paint=None, paint_cover=0.0, base=((196, 186, 168), (150, 132, 110), (120, 98, 76)), seed_shift=0):
    """直立的木板：每片顏色不同、有木紋、縫是暗的；paint 是褪色的油漆，會剝落露出木頭。"""
    cols = []
    x = 0
    while x < n:
        w = int(R.integers(48, 96))
        if n - x - w < 40:
            w = n - x
        cols.append((x, w))
        x += w
    grain = fbm(n, 0.05, 4, aniso=(1.0, 0.08))           # 沿著 y 拉長的木紋
    fine = noise(n, 0.01, (1.0, 0.15))
    blotch = fbm(n, 0.12, 3)
    out = np.zeros((n, n, 3))
    shade = np.ones((n, n))                                # 板縫和釘子：上漆後還是看得到
    for (x0, w) in cols:
        k = R.uniform(0, 1)
        c0 = np.array(base[0]) * (1 - k) + np.array(base[1]) * k
        c1 = np.array(base[2])
        seg = slice(x0, x0 + w)
        t = np.clip(grain[:, seg] * 0.9 + fine[:, seg] * 0.35 - 0.15 + R.uniform(-0.1, 0.1), 0, 1)
        out[:, seg] = lerp(c0, c1, t * 0.8)
        # 板子邊緣比較暗、縫是黑的
        e = np.minimum(np.arange(w), w - 1 - np.arange(w))
        edge = np.clip(1 - e / 6.0, 0, 1)
        out[:, seg] *= (1 - edge * 0.35)[None, :, None]
        shade[:, seg] *= (1 - edge * 0.3)[None, :]
        shade[:, x0:x0 + 2] = 0.25
        out[:, x0:x0 + 2] = np.array([40, 30, 24])
        # 釘子
        for ny in (int(R.integers(20, 60)), int(R.integers(n // 2 + 20, n // 2 + 60))):
            for nx in (x0 + 10, x0 + w - 12):
                out[ny - 2:ny + 3, nx - 2:nx + 3] = np.array([70, 55, 45])
                shade[ny - 2:ny + 3, nx - 2:nx + 3] = 0.4
        # 板子的接頭（水平的縫）
        if R.uniform() < 0.5:
            j = int(R.integers(0, n))
            out[j:j + 2, seg] = np.array([50, 38, 30])
            shade[j:j + 2, seg] = 0.3
    if paint is not None:
        chip = fbm(n, 0.04, 4) * 0.7 + grain * 0.3
        mask = np.clip((paint_cover - chip) * 9, 0, 1)
        pc = lerp(np.array(paint[0], float), np.array(paint[1], float), blotch)
        pc = pc * (0.85 + grain[..., None] * 0.25)
        out = out * (1 - mask[..., None]) + pc * mask[..., None]
        # 剝落邊緣一點暗
        ring = np.clip(1 - np.abs(paint_cover - chip) * 30, 0, 1) * 0.25
        out *= (1 - ring[..., None])
        out *= (shade * mask + (1 - mask))[..., None]
    # 整體的大塊色差和陽光曬白
    out *= (0.85 + blotch[..., None] * 0.3)
    return out


def painted(n, colors_lo, colors_hi, base_scale, stroke_sets):
    b = fbm(n, base_scale, 4)
    arr = lerp(np.array(colors_lo, float), np.array(colors_hi, float), b)
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).convert("RGBA")
    for s in stroke_sets:
        strokes(img, **s)
    img = img.filter(ImageFilter.GaussianBlur(0.6))
    return np.asarray(img.convert("RGB")).astype(float)


def main():
    save(planks(), "wood_planks.png")
    save(planks(base=((170, 150, 125), (120, 100, 80), (80, 62, 48))), "wood_planks_dark.png")
    save(planks(paint=((70, 150, 145), (120, 185, 170)), paint_cover=0.62), "wood_teal.png")
    save(planks(paint=((160, 70, 50), (195, 110, 80)), paint_cover=0.65), "wood_red.png")
    save(planks(paint=((225, 215, 195), (240, 232, 214)), paint_cover=0.6), "wood_white.png")

    # 秋天的草地：橄欖綠、枯黃、一點橘
    g = painted(1024, (88, 98, 40), (168, 150, 62), 0.09, [
        dict(n=9000, colors=[(110, 120, 45), (150, 140, 55), (185, 160, 70), (95, 105, 40), (170, 120, 55)], length=14, width=3, angle=np.pi / 2, jitter=0.6, alpha=120),
        dict(n=2500, colors=[(205, 180, 90), (130, 140, 60)], length=8, width=2, jitter=1.2, alpha=140),
    ])
    save(g, "grass_painted.png")
    # 泥地：暖褐、小石頭
    d = painted(1024, (95, 72, 52), (150, 118, 85), 0.08, [
        dict(n=5000, colors=[(120, 90, 62), (160, 128, 92), (85, 64, 46)], length=10, width=4, jitter=1.5, alpha=110),
        dict(n=600, colors=[(185, 172, 150), (130, 122, 110)], length=3, width=4, jitter=1.5, alpha=200),
        dict(n=700, colors=[(120, 130, 55), (150, 140, 60)], length=9, width=2, angle=np.pi / 2, jitter=0.5, alpha=120),
    ])
    save(d, "dirt_painted.png")
    # 樹葉：亮度變化大的一團團葉子（顏色用材質再染）
    f = painted(512, (150, 150, 150), (235, 235, 235), 0.07, [
        dict(n=2600, colors=[(255, 255, 255), (200, 200, 200), (120, 120, 120)], length=9, width=6, jitter=2.0, alpha=150),
    ])
    save(f, "foliage.png")
    # 羽毛：很淺的底色加上一撇一撇的筆觸（顏色用材質再染）
    fe = painted(512, (222, 220, 214), (250, 249, 245), 0.06, [
        dict(n=2200, colors=[(255, 255, 255), (236, 233, 226), (205, 200, 192)], length=16, width=5, angle=np.pi / 2, jitter=0.5, alpha=150),
        dict(n=600, colors=[(190, 184, 176)], length=10, width=2, angle=np.pi / 2, jitter=0.4, alpha=110),
    ])
    save(fe, "feathers.png")
    # 工人的衣服：紅格子襯衫、丹寧吊帶褲、草帽
    n = 256
    x = np.arange(n)
    band = lambda w, off: ((x + off) % 64 < w).astype(float)
    vert = band(18, 0)[None, :] * np.ones((n, 1))
    hor = band(18, 0)[:, None] * np.ones((1, n))
    thin_v = band(3, 30)[None, :] * np.ones((n, 1))
    thin_h = band(3, 30)[:, None] * np.ones((1, n))
    base = np.array((178, 52, 40), float)
    plaid = np.ones((n, n, 3)) * base
    plaid = plaid * (1 - 0.35 * vert[..., None]) * (1 - 0.35 * hor[..., None])
    plaid = plaid * (1 - thin_v[..., None] * 0.0) + thin_v[..., None] * np.array((60, 30, 25)) * 0.6
    plaid = plaid * (1 - thin_h[..., None] * 0.4) + thin_h[..., None] * np.array((230, 215, 190)) * 0.4
    plaid *= (0.9 + fbm(n, 0.02, 3)[..., None] * 0.2)
    save(plaid, "plaid.png")
    den = lerp(np.array((52, 72, 105), float), np.array((92, 118, 150), float), fbm(n, 0.01, 3, aniso=(0.3, 1.0)))
    diag = ((np.add.outer(x, x) % 6) < 3).astype(float)
    den *= (0.92 + diag[..., None] * 0.08)
    save(den, "denim.png")
    straw = lerp(np.array((175, 135, 70), float), np.array((235, 200, 120), float), fbm(n, 0.012, 3, aniso=(0.2, 1.0)))
    weave = ((np.add.outer(x // 8, x // 8) % 2) == 0).astype(float)
    straw *= (0.9 + weave[..., None] * 0.12)
    save(straw, "straw.png")
    # 雞網：六角形鐵絲，透明背景
    n = 256
    img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    dr = ImageDraw.Draw(img)
    cell = 32
    h = cell * np.sqrt(3) / 2
    for row in range(-1, int(n / h) + 2):
        for col in range(-1, n // cell + 2):
            cx = col * cell + (cell / 2 if row % 2 else 0)
            cy = row * h
            pts = [(cx + np.cos(a) * cell / 1.75, cy + np.sin(a) * cell / 1.75) for a in np.arange(6) * np.pi / 3 + np.pi / 6]
            dr.line(pts + [pts[0]], fill=(150, 150, 140, 255), width=2)
    img.save(os.path.join(OUT, "wire.png"))
    # 鐵皮：波浪加鏽斑
    n = 512
    x = np.arange(n)[None, :]
    wave = 0.5 + 0.5 * np.sin(x / n * np.pi * 2 * 12)
    base = np.repeat(wave, n, 0)
    rust = fbm(n, 0.06, 4)
    streak = fbm(n, 0.05, 3, aniso=(1.0, 0.1))
    metal = lerp(np.array((120, 125, 120), float), np.array((185, 188, 180), float), base * 0.7 + streak * 0.3)
    rm = np.clip((rust - 0.5) * 4, 0, 1)
    metal = metal * (1 - rm[..., None]) + lerp(np.array((120, 60, 30), float), np.array((170, 95, 50), float), streak)[...] * rm[..., None]
    save(metal, "metal_sheet.png")


if __name__ == "__main__":
    main()
