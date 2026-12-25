"""雞版本的節奏模擬：照遊戲裡的價格和速度，估每一區要玩幾分鐘。

python3 pacing_sim.py

很粗的模型：玩家每次都買最便宜的升級、手抓的效率打八折、幫手走最近的區、
每打開一區就蓋傳輸帶。真人會迷路、研究傳輸帶，實際大約再乘 1.3–1.5。
"""
import math, sys, json
def run(cfg, verbose=False):
    ZP=cfg['zones']; UNL=0.10
    D=[10,16,26,40,52,64]          # 加工機到每一區（單程，公尺）
    pool=ZP[:]; unlocked=[True]+[False]*5
    money=0.0; t=0.0; dt=0.5
    pluck_lv=basket_lv=helpers=wlv=line_lv=machine_lv=0
    bins=[0]*6; sold=0; sell_i=0
    SELL=[10,40,100,250,600,1500,4000,10000,25000,60000]
    CL=cfg.get('cl',[8,6,4,2,1]); BS=cfg.get('bs',[1,3,8,20,50])
    PC=cfg.get('pluck_cost',[10,50,250,1200]); BC=cfg.get('basket_cost',[15,80,400,2000])
    AG=cfg.get('autograb_cost',[]); ag=0; fed=0; boon_t={}
    BOONS=[10,30,80,150,300,600,1000,2000,4000,8000,15000,30000]
    hand_acc=0.0; helper_acc=0.0; line_acc=0.0
    times={}; buys=[]
    def price(): return 1.5**machine_lv
    def costs():
        c={}
        if pluck_lv<len(PC): c['pluck']=PC[pluck_lv]
        if basket_lv<len(BC): c['basket']=BC[basket_lv]
        if ag<len(AG) and pluck_lv>=3 and basket_lv>=3: c['autograb']=AG[ag]
        if helpers<8: c['helper']=cfg['helper_base']*cfg['helper_mul']**helpers
        if wlv<4: c['worker']=[80,400,2000,10000][wlv]
        if unlocked[2] and line_lv<5: c['line']=cfg['line_cost'][line_lv]
        c['machine']=cfg['machine_base']*cfg['machine_mul']**machine_lv
        # 一條傳輸帶（投入口＋線）：每一區第一個，或再加一個
        for k in range(1,6):
            if unlocked[k] and unlocked[2] and pool[k]>0 and bins[k]<cfg['max_bins']:
                nb=sum(bins)
                c['bin%d'%k]=cfg['bin_base']*cfg['bin_mul']**nb + [0,150,180,330,400,470][k]
        return c
    while sum(pool)>0 and t<4*3600:
        # 在哪一區抓（玩家去最外面打開的、還有雞的區）
        zone=max([k for k in range(6) if unlocked[k] and pool[k]>0], default=0)
        # 玩家手抓：每隻雞的時間
        b=BS[basket_lv]
        ov=1.2-0.5*min(ag,1)-0.1*max(ag-1,0)   # 連續抓雞：不用重新瞄準、點擊
        tpc=CL[pluck_lv]*0.2+ov + (2*D[zone]/3.6)/b
        if bins[zone]>0: tpc=CL[pluck_lv]*0.2+ov+ (2*5/3.6)/b
        hand_rate=1/tpc*cfg['hand_eff']
        # 幫手
        hz=min([k for k in range(6) if unlocked[k] and pool[k]>0], default=0)
        sp=2.6*(1+0.35*wlv)
        dist=5 if bins[hz]>0 else D[hz]
        cyc=2*dist/sp+1.6/(1+0.35*wlv)+0.6
        helper_rate=helpers/cyc
        # 產線
        lr=cfg['line_rates'][line_lv] if line_lv>0 else 0
        nb=sum(bins[k] for k in range(1,6) if pool[k]>0)
        line_rate=lr*(nb if cfg['per_bin'] else (1 if nb>0 else 0))
        take=(hand_rate+helper_rate+line_rate)*dt
        # 從各區拿
        n=take; got=0
        for k in ([zone]+list(range(5,-1,-1))):
            if n<=0: break
            if not unlocked[k]: continue
            x=min(n,pool[k]); pool[k]-=x; n-=x; got+=x
        ff=cfg.get('feed_frac',0.0)*helper_rate*dt
        ff=min(ff,got)
        fed+=ff; sold+=got-ff; money+=(got-ff)*price()+ff*price()*0.3
        for bt in BOONS:
            if fed>=bt and bt not in boon_t: boon_t[bt]=round(t/60,1)
        while sell_i<len(SELL) and sold>=SELL[sell_i]:
            money+=SELL[sell_i]*price()*1.5; sell_i+=1
        for k in range(1,6):
            if not unlocked[k] and pool[k-1]<=math.ceil(ZP[k-1]*UNL):
                unlocked[k]=True; times[k]=t
        # 買最便宜的
        while True:
            c=costs()
            if not c: break
            k=min(c,key=c.get)
            if c[k]>money: break
            money-=c[k]; buys.append((round(t/60,1),k))
            if k=='pluck': pluck_lv+=1
            elif k=='basket': basket_lv+=1
            elif k=='helper': helpers+=1
            elif k=='autograb': ag+=1
            elif k=='worker': wlv+=1
            elif k=='line': line_lv+=1
            elif k=='machine': machine_lv+=1
            else: bins[int(k[3:])]+=1
        t+=dt
    times[6]=t
    seg=[]; prev=0
    for k in range(1,7):
        seg.append(round((times.get(k,t)-prev)/60,1)); prev=times.get(k,t)
    return seg, round(t/60,1), dict(line_lv=line_lv,machine_lv=machine_lv,helpers=helpers,bins=bins,ag=ag,boons=boon_t,buys=[b for b in buys if b[1] in ('pluck','basket','autograb')])
OLD=dict(zones=[100,900,9000,20000,30000,40000], helper_base=30, helper_mul=1.7, line_cost=[200,2000,15000,80000,400000],
  line_rates=[0,3,12,40,120,350], machine_base=40, machine_mul=2.5, per_bin=False, max_bins=1, bin_base=40, bin_mul=1.0, hand_eff=0.8)
NEW=dict(OLD)
NEW.update(zones=[100,400,4500,15000,30000,50000], per_bin=True, line_rates=[0,1,2,3,4,5.5],
  line_cost=[200,2000,20000,200000,2000000], machine_mul=3.0, bin_base=40, bin_mul=3.0, max_bins=8)
V4=dict(NEW)
V4.update(cl=[8,6,5,4,2,1], bs=[1,3,6,12,25,50], pluck_cost=[10,40,150,500,2000], basket_cost=[15,60,220,800,3000],
  autograb_cost=[600,2500,8000])
V4F=dict(V4, feed_frac=0.4)
if __name__=='__main__':
    for name,c in [('第 1 版',OLD),('第 3 輪',NEW),('第 4 輪',V4),('第 4 輪＋4 成幫手投餵',V4F)]:
        seg,tot,info=run(c)
        print(name, '每一區幾分鐘', seg, '合計', tot, '分鐘')
        if '-v' in sys.argv: print('   ', info)
