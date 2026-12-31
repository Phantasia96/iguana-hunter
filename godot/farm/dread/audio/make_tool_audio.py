"""抓雞工具的聲音（撈網、吸雞機、通道的手）：跟 make_audio.py 一樣全部用程式合成，沒有外部素材。

python3 make_tool_audio.py

雞叫不在這裡（雞叫一律用真實錄音，見 make_chicken_real.py）。
"""
import numpy as np

from make_audio import (R, SR, adsr, bp, expdec, fade, harmonic, hp, loopify, lp, noise, pink, place,
                        reverb, save_ogg, save_wav, t_)


def sweep_noise(dur, f0, f1, q=3.0):
    """頻率從 f0 掃到 f1 的帶通雜訊（揮動、風聲）。"""
    n = int(dur * SR)
    x = noise(n)
    out = np.zeros(n)
    seg = 512
    for i in range(0, n, seg):
        f = f0 + (f1 - f0) * (i / n)
        lo, hi = max(40.0, f / (1 + 1 / q)), min(SR / 2 - 100, f * (1 + 1 / q))
        out[i:i + seg] = bp(x[max(0, i - 2048):i + seg], lo, hi)[-len(out[i:i + seg]):]
    return out


# ───────────────────────── 撈網

def net_swing():
    """揮網：短促的破風聲，先高後低，尾巴有網子甩動的沙沙聲。"""
    d = 0.42
    n = int(d * SR)
    env = np.sin(np.linspace(0, np.pi, n)) ** 1.6
    w = sweep_noise(d, 2600, 700, 2.5) * env
    rustle = bp(noise(n), 3000, 7000) * np.clip(np.linspace(-0.6, 1.0, n), 0, 1) * expdec(n, 0.12)[::-1][::-1] * 0.35
    return fade(w + rustle, 0.002, 0.05)


def net_catch():
    """撈到：網子一沉、雞撞進去的悶響、羽毛和網繩的沙沙聲。"""
    d = 0.7
    out = np.zeros(int(d * SR))
    for k in range(3):
        m = int(0.18 * SR)
        thump = lp(noise(m), 260) * expdec(m, 0.035) * (1.0 - k * 0.25)
        place(out, thump, 0.02 + k * 0.07 + R.uniform(0, 0.02))
    n = len(out)
    rustle = bp(noise(n), 2500, 8000) * expdec(n, 0.22) * 0.5
    creak = harmonic(np.linspace(180, 140, n), 6, 1.5) * expdec(n, 0.12) * 0.15
    return fade(out + rustle + creak, 0.001, 0.08)


# ───────────────────────── 吸雞機

def _motor(n, f):
    tt = np.arange(n) / SR
    ph = 2 * np.pi * np.cumsum(f) / SR
    whine = np.sin(ph) * 0.35 + np.sin(2 * ph) * 0.2 + np.sin(3.01 * ph) * 0.12
    rumble = lp(noise(n), 180) * 0.8
    air = bp(pink(n), 700, 5000) * 0.55
    flutter = 0.85 + 0.15 * np.sin(2 * np.pi * 23 * tt)
    return (whine + rumble + air) * flutter


def vac_start():
    d = 0.7
    n = int(d * SR)
    f = 90 + 230 * (1 - np.exp(-np.linspace(0, 4, n)))
    clunk = np.zeros(n)
    place(clunk, lp(noise(int(0.08 * SR)), 400) * expdec(int(0.08 * SR), 0.02), 0.0)
    x = _motor(n, f) * np.clip(np.linspace(0.2, 1.0, n), 0, 1) + clunk * 1.2
    return fade(x, 0.001, 0.02)


def vac_loop():
    d = 2.5
    n = int(d * SR)
    f = 320 + 6 * np.sin(2 * np.pi * 0.8 * np.arange(n) / SR)
    return loopify(_motor(n, f), 0.5)


def vac_stop():
    d = 0.9
    n = int(d * SR)
    f = 320 * np.exp(-np.linspace(0, 2.2, n)) + 40
    x = _motor(n, f) * np.linspace(1, 0, n) ** 1.5
    return fade(x, 0.002, 0.05)


def vac_pop():
    """一隻雞被吸進去：咻一聲接一個悶悶的「噗」。"""
    d = 0.32
    n = int(d * SR)
    out = sweep_noise(0.18, 1200, 3500, 2.0) * np.sin(np.linspace(0, np.pi, int(0.18 * SR))) * 0.6
    buf = np.zeros(n)
    place(buf, out, 0.0)
    m = int(0.12 * SR)
    tt = np.arange(m) / SR
    pop = np.sin(2 * np.pi * (140 - 400 * tt) * tt) * expdec(m, 0.03)
    place(buf, pop, 0.15)
    return fade(buf, 0.001, 0.03)


def vac_overheat():
    """過熱：蒸氣嘶的一聲＋三下警告嗶聲。"""
    d = 1.6
    n = int(d * SR)
    hiss = hp(noise(n), 3000) * expdec(n, 0.5) * 0.6
    out = hiss
    for k in range(3):
        m = int(0.12 * SR)
        beep = np.sign(np.sin(2 * np.pi * 1350 * np.arange(m) / SR)) * adsr(m, 0.002, 0.02, 0.8, 0.02) * 0.25
        place(out, lp(beep, 5000), 0.05 + k * 0.22)
    return fade(out, 0.001, 0.1)


# ───────────────────────── 通道的手

def claw_rise():
    """地面裂開、濕濕的東西擠出來。"""
    d = 1.2
    n = int(d * SR)
    out = np.zeros(n)
    for k in range(7):
        m = int(0.06 * SR)
        crack = bp(noise(m), 800, 5000) * expdec(m, 0.012)
        place(out, crack * R.uniform(0.4, 1.0), 0.02 + k * 0.035 + R.uniform(0, 0.02))
    rumble = lp(noise(n), 90) * np.sin(np.linspace(0, np.pi, n)) * 1.4
    squelch = bp(noise(n), 250, 900) * (0.5 + 0.5 * np.sin(2 * np.pi * 7 * np.arange(n) / SR)) * expdec(n, 0.5) * 0.6
    return reverb(fade(out + rumble + squelch, 0.001, 0.1), 1.0, 0.25, 3000)


def claw_drag():
    """抓住拖回地下：往下沉的低鳴＋拖地聲，最後悶悶一聲闔上。"""
    d = 1.4
    n = int(d * SR)
    tt = np.arange(n) / SR
    groan = harmonic(np.linspace(85, 45, n), 8, 1.4) * np.sin(np.linspace(0, np.pi, n)) * 0.5
    scrape = bp(noise(n), 400, 2200) * (0.6 + 0.4 * np.sin(2 * np.pi * 11 * tt)) * np.linspace(1, 0.2, n) * 0.4
    out = groan + scrape
    m = int(0.25 * SR)
    place(out, lp(noise(m), 120) * expdec(m, 0.06) * 1.6, 1.05)
    return reverb(fade(out, 0.002, 0.1), 1.3, 0.3, 2500)


def main():
    save_wav("net_swing", net_swing(), -3.0)
    save_wav("net_catch", net_catch(), -3.0)
    save_wav("vac_start", vac_start(), -4.0)
    save_ogg("vac_loop", vac_loop(), -5.0)
    save_wav("vac_stop", vac_stop(), -5.0)
    save_wav("vac_pop", vac_pop(), -4.0)
    save_wav("vac_overheat", vac_overheat(), -3.0)
    save_wav("claw_rise", claw_rise(), -2.0)
    save_wav("claw_drag", claw_drag(), -2.0)


if __name__ == "__main__":
    main()
