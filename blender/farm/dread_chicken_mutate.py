"""變異雞：在 dread_chicken.py 的雞上面加東西，越後面越像外婆。

python dread_chicken_mutate.py <階段 1-4> <輸出.glb> [--preview 圖.png 動作:秒:f|n:角度 ...]

  1 眼神不對：兩顆眼睛一起盯著前方；拔光後肚皮有一條閉著的縫
  2 長牙：嘴裡有人的牙、長出白髮；那條縫睜開成一隻人的眼睛
  3 長手：翅膀尖和胸口伸出手；拔光後肚皮有眼睛和嘴
  4 她：眼鏡、白長髮；拔光後肚皮是外婆的臉

輸出 godot/assets/farm/dread_chicken_m1.glb 到 _m4.glb。骨架、動作和物件名稱跟原本的雞一樣，只是沒有 Flock。
"""
import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import dread_chicken as D

fx=D.fixed; mix=D.mix; srgb=D.srgb
IRIS=srgb(.42,.24,.12); IRIS2=srgb(.62,.42,.2); TOOTH=srgb(.95,.89,.74); GUM=srgb(.85,.36,.38); HAIR=srgb(.93,.92,.9)
OLD=srgb(.9,.68,.57); NAIL=srgb(.96,.86,.78); RIM=srgb(.30,.19,.10); LID=srgb(.88,.55,.48)
GLOSS=(2.0,1.0); SK=(2.0,.5); BK=(2.0,.7)

def human_eye(p,c,n,r,w,lid=.45,look=(0,0)):
    """人的眼睛：眼白、棕色虹膜、瞳孔，外面一圈眼皮。n 朝外。lid 0 閉著 1 全開"""
    n=Vector(n).normalized();c=Vector(c)
    up=Vector((0,0,1))-n*n.z
    if up.length<.1: up=Vector((0,1,0))
    up.normalize();rt=up.cross(n)
    B=Matrix((rt,up,n)).transposed()
    if lid>0:
        D.ellipsoid(p,c,(r,r*lid*1.05,r*.55),16,9,fx(srgb(.97,.93,.86)),w,GLOSS,B)
        d=(n+rt*look[0]+up*look[1]).normalized()
        o=c+n*(r*.40)+rt*look[0]*r+up*look[1]*r
        D.ellipsoid(p,o,(r*.46,r*min(.46,lid),r*.17),14,6,fx(IRIS2),w,GLOSS,B)
        D.ellipsoid(p,o+n*r*.05,(r*.36,r*min(.37,lid),r*.16),14,6,fx(IRIS),w,GLOSS,B)
        D.ellipsoid(p,o+n*r*.10,(r*.19,r*.19,r*.14),10,5,fx(D.PUPIL),w,GLOSS,B)
        D.ellipsoid(p,o+n*r*.2+up*r*.16-rt*r*.12,(r*.07,)*3,6,4,fx((1,1,1)),w,GLOSS,B)
    for s in (1,-1):   # 上下眼皮
        pts=[];rad=[]
        for i in range(9):
            a=math.pi*i/8
            pts.append(c+rt*math.cos(a)*r*1.12+up*(s*math.sin(a)*r*max(lid,.06)*1.08)+n*(r*.40*math.sin(a)+.001))
            rad.append(r*(.10+.13*math.sin(a)))
        D.tube(p,pts,rad,7,lambda k:fx(LID),lambda k:w,SK,2)
    if lid<=0:         # 閉著：一條深色的縫，加上睫毛，遠一點也看得出是眼睛
        line=[c+rt*x*r*1.1+up*(-.10*r*(1-x*x))+n*(r*.40*math.sqrt(max(0,1-x*x))+r*.24) for x in np.linspace(-1,1,9)]
        D.tube(p,line,[r*.03]+[r*.075]*7+[r*.03],6,lambda k:fx(srgb(.36,.13,.12)),lambda k:w,SK,1)
        for i in range(1,8):
            x=(i-4)/4;b=line[i]
            D.tube(p,[b,b-up*r*.20+rt*x*r*.10+n*r*.10,b-up*r*.36+rt*x*r*.24+n*r*.10],[r*.045,r*.035,r*.012],5,lambda k:fx(srgb(.30,.16,.13)),lambda k:w,SK,1)

def teeth_row(p,path,h,w,up,n_t,rng,gum=True,ragged=.12):
    """沿路徑排一排人的牙齒。path(k)->(點, 外法線, 切線)"""
    for i in range(n_t):
        k=(i+.5)/n_t;c,o,t=path(k);c=np.array(c,float)
        ww=np.linalg.norm(np.array(path((i+1)/n_t)[0])-np.array(path(i/n_t)[0]))*.47
        hh=h*(1+rng.uniform(-ragged,ragged))*(1.12 if abs(k-.5)<.5/n_t*1.6 else 1)
        U=np.array(up,float);B=Matrix((Vector(t).normalized(),Vector(o).normalized(),Vector(U))).transposed()
        D.ellipsoid(p,c+U*hh*.45,(ww,ww*.62,hh*.62),8,7,fx(mix(TOOTH,srgb(.8,.66,.42),rng.random()*.5)),w,BK,B)
    if gum:
        pts=[np.array(path(i/10)[0],float) for i in range(11)]
        D.tube(p,pts,[h*.32]*11,7,lambda k:fx(GUM),lambda k:w,SK,1)

def hair(p,root,d,ln,w,rng,droop=1.0,r=.0014,out=(0,0)):
    root=np.array(root,float);d=np.array(d,float);d/=np.linalg.norm(d);pts=[]
    ph=rng.uniform(0,6)
    for i in range(8):
        k=i/7
        q=root+d*ln*.35*k+np.array([out[0]*k,out[1]*k,-droop*ln*k*k])
        q=q+np.array([math.sin(ph+k*5),math.cos(ph+k*4),0])*.006*k
        pts.append(q)
    D.tube(p,pts,[r*(1-.6*i/7) for i in range(8)],4,lambda k:fx(mix(HAIR,srgb(.7,.69,.68),k*.4)),lambda k:w,BK,1)

def hand(p,c,d,side,w,s=1.0,bend=.4):
    """老人的手：手掌加五根手指。d 指尖方向，side 手掌寬的方向"""
    c=np.array(c,float);d=np.array(d,float);d/=np.linalg.norm(d)
    side=np.array(side,float);side-=d*side.dot(d);side/=np.linalg.norm(side);n=np.cross(d,side)
    B=Matrix((Vector(side),Vector(n),Vector(d))).transposed()
    D.ellipsoid(p,c,(.017*s,.0085*s,.021*s),10,8,fx(OLD),w,SK,B)
    for i,(a,l,o) in enumerate([(-.95,.026,-.013),(-.28,.036,-.0115),(-.06,.041,-.004),(.14,.037,.004),(.38,.029,.0115)]):
        dd=d*math.cos(a)+side*math.sin(a);b=c+side*o*s+d*(.013 if i else -.002)*s
        pts=[b];rr=[.0056]
        for j,(k,r) in enumerate([(.33,.0048),(.42,.0055),(.72,.0044),(.8,.0049),(1.0,.0036)]):
            pts.append(b+dd*l*k*s+n*(bend*l*k*k*s));rr.append(r)
        D.tube(p,pts,[q*s for q in rr],7,lambda k:fx(mix(OLD,srgb(.86,.52,.45),k*.7)),lambda k:w,SK,1)
        tip=pts[-1]
        D.ellipsoid(p,tip-n*.0028*s-dd*.002*s,(.0033*s,.0014*s,.0052*s),7,5,fx(NAIL),w,GLOSS,Matrix((Vector(np.cross(n,dd)),Vector(n),Vector(dd))).transposed())

def glasses(p,crack=True):
    w={"head":1.0}
    for s,r in ((-1,.047),(1,.053)):
        c=np.array((s*.051,.176,.590))
        pts=[c+np.array((math.cos(a)*r,-.012*abs(math.cos(a))**2,math.sin(a)*r)) for a in np.linspace(0,math.tau,25)]
        D.tube(p,pts,[.0046]*25,6,lambda k:fx(RIM),lambda k:w,BK)
        D.tube(p,[c+(s*r*.98,-.012,0),(s*.105,.09,.598),(s*.09,.03,.592)],[.0038]*3,5,lambda k:fx(RIM),lambda k:w,BK,3)
        if crack and s>0:
            for a,b in (((-.02,.045),(.004,.006)),((.004,.006),(.03,-.022)),((.004,.006),(-.03,-.02)),((.004,.006),(.036,.02))):
                D.tube(p,[c+(a[0],.006,a[1]),c+(b[0],.006,b[1])],[.0014]*2,4,lambda k:fx((1,1,1)),lambda k:w,GLOSS)
    D.tube(p,[(-.006,.179,.598),(0,.186,.604),(.004,.179,.598)],[.0042]*3,5,lambda k:fx(RIM),lambda k:w,BK,3)

def nk(t,u,out=0):
    return D.surf(D.NAKED,t,u)+D.surf_normal(D.NAKED,t,u)*out, D.surf_normal(D.NAKED,t,u)

def belly_path(t0,span,depth,out=.004):
    def f(k):
        u=math.pi-(k-.5)*span;t=t0-depth*math.sin(k*math.pi)
        c,n=nk(t,u,out);e=.02
        c2,_=nk(t0-depth*math.sin(min(1,k+e)*math.pi),math.pi-(k+e-.5)*span,out);c1,_=nk(t0-depth*math.sin(max(0,k-e)*math.pi),math.pi-(k-e-.5)*span,out)
        return c,n,c2-c1
    return f

def mouth(p,t0,span,gap,rng,n_t):
    body={"body":1.0}
    up=belly_path(t0+gap*.5,span,gap*.35);lo=belly_path(t0-gap*.5,span,gap*1.1)
    # 裡面黑紅色
    vs=[];cs=[]
    for f,o in ((up,.0),(lo,.0)):
        for i in range(15):
            c,n,_=f(i/14);vs.append(np.array(c)+n*(.0005));cs.append(fx(D.MOUTH))
    p.add(vs,D.grid_faces(2,15,closed=False)+D.grid_faces(2,15,closed=False,flip=True),cs,body,None,SK)
    teeth_row(p,up,.020,body,(0,-.12,-1),n_t,rng);teeth_row(p,lo,.016,body,(0,.05,1),n_t-1,rng)
    for f in (up,lo):
        pts=[np.array(f(i/12)[0])+np.array(f(i/12)[1])*.002 for i in range(13)]
        D.tube(p,pts,[.0065+.003*math.sin(i/12*math.pi) for i in range(13)],8,lambda k:fx(srgb(.82,.38,.36)),lambda k:body,SK)

def extra(stage,feathers,common,naked):
    rng=random.Random(5);head={"head":1.0};body={"body":1.0}
    if stage==1:
        c,n=nk(5.5,math.pi,.001);human_eye(naked,c,n,.034,body,lid=0)
    if stage>=2:
        # 嘴裡長出人的牙齒（假牙）
        def upath(k):
            a=(k-.5)*2.3;y=.150+.058*math.cos(a)**.9 if abs(a)<1.5 else .15
            return (math.sin(a)*.0285,.146+.061*math.cos(a),.5445),(math.sin(a),math.cos(a),0),(math.cos(a),-math.sin(a),0)
        teeth_row(common,upath,.0135,head,(0,0,-1),10,rng)
        def lpath(k):
            a=(k-.5)*2.2
            return (math.sin(a)*.0245,.142+.052*math.cos(a),.5435),(math.sin(a),math.cos(a),0),(math.cos(a),-math.sin(a),0)
        teeth_row(common,lpath,.0095,{"jaw":1.0},(0,0,1),9,rng)
        for i in range(9 if stage==2 else 16):
            a=rng.uniform(-2.4,2.4);hair(common,D.surf(D.FEATHERED,10.9,a),(math.sin(a),-math.cos(a),.6),rng.uniform(.09,.16),head,rng,.8,.0022,(math.sin(a)*.035,-math.cos(a)*.035))
    if stage==2:
        c,n=nk(5.5,math.pi,.001);human_eye(naked,c,n,.040,body,lid=.62,look=(.1,.12))
    if stage==3:
        c,n=nk(5.72,math.pi-.52,.001);human_eye(naked,c,n,.029,body,lid=.6,look=(-.1,.1))
        c,n=nk(5.68,math.pi+.55,.001);human_eye(naked,c,n,.034,body,lid=.75,look=(.1,.1))
        mouth(naked,5.12,1.75,.34,rng,9)
    if stage>=3:
        for s,nm in ((-1,"L"),(1,"R")):
            # 有毛時：手指從翅膀尖端伸出來；拔光後是一整隻手
            hand(feathers,(s*.158,-.125,.300),(s*.25,-1,-.35),(0,.35,-1),{"wing2_"+nm:1.0},1.25)
            for i in range(len(feathers.uv2)-1,-1,-1):
                if feathers.uv2[i]==(2.0,.5): feathers.uv2[i]=(.8,.5)
                elif feathers.uv2[i]==GLOSS: feathers.uv2[i]=(.8,1.0)
                else: break
            hand(naked,(s*.152,.066,.290),(-s*.35,1,-.25),(s*.3,.2,1),{"wing2_"+nm:1.0},1.15,-.5 if s>0 else .5)
    if stage==3:   # 胸口的羽毛裡伸出手指
        for u,ln,sd in ((math.pi-.42,1.0,1),(math.pi+.5,.85,-1)):
            c=D.surf(D.FEATHERED,4.75,u);n=D.surf_normal(D.FEATHERED,4.75,u);k=len(feathers.uv2)
            hand(feathers,c+n*.006,n*.55+np.array((0,.1,-.8)),(sd,0,0),body,1.25,-.7*sd)
            for i in range(k,len(feathers.uv2)):feathers.uv2[i]=(.7,feathers.uv2[i][1])
    if stage==4:
        glasses(common)
        for i in range(30):
            a=(i/29-.5)*4.5+rng.uniform(-.08,.08);t=rng.uniform(10.3,11.2)
            hair(common,D.surf(D.FEATHERED,t,a),(math.sin(a)*1.3,-math.cos(a),.5),rng.uniform(.27,.4),head,rng,.8,rng.uniform(.0035,.0062),(math.sin(a)*.012,-math.cos(a)*.012))
        # 羽毛之間睜開的眼睛
        for t,u,r in ((4.7,math.pi-.7,.026),(4.0,math.pi+.35,.031),(5.3,math.pi+.95,.022),(4.6,math.pi-1.35,.02),(3.4,math.pi-.5,.02)):
            c=D.surf(D.FEATHERED,t,u);n=D.surf_normal(D.FEATHERED,t,u);k=len(feathers.uv2)
            human_eye(feathers,c+n*.017,n,r,body,lid=.68,look=(rng.uniform(-.15,.15),.12))
            for i in range(k,len(feathers.uv2)):feathers.uv2[i]=(.7,feathers.uv2[i][1])
        # 拔光：肚子上是外婆的臉
        for s in (-1,1):
            c,n=nk(5.74,math.pi-s*.52,.000);human_eye(naked,c,n,.029,body,lid=.55,look=(0,.02))
            D.tube(naked,[nk(6.02-.05*abs(i-2),math.pi-s*(.2+.2*i),.003)[0] for i in range(5)],[.003,.005,.0055,.004,.002],6,lambda k:fx(HAIR),lambda k:body,BK,2)
            for j in range(2):
                D.tube(naked,[nk(5.5-.10*j-.01*i*i,math.pi-s*(.34+.13*i),.0003)[0] for i in range(5)],[.001,.0028,.0032,.0026,.001],6,lambda k:fx(srgb(.86,.5,.44)),lambda k:body,SK,2)
            D.tube(naked,[nk(5.42-.13*i,math.pi-s*(.20+.10*i),.0005)[0] for i in range(5)],[.0015,.004,.0045,.004,.0015],6,lambda k:fx(srgb(.86,.5,.44)),lambda k:body,SK,2)
        c,n=nk(5.62,math.pi,.003);D.ellipsoid(naked,c,(.013,.014,.026),12,9,fx(srgb(.95,.58,.5)),body,SK)
        c,n=nk(5.40,math.pi,.009);D.ellipsoid(naked,c,(.0195,.017,.0155),12,9,fx(srgb(.95,.52,.46)),body,SK)
        mouth(naked,4.92,1.25,.26,rng,8)

def deform(stage,parts):
    st={0:0,1:0,2:0,3:.0,4:.13}[stage]; sw={0:0,1:0,2:.03,3:.13,4:.10}[stage]
    def f(v):
        x,y,z=v
        k=float(D.smooth(.36,.47,z)) if y>-.05 else 0.0
        b=float(D.smooth(.15,.24,z)*D.smooth(.46,.36,z))
        x*=1+sw*b; y=y+(y*sw*.8*b)
        return (x,y+st*.25*k,z+st*k)
    if st or sw:
        for p in parts:p.v=[f(v) for v in p.v]
        D.BONES.update({n:(a,f(h),f(t)) if n[:5] not in('thigh','shin_','foot_','toes_') else (a,h,t) for n,(a,h,t) in D.BONES.items()})

def build(stage,out):
    D.STARE={1:.0165,2:.0165,3:.011,4:.009}[stage]
    bpy.ops.wm.read_factory_settings(use_empty=True);bpy.context.scene.render.fps=D.FPS
    rng=random.Random(11);F,C,N=D.Part(),D.Part(),D.Part()
    D.build_feathers(F,rng);D.build_common(C);D.build_naked(N,rng)
    extra(stage,F,C,N)
    grey={1:.06,2:.14,3:.26,4:.38}[stage]      # 皮膚越來越灰
    for p in (F,C,N):
        for i,c in enumerate(p.c):
            if c[3]<.5 and p.uv2[i][1]<.9:
                l=.3*c[0]+.59*c[1]+.11*c[2];q=(l*.95,l*.9,l*1.0);p.c[i]=(*mix(c[:3],q,grey*.8),0.0)
    deform(stage,(F,C,N))
    D.bake_ao([F,C],"feathers",.5);D.bake_ao([N,C],"naked",.55);D.bake_ao([C,N],"common",.35)
    arm=D.make_armature();mat=D.material()
    obs={n:D.to_object(p,n,arm,mat) for n,p in (("Feathers",F),("Common",C),("Naked",N))}
    D.make_anims(arm)
    if out!="-":
        D.export(out)
    return arm,obs


if __name__=="__main__":
    argv=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else sys.argv[1:]
    arm,obs=build(int(argv[0]),argv[1])
    if "--preview" in argv:
        import dread_chicken_preview
        dread_chicken_preview.run(D,arm,obs,argv[argv.index("--preview")+1:])
