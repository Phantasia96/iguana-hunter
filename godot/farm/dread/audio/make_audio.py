"""雞版本的所有聲音：全部用程式合成，沒有用任何外部素材（授權乾淨，可以商用）。

python3 make_audio.py      # 需要 numpy、scipy，以及 ffmpeg（把長的循環音和配樂轉成 ogg）

短音效輸出 .wav（16-bit 單聲道），循環的環境音和配樂輸出 .ogg。
"""
import os
import subprocess
import wave

import numpy as np
from scipy import signal

SR = 44100
OUT = os.path.dirname(os.path.abspath(__file__))
R = np.random.default_rng(7)


# ───────────────────────── 基本工具

def t_(dur):
    return np.arange(int(dur * SR)) / SR


def noise(n):
    return R.standard_normal(n)


def pink(n):
    w = np.fft.rfft(R.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    f[0] = f[1]
    w /= np.sqrt(f)
    x = np.fft.irfft(w, n)
    return x / (np.abs(x).max() + 1e-9)


def bp(x, lo, hi, order=2):
    sos = signal.butter(order, [lo, hi], btype="band", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def lp(x, f, order=2):
    sos = signal.butter(order, f, btype="low", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def hp(x, f, order=2):
    sos = signal.butter(order, f, btype="high", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def peak(x, f, q):
    b, a = signal.iirpeak(f, q, fs=SR)
    return signal.lfilter(b, a, x)


def expdec(n, tau):
    return np.exp(-np.arange(n) / SR / tau)


def adsr(n, a=0.005, d=0.05, s=0.6, r=0.05):
    e = np.ones(n) * s
    na, nd, nr = int(a * SR), int(d * SR), int(r * SR)
    na = min(na, n)
    e[:na] = np.linspace(0, 1, na)
    if na + nd < n:
        e[na:na + nd] = np.linspace(1, s, nd)
    if nr > 0 and nr < n:
        e[-nr:] *= np.linspace(1, 0, nr)
    return e


def osc(freq, kind="sin"):
    """freq 可以是陣列（音高會變）。"""
    ph = 2 * np.pi * np.cumsum(freq) / SR
    if kind == "sin":
        return np.sin(ph)
    if kind == "saw":
        return 2 * ((ph / (2 * np.pi)) % 1.0) - 1
    if kind == "tri":
        return 2 * np.abs(2 * ((ph / (2 * np.pi)) % 1.0) - 1) - 1
    if kind == "sq":
        return np.sign(np.sin(ph))


def harmonic(freq, n_harm=12, tilt=1.0):
    """頻率會變的諧波音（比鋸齒波乾淨，不會有混疊）。"""
    ph = 2 * np.pi * np.cumsum(freq) / SR
    out = np.zeros_like(ph)
    fmax = np.max(freq)
    for k in range(1, n_harm + 1):
        if fmax * k > SR * 0.45:
            break
        out += np.sin(ph * k) / (k ** tilt)
    return out


def reverb(x, size=1.2, mix=0.25, bright=6000):
    n = int(size * SR)
    ir = noise(n) * expdec(n, size / 5.0)
    ir = lp(ir, bright)
    ir[:int(0.012 * SR)] = 0
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    wet = signal.fftconvolve(x, ir)
    wet = np.concatenate([wet, np.zeros(max(0, len(x) + n - len(wet)))])[:len(x) + n]
    dry = np.concatenate([x, np.zeros(n)])
    return dry * (1 - mix) + wet * mix


def place(buf, x, at):
    i = int(at * SR)
    if i >= len(buf):
        return
    m = min(len(x), len(buf) - i)
    buf[i:i + m] += x[:m]


def norm(x, peak_db=-1.0):
    p = np.abs(x).max() + 1e-9
    return x / p * (10 ** (peak_db / 20))


def fade(x, fin=0.003, fout=0.01):
    x = x.copy()
    a, b = int(fin * SR), int(fout * SR)
    if a:
        x[:a] *= np.linspace(0, 1, a)
    if b:
        x[-b:] *= np.linspace(1, 0, b)
    return x


def loopify(x, xf=1.0):
    """把尾巴的 xf 秒疊回開頭，接起來就不會有縫。"""
    n = int(xf * SR)
    body = x[:-n].copy()
    tail = x[-n:]
    w = np.linspace(0, 1, n)
    body[:n] = body[:n] * np.sqrt(w) + tail * np.sqrt(1 - w)
    return body


def save_wav(name, x, peak_db=-1.0):
    x = norm(x, peak_db)
    d = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(d.tobytes())


def save_ogg(name, x, peak_db=-1.0, stereo=None, q=5):
    """x 是單聲道；stereo 給 (左, 右) 就存立體聲。"""
    tmp = os.path.join(OUT, "_tmp.wav")
    if stereo is not None:
        L, Rr = stereo
        p = max(np.abs(L).max(), np.abs(Rr).max()) + 1e-9
        g = 10 ** (peak_db / 20) / p
        d = np.stack([L * g, Rr * g], axis=1)
        ch = 2
    else:
        d = norm(x, peak_db)[:, None]
        ch = 1
    d = (np.clip(d, -1, 1) * 32767).astype(np.int16)
    with wave.open(tmp, "wb") as w:
        w.setnchannels(ch)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(d.tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", str(q),
                    os.path.join(OUT, name + ".ogg")], check=True)
    os.remove(tmp)


# ───────────────────────── 雞

FORMANTS = [(950, 5), (1900, 6), (3100, 7)]


def chicken_voice(f0, amp, harsh=0.0):
    src = harmonic(f0, 20, 0.9)
    # 抖動和沙啞
    src = src * (1 + 0.25 * lp(noise(len(src)), 60)) + harsh * bp(noise(len(src)), 1500, 6000) * 0.6
    out = np.zeros_like(src)
    for f, q in FORMANTS:
        out += peak(src, f * R.uniform(0.93, 1.07), q)
    out = out * 0.7 + src * 0.08
    return out * amp


def buk(f=None, dur=None):
    """短短一聲「咕」。"""
    dur = dur or R.uniform(0.06, 0.1)
    n = int(dur * SR)
    f = f or R.uniform(380, 520)
    f0 = np.linspace(f * 1.15, f * 0.85, n)
    env = adsr(n, 0.004, dur * 0.4, 0.5, dur * 0.4)
    return chicken_voice(f0, env, 0.15)


def bawk(f=None, dur=None, harsh=0.5):
    """長一點、往上拉的「咕咯——」。"""
    dur = dur or R.uniform(0.26, 0.38)
    n = int(dur * SR)
    f = f or R.uniform(520, 640)
    tt = np.linspace(0, 1, n)
    f0 = f * (0.75 + 0.75 * np.sin(np.pi * np.clip(tt * 1.25, 0, 1)) ** 0.7) * (1 + 0.02 * np.sin(2 * np.pi * 28 * tt * dur))
    env = adsr(n, 0.01, 0.05, 0.85, dur * 0.35)
    return chicken_voice(f0, env, harsh)


def cluck_phrase(n_buk=None, bawk_end=True, pitch=1.0):
    n_buk = n_buk or R.integers(2, 5)
    out = np.zeros(int(1.4 * SR))
    at = 0.0
    for i in range(n_buk):
        b = buk(R.uniform(400, 500) * pitch)
        place(out, b, at)
        at += R.uniform(0.11, 0.16)
    if bawk_end:
        place(out, bawk(R.uniform(540, 620) * pitch), at + 0.02)
        at += 0.4
    return out[:int((at + 0.1) * SR)]


def squawk():
    """被抓起來：慌張大叫。"""
    out = np.zeros(int(0.9 * SR))
    place(out, bawk(720, 0.32, 0.9), 0.0)
    place(out, bawk(780, 0.22, 1.0), 0.3)
    place(out, buk(600, 0.08), 0.56)
    place(out, buk(620, 0.07), 0.66)
    return reverb(out, 0.4, 0.12)


# ───────────────────────── 動作音效

def pluck_sfx(i):
    """拔毛：「咻」一聲羽毛被扯下來，加一點點小 pop。"""
    dur = 0.16
    n = int(dur * SR)
    x = bp(noise(n), 2500 + i * 400, 9000) * expdec(n, 0.03 + i * 0.006)
    # 扯的那一下：很短的往下滑的音
    pop = np.sin(2 * np.pi * np.cumsum(np.linspace(1200 + i * 150, 300, n)) / SR) * expdec(n, 0.012)
    swish = bp(noise(n), 900, 3000) * np.linspace(0.0, 1.0, n) ** 2 * expdec(n, 0.05) * 0.5
    return fade(x * 0.8 + pop * 0.6 + swish, 0.001, 0.02)


def pluck_done():
    """拔光了：滑稽的「啵～嗡」＋雞小小抱怨一聲。"""
    dur = 0.7
    n = int(dur * SR)
    tt = t_(dur)
    f = 180 + 260 * (1 - np.exp(-tt * 18)) + 25 * np.sin(2 * np.pi * 9 * tt) * np.exp(-tt * 4)
    boing = (np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.3 * np.sin(4 * np.pi * np.cumsum(f) / SR)) * expdec(n, 0.22)
    pop = np.sin(2 * np.pi * np.cumsum(np.linspace(900, 250, int(0.03 * SR))) / SR) * expdec(int(0.03 * SR), 0.008)
    out = boing * 0.7
    place(out, pop, 0.0)
    place(out, buk(560, 0.07) * 0.6, 0.18)
    place(out, bawk(680, 0.2, 0.3) * 0.5, 0.28)
    return out


def step_grass(i):
    dur = 0.22
    n = int(dur * SR)
    out = np.zeros(n)
    for k in range(3):
        m = int(R.uniform(0.03, 0.07) * SR)
        crunch = bp(noise(m), 1800 + i * 200, 7000) * expdec(m, 0.015)
        place(out, crunch * R.uniform(0.4, 0.9), k * R.uniform(0.012, 0.03))
    thump = np.sin(2 * np.pi * np.cumsum(np.linspace(110, 60, n)) / SR) * expdec(n, 0.03)
    dirt = lp(noise(n), 900) * expdec(n, 0.04)
    return fade(out * 0.6 + thump * 0.7 + dirt * 0.5, 0.001, 0.03)


def step_wood(i):
    dur = 0.3
    n = int(dur * SR)
    exc = noise(n) * expdec(n, 0.004)
    body = peak(exc, 140 + i * 12, 12) * 2.5 + peak(exc, 420 + i * 30, 10) + peak(exc, 950, 8) * 0.5
    thump = np.sin(2 * np.pi * np.cumsum(np.linspace(130, 70, n)) / SR) * expdec(n, 0.04)
    knock = bp(noise(n), 1500, 4000) * expdec(n, 0.006) * 0.4
    return fade(body * 0.7 + thump + knock, 0.001, 0.05)


def bell(f, dur, tau=0.4, partials=((1, 1), (2.76, 0.4), (5.4, 0.2), (8.93, 0.08))):
    n = int(dur * SR)
    tt = t_(dur)
    out = np.zeros(n)
    for r, a in partials:
        out += a * np.sin(2 * np.pi * f * r * tt) * expdec(n, tau / r ** 0.5)
    return out


def coin():
    out = np.zeros(int(0.8 * SR))
    place(out, bell(1568, 0.6, 0.25), 0.0)
    place(out, bell(2093, 0.7, 0.35), 0.07)
    tick = bp(noise(int(0.02 * SR)), 3000, 9000) * expdec(int(0.02 * SR), 0.003)
    place(out, tick, 0.0)
    place(out, tick, 0.07)
    return reverb(out, 0.5, 0.15)


def metal_hit(base=300, tau=0.25, dur=0.6):
    n = int(dur * SR)
    exc = noise(n) * expdec(n, 0.003)
    out = np.zeros(n)
    for r, q, a in [(1, 30, 1.0), (2.4, 35, 0.7), (4.47, 40, 0.5), (8.8, 45, 0.3)]:
        out += peak(exc, base * r, q) * a
    return out * expdec(n, tau) * 3


def machine_sell():
    """加工機吃進一隻：卡一聲，機器轉一下，叮。"""
    out = np.zeros(int(1.1 * SR))
    place(out, metal_hit(260, 0.12, 0.4), 0.0)
    n = int(0.45 * SR)
    whir = harmonic(np.linspace(70, 140, n), 8) * adsr(n, 0.05, 0.1, 0.7, 0.15) * 0.4
    whir += bp(noise(n), 300, 1200) * adsr(n, 0.05, 0.1, 0.5, 0.15) * 0.3
    place(out, whir, 0.05)
    place(out, metal_hit(410, 0.08, 0.3) * 0.6, 0.42)
    place(out, coin() * 0.7, 0.45)
    return out


def machine_loop():
    dur = 4.0 + 0.5
    n = int(dur * SR)
    tt = t_(dur)
    hum = harmonic(np.full(n, 55.0), 10, 1.2) * (0.8 + 0.2 * np.sin(2 * np.pi * 2 * tt))
    rattle = bp(noise(n), 600, 2500) * (0.5 + 0.5 * np.abs(np.sin(2 * np.pi * 4 * tt))) * 0.25
    out = hum * 0.5 + rattle
    for k in range(9):
        place(out, metal_hit(R.uniform(330, 380), 0.06, 0.2) * 0.35, k * 0.5)
    return loopify(out, 0.5)


def chute_feed():
    """丟進通道：濕濕的悶響，往下掉很深，底下有東西回應。"""
    out = np.zeros(int(3.0 * SR))
    n = int(0.6 * SR)
    thud = np.sin(2 * np.pi * np.cumsum(np.linspace(90, 30, n)) / SR) * expdec(n, 0.15)
    sq = bp(noise(n), 300, 1600) * expdec(n, 0.07)
    sq = peak(sq, 700, 3) * 0.5
    place(out, thud + sq * 0.6, 0.0)
    # 往下掉的「咕——」越來越遠
    fall = lp(bawk(500, 0.5, 0.2), 1500) * 0.35
    place(out, fall, 0.05)
    # 很深的地方傳回來的低吼
    m = int(1.6 * SR)
    growl = harmonic(np.linspace(48, 40, m), 14, 0.8) * (1 + 0.5 * lp(noise(m), 20))
    growl = lp(growl, 400) * np.sin(np.linspace(0, np.pi, m)) ** 2 * 0.5
    place(out, growl, 0.8)
    return reverb(out, 2.2, 0.45, 2500)


def chute_loop():
    dur = 12.0 + 1.0
    n = int(dur * SR)
    tt = t_(dur)
    drone = harmonic(np.full(n, 41.2), 10, 1.0) + harmonic(np.full(n, 41.2 * 1.498 + 0.15), 8, 1.2) * 0.6
    drone = lp(drone, 300) * (0.7 + 0.3 * np.sin(2 * np.pi * tt / 6.5))
    breath = bp(pink(n), 150, 600) * (0.5 + 0.5 * np.sin(2 * np.pi * tt / 3.25 - 1)) ** 3 * 0.6
    out = drone * 0.6 + breath
    # 心跳
    for k in range(int(dur / 1.3)):
        b = np.sin(2 * np.pi * np.cumsum(np.linspace(60, 35, int(0.18 * SR))) / SR) * expdec(int(0.18 * SR), 0.05)
        place(out, b * 0.8, k * 1.3)
        place(out, b * 0.55, k * 1.3 + 0.28)
    return loopify(reverb(out, 1.5, 0.35, 2000)[:n], 1.0)


def gate_creak():
    """木門打開：吱——呀，再碰一聲。"""
    dur = 1.3
    n = int(dur * SR)
    tt = t_(dur)
    # 一卡一卡的摩擦：脈衝串，頻率慢慢變
    rate = 38 + 30 * np.sin(np.pi * tt / dur) + 8 * np.sin(2 * np.pi * 3 * tt)
    ph = np.cumsum(rate) / SR
    pulses = (np.diff(np.floor(ph), prepend=0) > 0).astype(float)
    exc = signal.lfilter([1], [1, -0.6], pulses)
    body = peak(exc, 620, 18) + peak(exc, 1240, 20) * 0.6 + peak(exc, 2100, 25) * 0.3
    body *= np.sin(np.pi * np.clip(tt / dur, 0, 1)) ** 0.6
    out = np.zeros(int(1.8 * SR))
    place(out, body * 0.6, 0.0)
    m = int(0.4 * SR)
    thunk = peak(noise(m) * expdec(m, 0.004), 160, 8) * 3 + np.sin(2 * np.pi * 80 * t_(0.4)) * expdec(m, 0.06)
    place(out, thunk, 1.25)
    return reverb(out, 0.8, 0.2)


def ui_click():
    n = int(0.06 * SR)
    x = peak(noise(n) * expdec(n, 0.002), 1800, 6) + np.sin(2 * np.pi * 900 * t_(0.06)) * expdec(n, 0.01) * 0.5
    return fade(x, 0.0005, 0.01)


def ui_buy():
    out = np.zeros(int(0.9 * SR))
    place(out, ui_click(), 0.0)
    for k, f in enumerate([1046.5, 1318.5, 1568.0, 2093.0]):
        place(out, bell(f, 0.5, 0.18) * 0.7, 0.02 + k * 0.05)
    return reverb(out, 0.6, 0.2)


def ui_denied():
    out = np.zeros(int(0.35 * SR))
    for k, f in enumerate([220, 185]):
        n = int(0.12 * SR)
        x = harmonic(np.full(n, f), 6, 1.5) * adsr(n, 0.005, 0.03, 0.6, 0.04)
        place(out, lp(x, 1500), k * 0.13)
    return out


def ledger_open():
    """木板翻開：沙沙＋叩。"""
    n = int(0.35 * SR)
    swish = bp(noise(n), 600, 4000) * np.sin(np.linspace(0, np.pi, n)) ** 2 * 0.5
    out = swish
    place(out, step_wood(2) * 0.6, 0.18)
    return out


def belt_place():
    n = int(0.25 * SR)
    clack = peak(noise(n) * expdec(n, 0.003), 900, 10) + peak(noise(n) * expdec(n, 0.003), 2300, 12) * 0.6
    thud = np.sin(2 * np.pi * 120 * t_(0.25)) * expdec(n, 0.03)
    out = clack * 1.5 + thud
    place(out, metal_hit(700, 0.04, 0.15) * 0.3, 0.03)
    return fade(out, 0.0005, 0.03)


def belt_remove():
    n = int(0.3 * SR)
    pry = bp(noise(n), 800, 3000) * np.linspace(0, 1, n) ** 3 * expdec(n, 0.3)
    out = pry * 0.6
    place(out, belt_place() * 0.8, 0.12)
    return out


def marimba(f, dur=0.6):
    n = int(dur * SR)
    tt = t_(dur)
    return (np.sin(2 * np.pi * f * tt) * expdec(n, 0.35) + 0.4 * np.sin(2 * np.pi * f * 4 * tt) * expdec(n, 0.04)
            + 0.15 * np.sin(2 * np.pi * f * 10 * tt) * expdec(n, 0.01))


def unlock_fanfare():
    out = np.zeros(int(2.0 * SR))
    for k, f in enumerate([523.25, 659.25, 783.99, 1046.5]):
        place(out, marimba(f, 0.8), k * 0.11)
    for f in [523.25, 659.25, 783.99, 1046.5]:
        place(out, marimba(f, 1.4) * 0.5, 0.5)
    return reverb(out, 1.0, 0.25)


def reward_sparkle():
    out = np.zeros(int(1.5 * SR))
    notes = [1318.5, 1568.0, 1975.5, 2637.0, 3136.0]
    for k, f in enumerate(notes):
        place(out, bell(f, 0.8, 0.3) * 0.6, k * 0.06)
    shimmer = hp(noise(int(0.6 * SR)), 6000) * np.linspace(1, 0, int(0.6 * SR)) ** 2 * 0.15
    place(out, shimmer, 0.0)
    return reverb(out, 1.0, 0.3)


def horror_stinger():
    """怪事發生：低沉的一聲＋不協和的弦。"""
    dur = 5.0
    out = np.zeros(int(dur * SR))
    # 倒放的鈸往上衝
    m = int(1.2 * SR)
    swell = hp(noise(m), 3000) * np.linspace(0, 1, m) ** 3 * 0.35
    place(out, swell, 0.0)
    n = int(3.5 * SR)
    boom = np.sin(2 * np.pi * np.cumsum(np.linspace(55, 28, n)) / SR) * expdec(n, 0.8)
    boom += lp(noise(n), 200) * expdec(n, 0.3) * 0.6
    place(out, boom * 1.2, 1.2)
    tt = t_(3.6)
    cl = np.zeros(len(tt))
    for f in [146.8, 155.6, 220.0, 233.1]:   # D、降E、A、降B：互相打架
        cl += harmonic(f * (1 + 0.003 * np.sin(2 * np.pi * 0.3 * tt)), 12, 1.0)
    cl = lp(cl, 1800) * adsr(len(tt), 0.3, 0.5, 0.6, 1.5) * 0.35
    place(out, cl, 1.2)
    return reverb(out, 3.0, 0.4, 3000)


# ───────────────────────── 環境音

def birds(dur, density=0.5):
    out = np.zeros(int(dur * SR))
    t0 = 0.0
    while t0 < dur - 1.0:
        t0 += R.exponential(1.0 / density)
        kind = R.integers(0, 3)
        base = R.uniform(2800, 4800)
        for j in range(R.integers(2, 6)):
            d = R.uniform(0.05, 0.12)
            n = int(d * SR)
            if kind == 0:
                f = np.linspace(base, base * 1.4, n)
            elif kind == 1:
                f = base * (1 + 0.15 * np.sin(2 * np.pi * 30 * t_(d)))
            else:
                f = np.linspace(base * 1.3, base * 0.9, n)
            ch = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.linspace(0, np.pi, n)) ** 2
            place(out, ch * R.uniform(0.15, 0.4), t0 + j * (d + R.uniform(0.02, 0.08)))
    return out


def ambience_day():
    dur = 40.0 + 2.0
    n = int(dur * SR)
    tt = t_(dur)
    wind = lp(pink(n), 500) * (0.55 + 0.45 * np.sin(2 * np.pi * tt / 9.0) * np.sin(2 * np.pi * tt / 23.0))
    leaves = bp(noise(n), 2500, 8000) * (0.5 + 0.5 * np.sin(2 * np.pi * tt / 7.0)) ** 4 * 0.08
    out = wind * 0.5 + leaves + birds(dur, 0.45) * 0.6
    return loopify(reverb(out, 1.5, 0.2)[:n], 2.0)


def ambience_dark():
    dur = 40.0 + 2.0
    n = int(dur * SR)
    tt = t_(dur)
    wind = lp(pink(n), 300) * (0.6 + 0.4 * np.sin(2 * np.pi * tt / 13.0))
    howl = bp(pink(n), 300, 700) * (0.5 + 0.5 * np.sin(2 * np.pi * tt / 17.0 + 1)) ** 6 * 0.6
    drone = lp(harmonic(np.full(n, 36.7), 8, 1.0), 200) * 0.25
    out = wind * 0.6 + howl + drone
    # 遠處木頭吱吱叫
    for k in range(4):
        c = lp(gate_creak()[:int(1.2 * SR)], 1500) * 0.15
        place(out, c, R.uniform(2, dur - 4))
    return loopify(reverb(out, 2.5, 0.35, 2500)[:n], 2.0)


def flock_loop():
    """一大群雞的背景聲：很多聲咕咕疊在一起。"""
    dur = 16.0 + 1.0
    n = int(dur * SR)
    out = np.zeros(n)
    for k in range(110):
        ph = cluck_phrase(R.integers(1, 4), R.random() < 0.35, R.uniform(0.85, 1.2))
        place(out, lp(ph, R.uniform(2500, 5000)) * R.uniform(0.15, 0.6), R.uniform(0, dur - 1.5))
    rustle = bp(noise(n), 1500, 6000) * 0.04
    return loopify(reverb(out + rustle, 1.2, 0.3)[:n], 1.0)


# ───────────────────────── 配樂

def ks(f, dur, bright=0.5, decay=0.996):
    """Karplus-Strong 撥弦（像班鳩琴／吉他）。"""
    n = int(dur * SR)
    p = max(2, int(SR / f))
    buf = R.uniform(-1, 1, p)
    buf = lp(np.concatenate([buf, buf]), 2000 + 8000 * bright)[p:]
    out = np.zeros(n)
    for i in range(n):
        v = buf[i % p]
        out[i] = v
        buf[i % p] = decay * 0.5 * (v + buf[(i + 1) % p])
    return out


_ks_cache = {}


def ks_note(midi, dur, bright=0.5, decay=0.996):
    key = (midi, round(dur, 3), bright, decay)
    if key not in _ks_cache:
        _ks_cache[key] = ks(440 * 2 ** ((midi - 69) / 12), dur, bright, decay)
    return _ks_cache[key]


def music_box(midi, dur):
    f = 440 * 2 ** ((midi - 69) / 12)
    return bell(f, dur, 0.9, ((1, 1), (3.0, 0.25), (6.1, 0.1)))


# 白天：G 大調，班鳩琴旋律＋撥弦低音＋反拍和弦＋沙鈴。16 小節循環。
BPM = 104
BEAT = 60 / BPM
CHORDS = ["G", "C", "D", "G", "Em", "C", "D", "D", "G", "C", "G", "Em", "C", "D", "G", "G"]
CHORD_NOTES = {"G": [55, 59, 62], "C": [48, 52, 55], "D": [50, 54, 57], "Em": [52, 55, 59]}
# 旋律：(拍子位置, midi, 長度拍)；兩段 8 小節
MELODY = [
    (0, 74, 0.5), (0.5, 71, 0.5), (1, 74, 1), (2, 76, 0.5), (2.5, 74, 0.5), (3, 71, 1),
    (4, 72, 0.5), (4.5, 76, 0.5), (5, 79, 1), (6, 76, 0.5), (6.5, 74, 0.5), (7, 72, 1),
    (8, 74, 0.5), (8.5, 76, 0.5), (9, 78, 1), (10, 81, 0.5), (10.5, 78, 0.5), (11, 74, 1),
    (12, 71, 0.5), (12.5, 74, 0.5), (13, 79, 1.5), (14.5, 78, 0.5), (15, 79, 1),
    (16, 76, 0.5), (16.5, 79, 0.5), (17, 83, 1), (18, 81, 0.5), (18.5, 79, 0.5), (19, 76, 1),
    (20, 72, 0.5), (20.5, 76, 0.5), (21, 79, 1), (22, 78, 0.5), (22.5, 76, 0.5), (23, 74, 1),
    (24, 74, 0.5), (24.5, 78, 0.5), (25, 81, 1), (26, 78, 0.5), (26.5, 76, 0.5), (27, 74, 0.5), (27.5, 72, 0.5),
    (28, 71, 1), (29, 74, 0.5), (29.5, 72, 0.5), (30, 71, 0.5), (30.5, 69, 0.5), (31, 67, 1),
]


def music_day():
    bars = len(CHORDS)
    dur = bars * 4 * BEAT
    tail = 2.5
    n = int((dur + tail) * SR)
    L = np.zeros(n)
    Rr = np.zeros(n)
    for b, ch in enumerate(CHORDS):
        t0 = b * 4 * BEAT
        notes = CHORD_NOTES[ch]
        root = notes[0] - 12
        # 低音：一、三拍根音和五音
        place(L, ks_note(root, 1.2, 0.3, 0.995) * 0.55, t0)
        place(Rr, ks_note(root, 1.2, 0.3, 0.995) * 0.55, t0)
        place(L, ks_note(root + 7, 1.2, 0.3, 0.995) * 0.45, t0 + 2 * BEAT)
        place(Rr, ks_note(root + 7, 1.2, 0.3, 0.995) * 0.45, t0 + 2 * BEAT)
        # 反拍的和弦（稍微往右）
        for beat in [1, 3]:
            for k, m in enumerate(notes):
                s = ks_note(m + 12, 0.5, 0.45, 0.99) * 0.13
                place(L, s * 0.7, t0 + beat * BEAT + k * 0.012)
                place(Rr, s, t0 + beat * BEAT + k * 0.012)
        # 沙鈴：八分音符
        for e in range(8):
            m = int(0.06 * SR)
            sh = hp(noise(m), 5000) * expdec(m, 0.015) * (0.09 if e % 2 else 0.05)
            place(L, sh, t0 + e * BEAT * 0.5 + 0.005)
            place(Rr, sh * 0.8, t0 + e * BEAT * 0.5)
    # 旋律：班鳩琴（亮一點，稍微往左），重複兩次（第二次高八度一些音）
    for rep in range(2):
        for (bt, m, ln) in MELODY:
            t0 = (bt + rep * 32) * BEAT
            s = ks_note(m, max(0.5, ln * BEAT * 1.6), 0.8, 0.993) * 0.32
            place(L, s, t0)
            place(Rr, s * 0.75, t0 + 0.008)
            if rep == 1 and int(bt) % 4 == 0:
                place(L, ks_note(m + 12, 0.4, 0.9, 0.99) * 0.08, t0 + 0.01)
    L = reverb(L, 1.2, 0.18)[:n]
    Rr = reverb(Rr, 1.25, 0.18)[:n]
    # 循環：尾音疊回開頭
    k = int(dur * SR)
    tl = int(tail * SR)
    for ch in (L, Rr):
        ch[:tl] += ch[k:k + tl]
    return L[:k], Rr[:k]


def music_dark():
    """黑暗：低音持續音、不協和的長音，加上走音的音樂盒在彈白天的旋律。"""
    dur = 48.0
    tail = 4.0
    n = int((dur + tail) * SR)
    tt = t_(dur + tail)
    drone = harmonic(36.7 * (1 + 0.002 * np.sin(2 * np.pi * 0.07 * tt)), 16, 1.0)
    drone += harmonic(36.7 * 1.5 * (1 + 0.003 * np.sin(2 * np.pi * 0.05 * tt + 1)), 12, 1.1) * 0.6
    cutoff = 250 + 200 * (0.5 + 0.5 * np.sin(2 * np.pi * tt / 16.0))
    # 慢慢開合的濾波（分段做）
    seg = int(0.5 * SR)
    d2 = np.zeros_like(drone)
    for i in range(0, n, seg):
        d2[i:i + seg] = lp(drone[max(0, i - 2000):i + seg], float(cutoff[i]))[-len(drone[i:i + seg]):]
    L = d2 * 0.5
    Rr = d2 * 0.5
    # 不協和的高音弦（D 和降 E）
    for (t0, f, ln) in [(4, 587.3, 10), (14, 622.3, 10), (26, 587.3, 8), (36, 554.4, 10)]:
        m = int(ln * SR)
        x = harmonic(f * (1 + 0.004 * np.sin(2 * np.pi * 5 * t_(ln))), 6, 1.4) * adsr(m, 2.5, 1, 0.8, 3) * 0.08
        place(L, x, t0)
        place(Rr, x * 0.6, t0 + 0.02)
    # 音樂盒：白天的旋律放慢、走音、零零落落
    speed = 1.55
    for (bt, m, ln) in MELODY[:24]:
        if R.random() < 0.18:
            continue
        t0 = 2.0 + bt * BEAT * speed + R.uniform(-0.03, 0.06)
        if t0 > dur - 3:
            break
        detune = R.uniform(-0.35, -0.1)
        f = 440 * 2 ** ((m + 12 + detune - 69) / 12)
        x = bell(f, 2.0, 0.7, ((1, 1), (3.0, 0.22), (6.1, 0.08)))
        x = x * (1 + 0.004 * np.sin(2 * np.pi * 0.8 * t_(2.0)))
        place(L, x * 0.16, t0)
        place(Rr, x * 0.2, t0 + 0.01)
    # 偶爾的一聲低沉鋼琴
    for t0, m in [(8, 38), (20, 39), (32, 38), (44, 37)]:
        x = ks_note(m, 4.0, 0.2, 0.998) * 0.4
        place(L, x, t0)
        place(Rr, x, t0)
    L = reverb(L, 3.5, 0.45, 3000)[:n]
    Rr = reverb(Rr, 3.6, 0.45, 3000)[:n]
    k = int(dur * SR)
    tl = int(tail * SR)
    for ch in (L, Rr):
        w = np.linspace(0, 1, tl)
        ch[:tl] = ch[:tl] * w + ch[k:k + tl] * (1 - w) + ch[:tl] * 0
    return L[:k], Rr[:k]


def heart_loop():
    """雞群一起看過來時的心跳：低沉的兩下，底下墊一層低鳴。一次心跳 1.1 秒，共 8 次。"""
    beat, n_beats = 1.1, 8
    n = int(beat * SR) * n_beats
    x = np.zeros(n)
    t = t_(0.5)
    for i in range(n_beats):
        for at, amp in ((0.0, 1.0), (0.28, 0.7)):
            f = 48 + 42 * np.exp(-t / 0.035)
            thump = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.11)
            thump = thump + 0.35 * np.sin(4 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.07)   # 小喇叭也聽得到
            thump = thump * np.minimum(1, t / 0.004)
            idx = (int((i * beat + at) * SR) + np.arange(len(t))) % n
            x[idx] += thump * amp * 0.8
    T = np.arange(n) / SR
    L = n / SR
    def cyc(f):      # 湊成整數個週期，頭尾才接得起來
        return round(f * L) / L
    drone = np.sin(2 * np.pi * cyc(55) * T) + 0.7 * np.sin(2 * np.pi * cyc(58.3) * T) + 0.4 * np.sin(2 * np.pi * cyc(110.6) * T)
    drone *= 0.75 + 0.25 * np.sin(2 * np.pi * cyc(0.23) * T)
    return x + drone * 0.11


def main():
    # 雞叫改用真實錄音，見 make_chicken_real.py 和 real_src/CREDITS.md
    import make_chicken_real
    make_chicken_real.main()
    for i in range(4):
        save_wav("pluck_%d" % i, pluck_sfx(i))
    save_wav("pluck_done", pluck_done())
    for i in range(4):
        save_wav("step_grass_%d" % i, step_grass(i), -4)
        save_wav("step_wood_%d" % i, step_wood(i), -4)
    save_wav("coin", coin())
    save_wav("machine_sell", machine_sell())
    save_wav("chute_feed", chute_feed())
    save_wav("gate_open", gate_creak())
    save_wav("ui_click", ui_click(), -3)
    save_wav("ui_buy", ui_buy())
    save_wav("ui_denied", ui_denied(), -3)
    save_wav("ledger_open", ledger_open(), -3)
    save_wav("belt_place", belt_place())
    save_wav("belt_remove", belt_remove())
    save_wav("unlock", unlock_fanfare())
    save_wav("reward", reward_sparkle())
    save_wav("stinger", horror_stinger())
    save_ogg("loop_machine", machine_loop(), -3)
    save_ogg("loop_chute", chute_loop(), -2)
    save_ogg("amb_day", ambience_day(), -3)
    save_ogg("amb_dark", ambience_dark(), -3)
    save_ogg("loop_heart", heart_loop(), -2)
    L, Rr = music_day()
    save_ogg("music_day", None, -2, (L, Rr))
    L, Rr = music_dark()
    save_ogg("music_dark", None, -2, (L, Rr))


if __name__ == "__main__":
    main()
