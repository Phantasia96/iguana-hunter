"""帳本和建造介面的圖：木頭招牌、綠色緞帶、按鈕、圖示。python3 make_ui.py"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "ui")
os.makedirs(OUT, exist_ok=True)
R = np.random.default_rng(3)
SS = 4  # 超取樣

OUTLINE = (58, 30, 14, 255)


def wood(w, h, base=(176, 112, 60), dark=(120, 70, 34), planks=True, plank_h=None):
    """手繪感的木頭：橫向木紋、一片片木板。"""
    y = np.arange(h)[:, None]
    x = np.arange(w)[None, :]
    ph = plank_h or max(h // 4, 40)
    img = np.zeros((h, w, 3))
    rows = (y // ph)
    off = (rows * 977) % 300
    grain = 0.5 + 0.5 * np.sin((x + off) / 23.0 + np.sin((y + off) / 9.0) * 1.8)
    grain2 = 0.5 + 0.5 * np.sin((x * 0.31 + y * 2.3 + off) / 7.0)
    t = grain * 0.6 + grain2 * 0.25
    noise = R.random((h // 8 + 1, w // 8 + 1))
    noise = np.kron(noise, np.ones((8, 8)))[:h, :w]
    t = t + (noise - 0.5) * 0.15
    shade = 1.0 - (rows % 2) * 0.06
    for c in range(3):
        img[..., c] = (dark[c] + (base[c] - dark[c]) * np.clip(t, 0, 1)) * shade
    if planks:
        seam = (y % ph) < 4
        img[np.broadcast_to(seam, (h, w))] = np.array(dark) * 0.55
        hl = ((y % ph) >= 4) & ((y % ph) < 8)
        img[np.broadcast_to(hl, (h, w))] *= 1.12
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).convert("RGBA")


def rounded_mask(w, h, r, wobble=0.0):
    m = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle([0, 0, w - 1, h - 1], radius=r, fill=255)
    if wobble > 0:
        a = np.asarray(m).astype(float)
        # 邊緣有一點手繪的起伏
        yy, xx = np.mgrid[0:h, 0:w]
        disp = (np.sin(xx / 37.0) + np.sin(yy / 29.0 + 1.3)) * wobble
        a2 = np.zeros_like(a)
        sx = np.clip((xx + disp).astype(int), 0, w - 1)
        sy = np.clip((yy + disp).astype(int), 0, h - 1)
        a2 = a[sy, sx]
        m = Image.fromarray(a2.astype(np.uint8))
    return m


def board(w, h, r, base, dark, rim, rim_w, name, plank_h=None, inset=None):
    W, H = w * SS, h * SS
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    outer = rounded_mask(W, H, r * SS, wobble=3 * SS)
    rim_img = Image.new("RGBA", (W, H), rim + (255,))
    img.paste(rim_img, (0, 0), outer)
    iw, ih = W - 2 * rim_w * SS, H - 2 * rim_w * SS
    inner = rounded_mask(iw, ih, max(r - rim_w, 4) * SS, wobble=2 * SS)
    wd = wood(iw, ih, base, dark, plank_h=(plank_h or 64) * SS)
    img.paste(wd, (rim_w * SS, rim_w * SS), inner)
    # 內側一圈暗邊
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([rim_w * SS, rim_w * SS, W - rim_w * SS - 1, H - rim_w * SS - 1], radius=max(r - rim_w, 4) * SS, outline=OUTLINE, width=3 * SS)
    d.rounded_rectangle([1, 1, W - 2, H - 2], radius=r * SS, outline=OUTLINE, width=4 * SS)
    # 釘子
    for (nx, ny) in [(rim_w * 0.5, rim_w * 0.5), (w - rim_w * 0.5, rim_w * 0.5), (rim_w * 0.5, h - rim_w * 0.5), (w - rim_w * 0.5, h - rim_w * 0.5)]:
        if rim_w >= 14:
            cx, cy, rr = nx * SS, ny * SS, 4 * SS
            d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=(120, 110, 95, 255), outline=OUTLINE, width=SS)
    img = img.resize((w, h), Image.LANCZOS)
    img.save(os.path.join(OUT, name))


def pill(w, h, top, bottom, name, outline=OUTLINE):
    W, H = w * SS, h * SS
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    m = rounded_mask(W, H, H // 2 - SS)
    grad = np.zeros((H, W, 4))
    t = np.linspace(0, 1, H)[:, None]
    for c in range(3):
        grad[..., c] = top[c] + (bottom[c] - top[c]) * t
    grad[..., 3] = 255
    g = Image.fromarray(grad.astype(np.uint8))
    img.paste(g, (0, 0), m)
    # 上面的亮光。要疊上去：直接畫半透明色會把底色換掉，按鈕就破一個洞
    gloss = Image.new("RGBA", (W, H), (255, 255, 255, 0))
    ImageDraw.Draw(gloss).rounded_rectangle([H * 0.25, H * 0.12, W - H * 0.25, H * 0.42], radius=int(H * 0.15), fill=(255, 255, 255, 70))
    img.alpha_composite(gloss)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([1, 1, W - 2, H - 2], radius=H // 2 - SS, outline=outline, width=4 * SS)
    img.resize((w, h), Image.LANCZOS).save(os.path.join(OUT, name))


def ribbon(w, h, name):
    W, H = w * SS, h * SS
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    tail = H * 0.55
    dark = (46, 120, 50, 255)
    main_top = (150, 220, 100)
    main_bot = (80, 170, 70)
    # 兩邊折下來的尾巴
    for sx in (0, 1):
        x0 = 0 if sx == 0 else W - tail * 1.3
        pts = [(x0, H * 0.3), (x0 + tail * 1.3, H * 0.3), (x0 + tail * 1.3, H * 0.95), (x0, H * 0.95), (x0 + tail * 0.45, H * 0.62)] if sx == 0 else \
              [(x0, H * 0.3), (x0 + tail * 1.3, H * 0.3), (x0 + tail * 0.85, H * 0.62), (x0 + tail * 1.3, H * 0.95), (x0, H * 0.95)]
        d.polygon(pts, fill=dark, outline=OUTLINE)
    # 中間的緞帶（稍微彎）
    body = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    grad = np.zeros((H, W, 4))
    t = np.linspace(0, 1, H)[:, None]
    for c in range(3):
        grad[..., c] = main_top[c] + (main_bot[c] - main_top[c]) * t
    grad[..., 3] = 255
    m = Image.new("L", (W, H), 0)
    md = ImageDraw.Draw(m)
    x0, x1 = tail * 0.8, W - tail * 0.8
    top_pts = [(x, H * 0.08 + (np.sin((x - x0) / (x1 - x0) * np.pi) * -H * 0.04)) for x in np.linspace(x0, x1, 40)]
    bot_pts = [(x, H * 0.78 + (np.sin((x - x0) / (x1 - x0) * np.pi) * -H * 0.04)) for x in np.linspace(x1, x0, 40)]
    md.polygon(top_pts + bot_pts, fill=255)
    body.paste(Image.fromarray(grad.astype(np.uint8)), (0, 0), m)
    img.alpha_composite(body)
    d = ImageDraw.Draw(img)
    d.line(top_pts, fill=OUTLINE, width=4 * SS)
    d.line(bot_pts, fill=OUTLINE, width=4 * SS)
    d.line([top_pts[0], bot_pts[-1]], fill=OUTLINE, width=4 * SS)
    d.line([top_pts[-1], bot_pts[0]], fill=OUTLINE, width=4 * SS)
    hl = [(x, y + H * 0.08) for (x, y) in top_pts]
    shine = Image.new("RGBA", (W, H), (220, 255, 180, 0))
    ImageDraw.Draw(shine).line(hl, fill=(220, 255, 180, 160), width=3 * SS)
    img.alpha_composite(shine)
    img.resize((w, h), Image.LANCZOS).save(os.path.join(OUT, name))


def slot(sz, name):
    S = sz * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    m = Image.new("L", (S, S), 0)
    ImageDraw.Draw(m).ellipse([0, 0, S - 1, S - 1], fill=255)
    img.paste(wood(S, S, (150, 92, 48), (100, 58, 28), planks=False), (0, 0), m)
    d = ImageDraw.Draw(img)
    pad = int(S * 0.12)
    inner = Image.new("L", (S, S), 0)
    ImageDraw.Draw(inner).ellipse([pad, pad, S - pad, S - pad], fill=255)
    img.paste(Image.new("RGBA", (S, S), (246, 226, 180, 255)), (0, 0), inner)
    d.ellipse([pad, pad, S - pad, S - pad], outline=OUTLINE, width=3 * SS)
    d.ellipse([2, 2, S - 3, S - 3], outline=OUTLINE, width=4 * SS)
    img.resize((sz, sz), Image.LANCZOS).save(os.path.join(OUT, name))


# ───── 圖示（128×128，粗外框的扁平插畫）
def icon(name, draw_fn):
    S = 128 * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    draw_fn(d, S)
    img.resize((128, 128), Image.LANCZOS).save(os.path.join(OUT, "icon_" + name + ".png"))


def P(v, S):
    return v * S / 128.0


def ol(d, S):
    return int(P(4, S))


def i_pluck(d, S):
    # 粉紅色光溜溜的雞＋飄起來的羽毛
    p = lambda *a: [P(x, S) for x in a]
    d.ellipse(p(26, 46, 96, 112), fill=(250, 180, 165), outline=OUTLINE, width=ol(d, S))
    d.ellipse(p(66, 22, 102, 58), fill=(250, 180, 165), outline=OUTLINE, width=ol(d, S))
    d.polygon(p(100, 38, 118, 44, 100, 50), fill=(245, 165, 40), outline=OUTLINE)
    d.ellipse(p(80, 30, 94, 44), fill="white", outline=OUTLINE, width=ol(d, S) // 2)
    d.ellipse(p(86, 35, 91, 40), fill="black")
    d.polygon(p(76, 22, 82, 8, 88, 22), fill=(220, 40, 30), outline=OUTLINE)
    for (fx, fy, r) in [(16, 20, 0.4), (38, 10, -0.3), (12, 50, 0.8)]:
        d.ellipse(p(fx, fy, fx + 16, fy + 26), fill="white", outline=OUTLINE, width=ol(d, S) // 2)


def i_basket(d, S):
    p = lambda *a: [P(x, S) for x in a]
    d.arc(p(30, 14, 98, 80), 180, 360, fill=OUTLINE, width=int(P(8, S)))
    d.arc(p(30, 14, 98, 80), 180, 360, fill=(190, 130, 60), width=int(P(4, S)))
    d.polygon(p(16, 48, 112, 48, 100, 112, 28, 112), fill=(205, 145, 70), outline=OUTLINE)
    for k in range(4):
        y = 60 + k * 13
        d.line(p(20 + k * 3, y, 108 - k * 3, y), fill=(150, 95, 40), width=int(P(3, S)))
    for k in range(5):
        x = 30 + k * 17
        d.line(p(x, 50, x + (64 - x) * 0.12, 110), fill=(150, 95, 40), width=int(P(3, S)))
    d.polygon(p(16, 48, 112, 48, 100, 112, 28, 112), outline=OUTLINE, width=ol(d, S))


def i_helper(d, S):
    p = lambda *a: [P(x, S) for x in a]
    d.polygon(p(40, 98, 88, 98, 76, 120, 52, 120), fill=(200, 40, 35), outline=OUTLINE)
    d.ellipse(p(28, 34, 100, 104), fill=(240, 195, 150), outline=OUTLINE, width=ol(d, S))
    d.ellipse(p(4, 34, 124, 58), fill=(230, 190, 100), outline=OUTLINE, width=ol(d, S))
    d.rounded_rectangle(p(38, 6, 90, 46), radius=P(12, S), fill=(235, 198, 110), outline=OUTLINE, width=ol(d, S))
    d.rectangle(p(39, 32, 89, 40), fill=(200, 50, 40))
    d.ellipse(p(46, 62, 56, 76), fill=OUTLINE)
    d.ellipse(p(72, 62, 82, 76), fill=OUTLINE)
    d.ellipse(p(49, 64, 53, 68), fill="white")
    d.ellipse(p(75, 64, 79, 68), fill="white")
    d.ellipse(p(34, 78, 48, 88), fill=(245, 140, 130))
    d.ellipse(p(80, 78, 94, 88), fill=(245, 140, 130))
    d.ellipse(p(58, 74, 70, 84), fill=(225, 165, 125), outline=OUTLINE, width=int(P(2, S)))


def i_boots(d, S):
    p = lambda *a: [P(x, S) for x in a]
    for dx in (0, 34):
        d.polygon(p(18 + dx, 20, 46 + dx, 20, 48 + dx, 84, 74 + dx, 92, 74 + dx, 108, 18 + dx, 108), fill=(140, 85, 45), outline=OUTLINE)
        d.line(p(18 + dx, 96, 74 + dx, 96), fill=OUTLINE, width=ol(d, S))
    for k in range(3):
        d.line(p(2, 40 + k * 16, 14, 40 + k * 16), fill=(255, 255, 255), width=int(P(5, S)))


def i_machine(d, S):
    p = lambda *a: [P(x, S) for x in a]
    import math
    cx, cy, r1, r2 = 64, 64, 50, 36
    pts = []
    for k in range(16):
        a = k * math.pi / 8
        r = r1 if k % 2 == 0 else r2
        for da in (-0.17, 0.17):
            pts += [P(cx + math.cos(a + da) * r, S), P(cy + math.sin(a + da) * r, S)]
    d.polygon(pts, fill=(190, 120, 70), outline=OUTLINE)
    d.ellipse(p(40, 40, 88, 88), fill=(150, 90, 50), outline=OUTLINE, width=ol(d, S))
    d.text((P(50, S), P(42, S)), "$", fill=(255, 220, 90))
    d.ellipse(p(52, 52, 76, 76), fill=(255, 210, 80), outline=OUTLINE, width=ol(d, S))


def i_line(d, S):
    p = lambda *a: [P(x, S) for x in a]
    d.rounded_rectangle(p(6, 70, 122, 96), radius=P(12, S), fill=(60, 60, 60), outline=OUTLINE, width=ol(d, S))
    for k in range(5):
        x = 20 + k * 22
        d.ellipse(p(x - 6, 77, x + 6, 89), fill=(170, 170, 160), outline=OUTLINE)
    for k, x in enumerate((20, 56, 92)):
        d.ellipse(p(x, 40, x + 26, 70), fill=(250, 180, 165), outline=OUTLINE, width=ol(d, S))
    d.polygon(p(60, 10, 84, 10, 84, 22, 96, 22, 72, 36, 48, 22, 60, 22), fill=(255, 210, 80), outline=OUTLINE)


def i_route(d, S):
    p = lambda *a: [P(x, S) for x in a]
    d.polygon(p(10, 36, 84, 36, 84, 18, 118, 46, 84, 74, 84, 56, 10, 56), fill=(120, 200, 90), outline=OUTLINE)
    d.polygon(p(118, 76, 44, 76, 44, 58, 10, 86, 44, 114, 44, 96, 118, 96), fill=(230, 90, 70), outline=OUTLINE)


def i_coin(d, S):
    p = lambda *a: [P(x, S) for x in a]
    d.ellipse(p(8, 8, 120, 120), fill=(240, 180, 40), outline=OUTLINE, width=ol(d, S))
    d.ellipse(p(22, 22, 106, 106), fill=(255, 210, 80), outline=(200, 140, 30), width=int(P(4, S)))
    d.rectangle(p(58, 34, 70, 94), fill=(200, 140, 30))
    d.rectangle(p(44, 46, 84, 58), fill=(200, 140, 30))
    d.rectangle(p(44, 70, 84, 82), fill=(200, 140, 30))


def i_chute(d, S):
    p = lambda *a: [P(x, S) for x in a]
    d.ellipse(p(8, 30, 120, 110), fill=(120, 115, 105), outline=OUTLINE, width=ol(d, S))
    d.ellipse(p(22, 42, 106, 98), fill=(40, 10, 10), outline=OUTLINE, width=ol(d, S))
    d.ellipse(p(42, 56, 86, 86), fill=(150, 30, 25))
    for k in range(4):
        x = 34 + k * 18
        d.line(p(x, 44, x + 6, 96), fill=(150, 80, 40), width=int(P(5, S)))
    d.polygon(p(56, 4, 72, 4, 72, 18, 82, 18, 64, 34, 46, 18, 56, 18), fill=(240, 90, 70), outline=OUTLINE)


def i_tab(kind):
    def f(d, S):
        p = lambda *a: [P(x, S) for x in a]
        if kind == "player":
            d.ellipse(p(30, 50, 98, 120), fill=(90, 140, 200), outline=OUTLINE, width=ol(d, S))
            d.ellipse(p(38, 10, 90, 62), fill=(240, 195, 150), outline=OUTLINE, width=ol(d, S))
            d.ellipse(p(50, 30, 58, 38), fill=OUTLINE)
            d.ellipse(p(70, 30, 78, 38), fill=OUTLINE)
        elif kind == "gear":
            i_machine(d, S)
    return f


def belt_base(d, S):
    p = lambda *a: [P(x, S) for x in a]
    d.rounded_rectangle(p(8, 8, 120, 120), radius=P(16, S), fill=(250, 236, 200), outline=OUTLINE, width=ol(d, S))


def i_straight(d, S):
    p = lambda *a: [P(x, S) for x in a]
    belt_base(d, S)
    d.rectangle(p(40, 14, 88, 114), fill=(55, 55, 55), outline=OUTLINE, width=ol(d, S))
    d.polygon(p(64, 30, 82, 62, 46, 62), fill=(120, 220, 90), outline=OUTLINE)
    d.polygon(p(64, 66, 82, 98, 46, 98), fill=(120, 220, 90), outline=OUTLINE)


def i_turn(left):
    def f(d, S):
        p = lambda *a: [P(x, S) for x in a]
        belt_base(d, S)
        if left:
            d.rectangle(p(40, 14, 88, 88), fill=(55, 55, 55))
            d.rectangle(p(14, 40, 88, 88), fill=(55, 55, 55))
            d.polygon(p(64, 22, 82, 52, 46, 52), fill=(120, 220, 90), outline=OUTLINE)
            d.polygon(p(18, 50, 44, 64, 18, 78), fill=(255, 210, 80), outline=OUTLINE)
        else:
            d.rectangle(p(40, 14, 88, 88), fill=(55, 55, 55))
            d.rectangle(p(40, 40, 114, 88), fill=(55, 55, 55))
            d.polygon(p(64, 22, 82, 52, 46, 52), fill=(120, 220, 90), outline=OUTLINE)
            d.polygon(p(110, 50, 84, 64, 110, 78), fill=(255, 210, 80), outline=OUTLINE)
    return f


def i_lift(d, S):
    p = lambda *a: [P(x, S) for x in a]
    belt_base(d, S)
    d.rectangle(p(36, 14, 92, 114), fill=(130, 80, 50), outline=OUTLINE, width=ol(d, S))
    for k in range(5):
        y = 24 + k * 18
        d.line(p(38, y, 90, y), fill=(200, 200, 190), width=int(P(4, S)))
    d.polygon(p(64, 104, 88, 70, 72, 70, 72, 36, 56, 36, 56, 70, 40, 70), fill=(120, 220, 90), outline=OUTLINE)


def i_bin(d, S):
    p = lambda *a: [P(x, S) for x in a]
    belt_base(d, S)
    d.rectangle(p(24, 40, 104, 108), fill=(200, 140, 75), outline=OUTLINE, width=ol(d, S))
    d.rectangle(p(18, 32, 110, 46), fill=(80, 170, 160), outline=OUTLINE, width=ol(d, S))
    d.polygon(p(64, 86, 86, 60, 72, 60, 72, 14, 56, 14, 56, 60, 42, 60), fill=(255, 210, 80), outline=OUTLINE)


def i_autograb(d, S):
    # 兩隻雞＋一個大箭頭：抓完一隻自動接下一隻
    p = lambda *a: [P(x, S) for x in a]
    for (cx, cy, k) in [(30, 86, 0.9), (94, 86, 0.9)]:
        d.ellipse(p(cx - 24 * k, cy - 18 * k, cx + 24 * k, cy + 22 * k), fill="white", outline=OUTLINE, width=ol(d, S))
        d.polygon(p(cx - 4, cy - 18 * k - 2, cx + 2, cy - 30 * k, cx + 8, cy - 18 * k - 2), fill=(220, 40, 30), outline=OUTLINE)
        d.ellipse(p(cx + 4, cy - 8, cx + 12, cy), fill="black")
        d.polygon(p(cx + 20 * k, cy - 4, cx + 32 * k, cy, cx + 20 * k, cy + 4), fill=(245, 165, 40), outline=OUTLINE)
    d.arc(p(22, 10, 104, 84), 200, 340, fill=OUTLINE, width=int(P(16, S)))
    d.arc(p(22, 10, 104, 84), 200, 340, fill=(250, 200, 60), width=int(P(9, S)))
    d.polygon(p(88, 18, 112, 30, 90, 44), fill=(250, 200, 60), outline=OUTLINE, width=ol(d, S))


def i_net(d, S):
    # 撈網：斜的木柄＋圓圈＋網格
    p = lambda *a: [P(x, S) for x in a]
    d.line(p(18, 112, 62, 66), fill=OUTLINE, width=int(P(16, S)))
    d.line(p(18, 112, 62, 66), fill=(190, 130, 70), width=int(P(9, S)))
    d.ellipse(p(50, 10, 118, 78), fill=(245, 235, 210), outline=OUTLINE, width=int(P(8, S)))
    for k in range(1, 4):
        x = 50 + k * 17
        d.line(p(x, 14, x, 74), fill=(170, 150, 120), width=int(P(3, S)))
        y = 10 + k * 17
        d.line(p(54, y, 114, y), fill=(170, 150, 120), width=int(P(3, S)))
    d.ellipse(p(50, 10, 118, 78), outline=(120, 124, 130), width=int(P(5, S)))


def i_vac(d, S):
    # 吸雞機：鐵桶＋吸嘴＋吸進去的線
    p = lambda *a: [P(x, S) for x in a]
    d.rounded_rectangle(p(8, 54, 58, 112), radius=P(10, S), fill=(170, 90, 50), outline=OUTLINE, width=ol(d, S))
    d.rectangle(p(14, 66, 52, 72), fill=(110, 56, 30))
    d.polygon(p(54, 70, 104, 46, 112, 62, 58, 88), fill=(150, 156, 164), outline=OUTLINE, width=ol(d, S))
    d.ellipse(p(98, 40, 118, 68), fill=(40, 36, 34), outline=OUTLINE, width=ol(d, S))
    for (a, b) in [((120, 20), (112, 40)), ((124, 54), (118, 54)), ((118, 84), (112, 70))]:
        d.line(p(*a, *b), fill=(250, 200, 60), width=int(P(5, S)))


def i_claw(d, S):
    # 通道的手：黑色、手指太長
    p = lambda *a: [P(x, S) for x in a]
    d.ellipse(p(36, 70, 92, 118), fill=(28, 22, 26), outline=(150, 40, 40), width=ol(d, S))
    for (x0, x1, y1) in [(42, 22, 20), (56, 50, 8), (70, 78, 8), (84, 104, 22)]:
        d.line(p(x0, 80, x1, y1), fill=(150, 40, 40), width=int(P(14, S)))
        d.line(p(x0, 80, x1, y1), fill=(28, 22, 26), width=int(P(8, S)))
    d.ellipse(p(56, 86, 64, 94), fill=(230, 60, 50))
    d.ellipse(p(70, 86, 78, 94), fill=(230, 60, 50))


def i_tools(d, S):
    # 工具分頁：撈網和吸嘴交叉
    p = lambda *a: [P(x, S) for x in a]
    d.line(p(16, 112, 104, 24), fill=OUTLINE, width=int(P(16, S)))
    d.line(p(16, 112, 104, 24), fill=(190, 130, 70), width=int(P(9, S)))
    d.line(p(112, 112, 24, 24), fill=OUTLINE, width=int(P(18, S)))
    d.line(p(112, 112, 24, 24), fill=(150, 156, 164), width=int(P(11, S)))
    d.ellipse(p(80, 4, 124, 48), fill=(245, 235, 210), outline=OUTLINE, width=int(P(7, S)))
    d.ellipse(p(10, 10, 38, 38), fill=(40, 36, 34), outline=OUTLINE, width=ol(d, S))


def main():
    board(512, 512, 40, (196, 132, 74), (132, 80, 40), (110, 62, 30), 22, "panel.png", plank_h=72)
    board(256, 160, 26, (236, 196, 140), (196, 146, 92), (150, 92, 48), 10, "card.png", plank_h=40)
    board(256, 160, 26, (250, 214, 120), (215, 160, 70), (230, 150, 40), 10, "card_sel.png", plank_h=40)
    pill(256, 88, (140, 220, 90), (60, 160, 55), "btn_green.png")
    pill(256, 88, (176, 168, 156), (120, 112, 102), "btn_gray.png")
    pill(256, 88, (255, 220, 100), (230, 160, 40), "btn_gold.png")
    pill(256, 88, (240, 120, 90), (190, 60, 45), "btn_red.png")
    ribbon(720, 150, "ribbon.png")
    slot(128, "slot.png")
    for n, f in [("pluck", i_pluck), ("basket", i_basket), ("helper", i_helper), ("worker", i_boots),
                 ("machine", i_machine), ("line", i_line), ("route", i_route), ("coin", i_coin),
                 ("straight", i_straight), ("left", i_turn(True)), ("right", i_turn(False)), ("lift", i_lift), ("bin", i_bin), ("chute", i_chute), ("player", i_tab("player")), ("autograb", i_autograb),
                 ("net", i_net), ("vac", i_vac), ("claw", i_claw), ("tools", i_tools)]:
        icon(n, f)


if __name__ == "__main__":
    main()
