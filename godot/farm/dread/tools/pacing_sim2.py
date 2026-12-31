"""第 5 輪的節奏模擬（取代 pacing_sim.py 的粗模型）。

python3 pacing_sim2.py          # 現在的數值 vs 新數值
python3 pacing_sim2.py -v       # 列出每一筆購買發生在完成幾 %

舊模型估錯的地方（真人 3% 就把玩家和幫手升滿，舊模型說要 20 分鐘以上）：
  1. 出售獎勵 = 數量 × 「當下」售價 × 1.5，而售價跟著加工機等級指數成長，
     舊模型沒算到它在前 5% 就給了好幾萬。
  2. 手抓太慢：舊模型每隻固定 1.2 秒＋走路用 3.6 公尺/秒，真人站在雞群裡按住左鍵，
     一隻大約 0.4 秒抓＋點擊數 × 0.18 秒，送貨用跑的（5.5 公尺/秒）。
  3. 沒算金雞（一隻抵一分鐘收入）、投餵獎勵的售價加成、連續抓雞。
這裡全部照遊戲裡的數字算，再用「真人 3% 升滿」這個點來核對。
"""
import math, sys

ZP = [100, 400, 4500, 15000, 30000, 50000]
TOTAL = sum(ZP)
UNL = 0.10
D = [10, 16, 26, 40, 52, 64]         # 加工機到每一區（單程，公尺）
SELL = [10, 40, 100, 250, 600, 1500, 4000, 10000, 25000, 60000]
BOONS = [(10, 'price', .05), (30, 'helper', 1), (80, 'price', .05), (150, 'pluck_up', 1), (300, 'speed', .3),
         (600, 'kit', 0), (1000, 'hand', 0), (2000, 'calm', 0), (4000, 'line', .2), (8000, 'price', .2),
         (15000, 'lift', 0), (30000, 'line', .3)]
LINE_RATES = [0, 1, 2, 3, 4, 5.5]


def run(cfg, verbose=False, feed_frac=0.0):
    pool = ZP[:]
    unlocked = [True] + [False] * 5
    unl_t = {}
    money = 0.0; t = 0.0; dt = 0.5
    L = {k: 0 for k in ['pluck', 'basket', 'autograb', 'helper', 'worker', 'machine', 'line', 'net', 'vac', 'hand']}
    have = {'net': False, 'vac': False, 'hand': False}
    bins = [0] * 6; sold = 0; fed = 0.0; sell_i = 0; boon_i = 0
    price_mult = 1.0; helper_mult = 1.0; line_mult = 1.0
    special_t = 0.0
    buys = []
    rate_log = []      # (完成%, 每秒收入)
    last_m = 0.0

    def done_pct():
        return 100.0 * (1 - sum(pool) / TOTAL)

    def price():
        return 1.5 ** L['machine'] * price_mult

    def costs():
        c = {}
        for k in ['pluck', 'basket', 'autograb', 'worker', 'net', 'vac', 'hand']:
            tab = cfg['cost'][k]
            if k in have and not have[k]:
                continue
            if k == 'autograb' and not (L['pluck'] >= 3 and L['basket'] >= 3):
                continue
            if L[k] < len(tab):
                c[k] = tab[L[k]]
        if L['helper'] < 8:
            c['helper'] = cfg['helper_list'][L['helper']] if 'helper_list' in cfg else cfg['helper_base'] * cfg['helper_mul'] ** L['helper']
        if unlocked[2] and L['line'] < 5:
            c['line'] = cfg['line_cost'][L['line']]
        c['machine'] = cfg['machine_base'] * cfg['machine_mul'] ** L['machine']
        nb = sum(bins)
        for k in range(1, 6):
            if unlocked[k] and unlocked[2] and pool[k] > 0 and nb < 8 and L['line'] > 0:
                c['bin%d' % k] = 40 * 3 ** nb + [0, 150, 180, 330, 400, 470][k]
        return c

    def batch_time(n, k):
        """n 隻一起拔：點擊數 = 單隻點擊數 × (1 + (n-1)·k)，每下 0.18 秒"""
        cl = cfg['clicks'][L['pluck']]
        return math.ceil(cl * (1 + (n - 1) * k)) * 0.18

    def hand_rate(zone):
        cl = cfg['clicks'][L['pluck']]
        b = cfg['basket'][L['basket']]
        grab = 0.45 if L['autograb'] == 0 else 0.25
        per = grab + cl * 0.18                         # 徒手：一隻一隻
        opts = [per]
        free = []                                      # 不受樓層規則限制的工具（通道的手）
        T = cfg.get('tools')
        if T and have['net']:
            n = T['net_n'][L['net']]; k = T['net_k'][L['net']]
            opts.append((T['net_swing'] + batch_time(n, k)) / n)
        if T and have['vac']:
            r = T['vac_rate'][L['vac']]; B = T['vac_cap'][L['vac']]; k = T['vac_k'][L['vac']]
            duty = T['vac_duty'][L['vac']]               # 過熱停機的比例
            opts.append((B / r / duty + batch_time(B, k)) / B)
        if T and have['hand']:
            n = T['hand_n'][L['hand']]; k = T['hand_k'][L['hand']]
            h = max(T['hand_cd'][L['hand']], 1.0 + batch_time(n, k)) / n
            (free if T.get('hand_ignores_rule') else opts).append(h)
        dist = 5 if bins[zone] > 0 else D[zone]
        trip = 2 * dist / 5.5 + 1.0
        # 樓層規則：三樓要背對等雞爬過來、還會被叼走；四樓要繞到雞的背後。
        # tests/_bot.gd 量到三樓大約是二樓的 0.85–0.95 倍，這裡用 0.85
        rule = cfg.get('floor_rule', [1, 1, 1, 1, 1, 1])[zone]
        best = rule / (min(opts) + trip / b)
        if free:
            best = max(best, 1.0 / (min(free) + trip / b))
        return cfg['hand_eff'] * best

    while sum(pool) > 0 and t < 5 * 3600:
        zone = max([k for k in range(6) if unlocked[k] and pool[k] > 0], default=0)
        hr = hand_rate(zone)
        hz = min([k for k in range(6) if unlocked[k] and pool[k] > 0], default=0)
        wl = L['worker']
        sp = 2.6 * (1 + 0.35 * wl) * helper_mult
        dist = 5 if bins[hz] > 0 else D[hz]
        cyc = 2 * dist / sp + 1.6 / (1 + 0.35 * wl) / helper_mult + 0.35 + 0.6
        helper_rate = L['helper'] / cyc
        nb = sum(bins[k] for k in range(1, 6) if pool[k] > 0)
        line_rate = LINE_RATES[L['line']] * line_mult * nb
        if cfg.get('feed_cost') is not None:
            d = cfg['feed_cost'].drag(fed)
            helper_rate *= d; line_rate *= d
        take = (hr + helper_rate + line_rate) * dt
        got = 0.0
        for k in ([zone] + list(range(5, -1, -1))):
            if take <= 0:
                break
            if not unlocked[k]:
                continue
            x = min(take, pool[k]); pool[k] -= x; take -= x; got += x
        ff = min(feed_frac * helper_rate * dt + cfg.get('hand_feed', 0.0) * hr * dt
                 + cfg.get('line_feed', 0.0) * line_rate * dt, got)
        fc = cfg.get('feed_cost')                          # 餵洞的代價（feed_sim.py）；沒有就照舊
        if fc is None:
            fed += ff; sold += got - ff
            inc = (got - ff) * price() + ff * price() * 0.3
        else:
            fc.by_hand = cfg.get('hand_feed', 0.0) * hr * dt / cfg['basket'][L['basket']]      # 親手丟了幾簍
            inc, ff, sl = fc.step(t, dt, got, ff, hr * dt / max(1e-9, (hr + helper_rate + line_rate) * dt),
                                  fed, sold, price(), money)
            fed += ff; sold += sl
        money += inc
        rate_log.append((done_pct(), inc / dt))
        while sell_i < len(SELL) and sold >= SELL[sell_i]:
            bonus = SELL[sell_i] * price() * cfg.get('sell_bonus', 1.5)
            money += bonus; sell_i += 1
            rate_log.append((done_pct(), bonus / 60.0))      # 攤成一分鐘的收入
        while boon_i < len(BOONS) and fed >= BOONS[boon_i][0]:
            _, kind, v = BOONS[boon_i]; boon_i += 1
            if kind == 'price': price_mult *= 1 + v
            elif kind == 'speed': helper_mult *= 1 + v
            elif kind == 'line': line_mult *= 1 + v
            elif kind == 'helper' and L['helper'] < 8:
                L['helper'] += 1; buys.append((round(done_pct(), 2), round(t / 60, 1), 'helper', 0))
            elif kind == 'pluck_up' and L['pluck'] < len(cfg['clicks']) - 1:
                L['pluck'] += 1; buys.append((round(done_pct(), 2), round(t / 60, 1), 'pluck', 0))
            elif kind == 'hand': have['hand'] = True
        # 金雞：雞寮一樓打開後每 65 秒一隻，玩家抓到七成
        if unlocked[2]:
            special_t += dt
            if special_t >= 65:
                special_t = 0
                per_min = (line_rate + L['helper'] * 0.3) * price() * 60
                money += 0.7 * max(50 * price(), per_min) / 3     # 三種特殊雞裡一種是金雞
                fed += 0.7 * 200 / 3 * cfg.get('mud_to_chute', 0.0)   # 紅泥腳的雞丟通道算 200 隻
        for k in range(1, 6):
            if not unlocked[k] and pool[k - 1] <= math.ceil(ZP[k - 1] * UNL):
                unlocked[k] = True; unl_t[k] = (round(t / 60, 1), round(done_pct(), 1))
                for tool, z in cfg.get('tool_zone', {}).items():
                    if z == k:
                        have[tool] = True
        for tool, f in cfg.get('tool_fed', {}).items():
            if fed >= f and not have[tool]:
                have[tool] = True
        while True:
            c = costs()
            if not c:
                break
            k = min(c, key=c.get)
            if c[k] > money:
                break
            money -= c[k]
            buys.append((round(done_pct(), 2), round(t / 60, 1), k, round(c[k])))
            if k.startswith('bin'):
                bins[int(k[3:])] += 1
            else:
                L[k] += 1
        t += dt

    def maxed_at(keys, levels):
        last = 0.0
        for k in keys:
            got = [b for b in buys if b[2] == k]
            if len(got) < levels[k]:
                return None
            last = max(last, got[levels[k] - 1][0])
        return last

    lv = {k: len(cfg['cost'][k]) for k in cfg['cost']}
    lv['helper'] = 8
    ph = maxed_at(['pluck', 'basket', 'autograb', 'helper', 'worker'], lv)
    tools = [k for k in ['net', 'vac', 'hand'] if k in cfg.get('tool_zone', {}) or k in cfg.get('tool_fed', {})]
    tl = maxed_at(tools, lv) if tools else None
    return dict(total_min=round(t / 60, 1), unlock=unl_t, player_helper_maxed_pct=ph, tools_maxed_pct=tl,
                machine=L['machine'], buys=buys, rate_log=rate_log, fed=fed, have=have)


def rate_at(log, pct):
    win = max(0.02, pct * 0.25)
    xs = [r for p, r in log if abs(p - pct) <= win]
    if not xs:
        xs = [min(log, key=lambda e: abs(e[0] - pct))[1]]
    return sum(xs) / len(xs)


TARGETS = dict(
    pluck=[0.05, 0.5, 2.5, 9, 25],
    basket=[0.08, 0.8, 3.5, 13, 35],
    autograb=[18, 35, 55],
    worker=[0.6, 6, 22, 48],
    net=[1.2, 5, 12, 24, 42],
    vac=[7, 15, 28, 46, 66],
    hand=[52, 60, 67, 74, 80],
)
HELPER_T = [0.04, 0.15, 0.6, 2.5, 7, 16, 32, 52]
SECS = 75.0     # 每一級大約要存「那時候 75 秒的收入」


def tune(cfg, iters=25):
    c = dict(cfg); c['cost'] = dict(cfg['cost'])
    for it in range(iters):
        r = run(c, feed_frac=0.3)
        log = r['rate_log']
        if it == 0:
            for k, ts in TARGETS.items():
                c['cost'][k] = [max(10.0, rate_at(log, p) * SECS) for p in ts]
            c['helper_list'] = [max(20.0, rate_at(log, p) * SECS) for p in HELPER_T]
            continue
        # 照「實際在幾 % 買到」和目標的差距調價：太早買到就漲、太晚就降
        def adj(k, ts, arr):
            got = [b[0] for b in r['buys'] if b[2] == k]
            out = []
            for i, (p, cst) in enumerate(zip(ts, arr)):
                a = got[i] if i < len(got) else 100.0
                f = ((p + 0.5) / (a + 0.5)) ** 0.6
                v = max(10.0, cst * min(3.0, max(0.33, f)))
                if out:
                    v = max(v, out[-1] * 1.3)      # 每一級至少貴三成
                out.append(v)
            return out
        for k, ts in TARGETS.items():
            c['cost'][k] = adj(k, ts, c['cost'][k])
        c['helper_list'] = adj('helper', HELPER_T, c['helper_list'])
    for k in TARGETS:
        c['cost'][k] = [round_nice(v) for v in c['cost'][k]]
    c['helper_list'] = [round_nice(v) for v in c['helper_list']]
    return c


def round_nice(v):
    e = 10 ** max(0, int(math.log10(v)) - 1)
    return int(round(v / e) * e)


CUR = dict(
    clicks=[8, 6, 5, 4, 2, 1], basket=[1, 3, 6, 12, 25, 50],
    cost=dict(pluck=[10, 40, 150, 500, 2000], basket=[15, 60, 220, 800, 3000], autograb=[600, 2500, 8000],
              worker=[80, 400, 2000, 10000], net=[], vac=[], hand=[]),
    helper_base=30, helper_mul=1.7, line_cost=[200, 2000, 20000, 200000, 2000000],
    machine_base=40, machine_mul=3.0, hand_eff=0.85)

NEW = dict(CUR)
NEW.update(
    tools=dict(net_n=[3, 4, 5, 7, 9, 12], net_k=[0.5, 0.45, 0.4, 0.36, 0.32, 0.28], net_swing=0.8,
               vac_rate=[2.5, 3.2, 4, 5, 6.5, 8], vac_cap=[6, 8, 11, 15, 20, 26], vac_k=[0.42, 0.38, 0.34, 0.3, 0.27, 0.24],
               vac_duty=[0.55, 0.6, 0.65, 0.7, 0.75, 0.8],
               hand_n=[10, 13, 16, 20, 25, 30], hand_k=[0.16, 0.14, 0.12, 0.1, 0.09, 0.08], hand_cd=[8, 7.5, 7, 6.5, 6, 5.5]),
    tool_zone=dict(net=2, vac=3), tool_fed=dict(hand=1000), hand_feed=0.06)
NEW.update(sell_bonus=0.6, machine_mul=3.0)
NEW['cost'] = dict(CUR['cost'], net=[1] * 5, vac=[1] * 5, hand=[1] * 5)

HAND = dict(NEW)
HAND['cost'] = dict(
    pluck=[10, 60, 450, 12000, 150000], basket=[15, 120, 900, 18000, 200000],
    autograb=[60000, 170000, 300000], worker=[80, 1500, 40000, 250000],
    net=[800, 12000, 55000, 150000, 350000], vac=[20000, 65000, 160000, 300000, 500000],
    hand=[100000, 180000, 260000, 340000, 420000])   # 遊戲裡的 CLAW_COST
HAND['helper_list'] = [30, 50, 150, 600, 6000, 50000, 180000, 400000]
HAND['sell_bonus'] = float(sys.argv[sys.argv.index('--sb') + 1]) if '--sb' in sys.argv else 1.0
HAND['mud_to_chute'] = 0.6
HAND['floor_rule'] = [1, 1, 1, 1, 0.85, 0.85]
# 第 6 輪：吸雞機邊吸邊扯毛（拔一批幾乎跟拔一隻一樣快，但吸得慢、會過熱）；
# 通道的手抓上來的雞濕濕黏黏、比較難拔，但不管三四樓的規則、可以遠距離抓
HAND['tools'] = dict(HAND['tools'], vac_k=[0.06, 0.05, 0.04, 0.03, 0.02, 0.0],
                     hand_k=[0.3, 0.27, 0.24, 0.21, 0.18, 0.15], hand_ignores_rule=True)

if __name__ == '__main__':
    if '--hand' in sys.argv:
        r = run(HAND, feed_frac=0.3)
        print('手調數值：整輪 %.1f 分鐘，玩家＋幫手全滿在 %s%%，工具全滿在 %s%%，加工機 %d 級，餵了 %d' % (r['total_min'], r['player_helper_maxed_pct'], r['tools_maxed_pct'], r['machine'], r['fed']))
        print('  各區打開', r['unlock'], r['have'])
        for b in r['buys']:
            if not b[2].startswith('bin') and ('-v' in sys.argv or b[2] not in ('machine', 'line')):
                print('   ', b)
        sys.exit()
    if '--tune' in sys.argv:
        T = tune(NEW)
        print('cost =', T['cost'])
        print('helper =', T['helper_list'])
        r = run(T, feed_frac=0.3)
        print('新數值：整輪 %.1f 分鐘，玩家＋幫手全滿在 %s%%，工具全滿在 %s%%，加工機 %d 級，餵了 %d' % (r['total_min'], r['player_helper_maxed_pct'], r['tools_maxed_pct'], r['machine'], r['fed']))
        print('  各區打開', r['unlock'], r['have'])
        if '-v' in sys.argv:
            for b in r['buys']:
                if not b[2].startswith('bin'):
                    print('   ', b)
        sys.exit()
    r = run(CUR)
    print('現在的數值：整輪 %.1f 分鐘，玩家＋幫手全滿在完成 %s%%，加工機最後 %d 級' %
          (r['total_min'], r['player_helper_maxed_pct'], r['machine']))
    print('  各區打開（分鐘, %）', r['unlock'])
    if '-v' in sys.argv:
        for b in r['buys']:
            if b[2] in ('pluck', 'basket', 'autograb', 'helper', 'worker', 'machine'):
                print('   ', b)
