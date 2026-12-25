"""從真實雞叫錄音（real_src/，CC0，見 real_src/CREDITS.md）剪出遊戲用的雞叫。

產出：
  loop_flock.ogg   雞群環境聲（可無縫循環，遊戲依該區剩下的雞數調音量）
  cluck_0..3.wav   單隻雞「咯咯咯—咯！」一句
  buk_0..2.wav     單聲短「咯」（拔毛時、雞群附近零星）
  squawk.wav       被抓起來時的驚叫
"""
import os
import subprocess
import numpy as np
from scipy import signal

import make_audio as A

SR = A.SR
SRC = os.path.join(A.OUT, "real_src")
PITCH = 0.88      # 整體壓低約 2 個半音（試玩回饋：原本太尖）


def load(name):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(SRC, name),
                          "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"],
                         capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).astype(np.float64)
    return A.hp(x, 110)


def load_low(name):
    """讀進來就整體壓低音調；後面剪的秒數換算到壓低後的時間軸（÷PITCH）。"""
    return repitch(load(name), PITCH)


def T(sec):
    return sec / PITCH


def cut(x, a, b, fade_in=0.006, fade_out=0.04):
    y = x[int(a * SR):int(b * SR)].copy()
    fi, fo = int(fade_in * SR), int(fade_out * SR)
    y[:fi] *= np.linspace(0, 1, fi)
    y[-fo:] *= np.linspace(1, 0, fo)
    return y


def repitch(x, r):
    """r > 1 聲音變高變短（像不同隻雞）。"""
    return signal.resample(x, int(len(x) / r))


def circular(x, fade=1.0):
    """把尾巴疊回開頭，變成可無縫循環。"""
    f = int(fade * SR)
    y = x[:-f].copy()
    w = np.linspace(0, 1, f)
    y[:f] = y[:f] * np.sqrt(w) + x[-f:] * np.sqrt(1 - w)
    return y


def add_wrap(dst, x, at, gain):
    idx = (np.arange(len(x)) + int(at * SR)) % len(dst)
    np.add.at(dst, idx, x * gain)


def rms(x):
    return np.sqrt(np.mean(x ** 2)) + 1e-12


def flock_loop(house, lay, lay1):
    base = circular(house, 1.0)                  # ≈17 秒
    out = base.copy()
    L = len(out)
    g = rms(base)
    # 再疊幾隻不同音高、不同時間的母雞，聽起來是一大群
    layers = [
        (lay[:min(len(lay), L - SR)], 1.00, 2.0, 0.55),
        (lay[:min(len(lay), L - SR)], 1.09, 9.5, 0.40),
        (lay1, 0.93, 5.0, 0.35),
        (lay1, 1.15, 12.5, 0.30),
    ]
    for x, r, at, k in layers:
        y = repitch(x, r)[:L - SR]
        y = cut(y, 0, len(y) / SR, 0.3, 0.6)
        add_wrap(out, y, at, k * g / rms(y))
    return out


def main():
    house = load_low("henhouse.ogg")
    lay = load_low("hens_lay.ogg")
    lay1 = load_low("hen_lays.ogg")
    angry = load_low("hen_annoyed.ogg")

    A.save_ogg("loop_flock", flock_loop(house, lay, lay1), -2)

    # 「咯咯咯—咯！」：幾聲短咯接一聲長叫
    phrases = [(lay1, 1.90, 3.10), (lay, 1.55, 2.85), (lay, 5.50, 6.98), (lay1, 7.30, 8.70)]
    for i, (x, a, b) in enumerate(phrases):
        A.save_wav("cluck_%d" % i, A.reverb(cut(x, T(a), T(b)), 0.25, 0.08))

    # 單聲短咯
    for i, a in enumerate([1.07, 1.63, 4.66]):
        A.save_wav("buk_%d" % i, cut(lay, T(a), T(a + 0.16), 0.004, 0.05))

    # 被抓起來的驚叫：生氣母雞連叫幾聲，稍微加快一點更慌張（音調仍比原錄音低）
    sq = repitch(cut(angry, 0.0, T(1.05), 0.003, 0.15), 1.06)
    A.save_wav("squawk", A.reverb(sq, 0.2, 0.06))


if __name__ == "__main__":
    main()
