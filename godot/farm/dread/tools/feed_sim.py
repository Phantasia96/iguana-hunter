"""「餵洞有代價」的平衡模擬：只賣、只餵、混合都要走得通，而且沒有一種明顯最快。

python3 feed_sim.py

數字要跟 chicken_proto.gd 的「餵洞的代價」那一段一樣。
"""
import pacing_sim2 as S

SHARE = [(50, .18, 0, 0, 0), (300, .14, .14, 0, 0), (1000, .14, .09, .06, 0),
         (3000, .18, .11, .08, .03), (10000, .20, .14, .12, .06), (30000, .20, .17, .17, .11)]  # 餵到多少：第 1 到第 4 階段各佔幾成
SELL = [1.0, 0.6, 0.25, 0.2, 0.1]      # 加工機付幾成
FEED = [0.7, 0.9, 1.1, 1.15, 1.3]      # 通道付幾成
HUNGER_SEC = 240.0            # 多久沒餵就上來搶
RAID_SEC = 30.0
HAND_BASKET = 0.8             # 親手丟滿滿一簍至少飽這麼多
RAID_TAKE = 0.7               # 搶的時候，幫手和產線的貨被拿走幾成


DRAG = 0.5                    # 長牙的雞會咬：幫手和產線慢下來（乘上第 2 階段以上佔的比例）


class Cost:
    def __init__(self):
        self.by_hand = 0.0; self.hunger = 0.0; self.raid = 0.0; self.raids = 0; self.taken = 0.0

    def share(self, fed, caught):
        m = (0.0,) * 4
        for row in SHARE:
            if fed >= row[0]:
                m = row[1:]
        return m if fed >= SHARE[0][0] else ((0.06, 0.0, 0.0, 0.0) if caught >= 1000 else m)

    def drag(self, fed):
        return 1.0 - DRAG * sum(self.share(fed, 0)[1:])

    def step(self, t, dt, got, ff, hand, fed, sold, price, money):
        m = self.share(fed, fed + sold + self.taken)
        m = [1 - sum(m), *m]
        # 飢餓：餵相當於 30 秒產量就飽
        if fed + sold + self.taken > 500:
            if self.raid > 0:
                self.raid -= dt
                lost = got * (1 - hand) * RAID_TAKE
                self.taken += lost; got -= lost; ff = min(ff, got)
            else:
                self.hunger += dt / HUNGER_SEC
            need = max(8.0, got / dt * 30)
            self.hunger = max(0.0, self.hunger - max(ff / need, HAND_BASKET * self.by_hand))
            if self.hunger >= 1:
                self.raids += 1; self.raid = RAID_SEC; self.hunger = 0.25
        sl = got - ff
        a = sum(x * y for x, y in zip(m, SELL)); b = sum(x * y for x, y in zip(m, FEED))
        return (sl * a + ff * b) * price, ff, sl


PLAYS = [
    ('只賣', dict(hand_feed=0, line_feed=0, mud_to_chute=0), 0.0),
    ('偶爾餵一簍', dict(hand_feed=.10, line_feed=0), 0.0),
    ('幫手餵、產線賣', dict(hand_feed=.10, line_feed=0), 1.0),
    ('一半一半', dict(hand_feed=.5, line_feed=.5), 0.5),
    ('前期賣後期餵', dict(hand_feed=.3, line_feed=1.0), 0.3),
    ('只餵', dict(hand_feed=1.0, line_feed=1.0), 1.0),
]


def play(name, over, ff):
    c = dict(S.HAND); c.update(over); c['sell_bonus'] = 0.6
    fc = Cost(); c['feed_cost'] = fc
    r = S.run(c, feed_frac=ff)
    return r, fc


if __name__ == '__main__':
    base = dict(S.HAND, sell_bonus=.6)
    print('改之前 只賣 %.1f 混合 %.1f' % (S.run(dict(base, hand_feed=0, mud_to_chute=0))['total_min'], S.run(base, feed_frac=.3)['total_min']))
    for n, o, f in PLAYS:
        r, fc = play(n, o, f)
        print('%-8s %5.1f 分　餵 %6d（%.0f%%）　被搶 %5d（%d 次）　加工機 %d 級　開門 %s' % (
            n, r['total_min'], r['fed'], r['fed'] / 1000, fc.taken, fc.raids, r['machine'], [v[0] for v in r['unlock'].values()]))
