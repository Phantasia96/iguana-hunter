/* 綠鬣蜥獵人 3D */
(()=>{
'use strict';
const T=THREE;
const $=s=>document.querySelector(s);
const rnd=(a,b)=>a+Math.random()*(b-a);
const clamp=(v,a,b)=>Math.max(a,Math.min(b,v));

/* ================= 數字格式 ================= */
const UN=['','萬','億','兆','京','垓','秭','穰','溝','澗','正','載'];
function fmt(n){
  if(!isFinite(n))return '∞';
  if(n<1e4)return n<100&&n%1?n.toFixed(1):Math.floor(n).toLocaleString('zh-TW');
  const i=Math.min(Math.floor(Math.log10(n)/4),UN.length-1),v=n/10**(4*i);
  return (v<10?v.toFixed(2):v<100?v.toFixed(1):Math.floor(v))+UN[i];
}

/* ================= 遊戲資料 ================= */
const HUNTERS=[
  {id:'vol',n:'社區志工',d:'拿著捕網在河堤巡邏的熱心鄰居',c:15,r:.1,cap:6,cd:4.5},
  {id:'pro',n:'獵蜥達人',d:'跑得快、徒手抓蜥的在地高手',c:100,r:1,cap:5,cd:2.6},
  {id:'dog',n:'捕蜥犬',d:'嗅覺靈敏，撲向草叢裡的綠鬣蜥',c:1100,r:8,cap:5,cd:2},
  {id:'night',n:'夜間巡邏隊',d:'戴著頭燈，照到就抓',c:12000,r:47,cap:5,cd:2.8},
  {id:'drone',n:'熱感應無人機',d:'從空中鎖定，連水裡的也逃不掉',c:130000,r:260,cap:4,cd:2.4},
  {id:'fence',n:'河道圍網',d:'沿河岸架設，上岸的綠鬣蜥會被攔下',c:1.4e6,r:1400,cap:6,cd:3},
  {id:'lab',n:'生態研究站',d:'定期發出掃描波，一次抓好幾隻',c:2e7,r:7800,cap:1,cd:4},
  {id:'agency',n:'國家捕蜥署',d:'捕蜥卡車繞場巡邏，路過就收',c:3.3e8,r:44000,cap:3,cd:1.2}
];
const UPG=[
  {id:'net',n:'強化捕網',d:'手動捕獲賞金 ×2',c:50,e:[['clk',2]]},
  {id:'bait',n:'香蕉誘餌',d:'綠鬣蜥出現速度 +60%',c:200,e:[['spawn',1.6]]},
  {id:'vest',n:'志工反光背心',d:'社區志工效率 ×3',c:300,e:[['h',3,'vol']],q:()=>hn('vol')>=5},
  {id:'noose',n:'長柄套索',d:'手動捕獲賞金 ×3',c:1500,e:[['clk',3]]},
  {id:'glove',n:'防咬手套',d:'獵蜥達人效率 ×3',c:2000,e:[['h',3,'pro']],q:()=>hn('pro')>=5},
  {id:'scope',n:'雙筒望遠鏡',d:'場上綠鬣蜥上限 +3，金色綠鬣蜥出現率 ×2',c:6000,e:[['max',3],['gold',2]]},
  {id:'whistle',n:'訓犬哨',d:'捕蜥犬效率 ×3',c:15000,e:[['h',3,'dog']],q:()=>hn('dog')>=5},
  {id:'camp',n:'獵人訓練營',d:'所有獵人效率 ×2',c:40000,e:[['hunt',2]]},
  {id:'papaya',n:'木瓜陷阱',d:'綠鬣蜥出現速度 +60%',c:80000,e:[['spawn',1.6]]},
  {id:'lamp',n:'強光頭燈',d:'夜間巡邏隊效率 ×3',c:150000,e:[['h',3,'night']],q:()=>hn('night')>=5},
  {id:'sub',n:'政府加碼補助',d:'所有賞金 ×2',c:500000,e:[['all',2]]},
  {id:'trap',n:'智慧陷阱',d:'每次手動捕獲額外獲得每秒收入的 5%',c:1e6,e:[['trap',1]]},
  {id:'battery',n:'長效電池',d:'熱感應無人機效率 ×3',c:2e6,e:[['h',3,'drone']],q:()=>hn('drone')>=5},
  {id:'thermal',n:'熱成像系統',d:'所有獵人效率 ×2',c:1e7,e:[['hunt',2]]},
  {id:'mesh',n:'加密網目',d:'河道圍網效率 ×3',c:2e7,e:[['h',3,'fence']],q:()=>hn('fence')>=5},
  {id:'pole',n:'碳纖維捕蜥竿',d:'手動捕獲賞金 ×5',c:5e7,e:[['clk',5]]},
  {id:'dna',n:'環境 DNA 檢測',d:'生態研究站效率 ×3',c:3e8,e:[['h',3,'lab']],q:()=>hn('lab')>=5},
  {id:'gov',n:'跨部會合作',d:'所有賞金 ×3',c:1e9,e:[['all',3]]},
  {id:'law',n:'防治專法',d:'國家捕蜥署效率 ×3',c:5e9,e:[['h',3,'agency']],q:()=>hn('agency')>=5},
  {id:'ai',n:'AI 熱點預測',d:'所有獵人效率 ×3',c:5e10,e:[['hunt',3]]},
  {id:'radar',n:'金色雷達',d:'金色綠鬣蜥出現率 ×3',c:1e11,e:[['gold',3]]},
  {id:'world',n:'國際防治聯盟',d:'所有賞金 ×5',c:1e12,e:[['all',5]]}
];
const AREAS=[
  {n:'屏東河堤',b:1,c:0,pop:3000,d:'river',sky:0x8fd0ee,grass:0x7cbb48,grass2:0x5f9c38,water:0x3d93b8,leaf:0x3f8f45,dirt:0x7a5634},
  {n:'高雄都會公園',b:6,c:5000,pop:2e5,d:'park',sky:0x9cd6ef,grass:0x86c552,grass2:0x6aa83f,water:0x4aa2c0,leaf:0x2f7d45,dirt:0x7a5634},
  {n:'南部果園',b:40,c:500000,pop:5e6,d:'orchard',sky:0xf4c27a,grass:0x9fbf4c,grass2:0x7ea53a,water:0x5b9b9c,leaf:0x3c7e36,dirt:0x86603a},
  {n:'紅樹林濕地',b:300,c:5e7,pop:3e8,d:'mangrove',sky:0xa9d2c8,grass:0x6f924b,grass2:0x56763a,water:0x4f8b79,leaf:0x24603a,dirt:0x5e4a33},
  {n:'熱帶離島',b:2500,c:8e9,pop:3e10,d:'island',sky:0x56c3ef,grass:0xead39a,grass2:0xd5b977,water:0x1fa8cf,leaf:0x2b9a5a,dirt:0xc9a568}
];
const TYPES=[
  {n:'幼蜥',m:1,hp:1,s:.3,c:0x7fd645,c2:0x4f9a2e,dw:0xa8e57a,w:1},
  {n:'成蜥',m:4,hp:1,s:.4,c:0x5aa83c,c2:0x2f6b28,dw:0xcfe29a,w:.45},
  {n:'橘色雄蜥',m:12,hp:2,s:.46,c:0xe38b33,c2:0x9c4f17,dw:0xffc06a,w:.12},
  {n:'巨蜥',m:25,hp:4,s:.62,c:0x3f7d35,c2:0x244a20,dw:0xb9cf80,w:.07}
];
const GOLD={n:'金色綠鬣蜥',m:1,hp:1,s:.42,c:0xf3c534,c2:0xb07f0c,dw:0xffe78a};
const ACH=[
  {n:'第一隻',d:'捕獲 1 隻綠鬣蜥',t:()=>S.caught>=1},
  {n:'河堤新手',d:'手動捕獲 100 隻',t:()=>S.clicks>=100},
  {n:'手速驚人',d:'手動捕獲 1,000 隻',t:()=>S.clicks>=1000},
  {n:'金光閃閃',d:'抓到金色綠鬣蜥',t:()=>S.gold>=1},
  {n:'巨獸剋星',d:'抓到 10 隻巨蜥',t:()=>S.giant>=10},
  {n:'團隊作戰',d:'同時擁有 50 名獵人',t:()=>HUNTERS.reduce((a,h)=>a+hn(h.id),0)>=50},
  {n:'自動化',d:'獵人每秒捕獲 100 隻',t:()=>M.cps>=100},
  {n:'萬元獵人',d:'累積賺得 1 萬賞金',t:()=>S.tot>=1e4},
  {n:'億萬賞金',d:'累積賺得 1 億賞金',t:()=>S.tot>=1e8},
  {n:'跨區作業',d:'抵達紅樹林濕地',t:()=>S.area>=3},
  {n:'環島任務',d:'抵達熱帶離島',t:()=>S.area>=4},
  {n:'全劇終',d:'把所有地區的綠鬣蜥都移除',t:()=>S.done>=1},
  {n:'十萬大軍',d:'總共捕獲 10 萬隻',t:()=>S.caught>=1e5},
  {n:'清河大業',d:'總共捕獲 1 億隻',t:()=>S.caught>=1e8},
  {n:'綠鬣蜥博士',d:'收集全部的綠鬣蜥小知識',t:()=>Object.keys(S.tips||{}).length>=TIPS.length}
];

/* ================= 存檔 ================= */
const KEY='iguanaHunter3d.v1',OLD='iguanaHunter.v1';
const fresh=()=>({m:0,tot:0,run:0,caught:0,clicks:0,gold:0,giant:0,h:{},up:{},area:0,eco:0,resets:0,ach:{},t:Date.now(),opt:{snd:1,shd:1},pop:3000,story:{},log:[],tips:{},done:0,play:0,endless:0});
let S=fresh();
try{const raw=localStorage.getItem(KEY)||localStorage.getItem(OLD);if(raw){const o=JSON.parse(raw);S=Object.assign(fresh(),o);S.opt=Object.assign({snd:1,shd:1},S.opt);if(!('pop' in o))S.pop=AREAS[S.area].pop}}catch(e){}
const save=()=>{S.t=Date.now();try{localStorage.setItem(KEY,JSON.stringify(S))}catch(e){}};
const hn=id=>S.h[id]||0;

let M={};
function calc(){
  const m={clk:1,hunt:1,all:1,spawn:1,gold:1,max:0,trap:0,h:{}};
  for(const u of UPG)if(S.up[u.id])for(const [k,v,h] of u.e){
    if(k==='h')m.h[h]=(m.h[h]||1)*v;else if(k==='max')m.max+=v;else if(k==='trap')m.trap=1;else m[k]*=v;
  }
  m.bounty=AREAS[S.area].b*m.all*(1+.1*S.eco)*(1+.02*Object.keys(S.ach).length);
  m.typeCps={};let cps=0;
  for(const h of HUNTERS){const c=hn(h.id)*h.r*(m.h[h.id]||1)*m.hunt;m.typeCps[h.id]=c;cps+=c}
  m.cps=cps;m.mps=cps*m.bounty;
  m.click=m.bounty*m.clk+(m.trap?m.mps*.05:0);
  M=m;
}
const hRate=h=>h.r*(M.h[h.id]||1)*M.hunt;
const costN=(h,n)=>h.c*1.15**hn(h.id)*(1.15**n-1)/.15;
const maxN=h=>Math.max(0,Math.floor(Math.log(S.m*.15/(h.c*1.15**hn(h.id))+1)/Math.log(1.15)));
function earn(v){S.m+=v;S.tot+=v;S.run+=v}

function toast(t){const d=document.createElement('div');d.textContent=t;$('#toast').appendChild(d);setTimeout(()=>d.remove(),3800)}

/* ================= 音效 ================= */
let AC=null;
function ac(){if(!AC){try{AC=new (window.AudioContext||window.webkitAudioContext)()}catch(e){}}if(AC&&AC.state==='suspended')AC.resume();return AC}
function tone(f1,f2,dur,type,vol,delay){
  if(!S.opt.snd)return;const a=AC;if(!a)return;
  const t=a.currentTime+(delay||0),o=a.createOscillator(),g=a.createGain();
  o.type=type||'sine';o.frequency.setValueAtTime(f1,t);o.frequency.exponentialRampToValueAtTime(f2,t+dur);
  g.gain.setValueAtTime(vol||.12,t);g.gain.exponentialRampToValueAtTime(.001,t+dur);
  o.connect(g);g.connect(a.destination);o.start(t);o.stop(t+dur+.02);
}
let lastUnitSnd=0;
const sfx={
  catch:()=>{tone(420,900,.13,'triangle',.18);tone(900,1300,.08,'sine',.06,.06)},
  hit:()=>tone(240,150,.09,'square',.06),
  buy:()=>{tone(660,660,.06,'square',.06);tone(990,990,.1,'square',.06,.06)},
  gold:()=>[523,659,784,1047].forEach((f,i)=>tone(f,f*1.01,.18,'triangle',.12,i*.07)),
  unit:()=>{const n=performance.now();if(n-lastUnitSnd<180)return;lastUnitSnd=n;tone(700,1000,.06,'sine',.035)},
  area:()=>[392,523,659,784].forEach((f,i)=>tone(f,f,.25,'triangle',.1,i*.1))
};

/* ================= 渲染器與場景 ================= */
const cv=$('#cv');
const R=new T.WebGLRenderer({canvas:cv,antialias:true});
R.shadowMap.enabled=true;R.shadowMap.type=T.PCFSoftShadowMap;
const scene=new T.Scene();
const cam=new T.PerspectiveCamera(40,1,.1,400);
const hemi=new T.HemisphereLight(0xffffff,0x4a6a30,.75);scene.add(hemi);
const sun=new T.DirectionalLight(0xfff1d0,.9);
sun.position.set(14,26,16);sun.castShadow=true;
sun.shadow.mapSize.set(2048,2048);
Object.assign(sun.shadow.camera,{left:-24,right:24,top:24,bottom:-24,near:1,far:80});
sun.shadow.bias=-.0008;
scene.add(sun);

function applyQuality(){
  R.setPixelRatio(S.opt.shd?Math.min(devicePixelRatio||1,2):1);
  sun.castShadow=!!S.opt.shd;
  resize();
}
function resize(){
  const w=innerWidth,h=innerHeight;R.setSize(w,h,false);cam.aspect=w/h;
  if(w>760)cam.setViewOffset(w,h,190,0,w,h);else cam.setViewOffset(w,h,0,h*.2,w,h);
  cam.updateProjectionMatrix();
}
addEventListener('resize',resize);

/* 共用幾何與材質 */
const SPH=new T.SphereGeometry(1,10,7),SPHL=new T.SphereGeometry(1,7,5),BOX=new T.BoxGeometry(1,1,1),
  CYL=new T.CylinderGeometry(1,1,1,8),CONE=new T.ConeGeometry(1,1,7),ICO=new T.IcosahedronGeometry(1,0),DOD=new T.DodecahedronGeometry(1,0);
const matC={};
const mat=(c,o)=>{const k=c+'|'+JSON.stringify(o||{});return matC[k]||(matC[k]=new T.MeshStandardMaterial(Object.assign({color:c,flatShading:true,roughness:.85,metalness:0},o||{})))};
const mesh=(geo,m,sh)=>{const x=new T.Mesh(geo,m);x.castShadow=sh!==false;x.receiveShadow=true;return x};
const box=(w,h,d,m)=>{const x=mesh(BOX,m);x.scale.set(w,h,d);return x};
const sph=(r,m,lo)=>{const x=mesh(lo?SPHL:SPH,m);x.scale.setScalar(r);return x};
const cyl=(r,h,m)=>{const x=mesh(CYL,m);x.scale.set(r,h,r);return x};
const BLACK=mat(0x1b1b1b),WHITE=mat(0xffffff),SKIN=mat(0xf0c39a);
const HIDE=new T.MeshBasicMaterial({visible:false});
const GLOW=(c,o)=>new T.MeshBasicMaterial({color:c,transparent:true,opacity:o,depthWrite:false,blending:T.AdditiveBlending});
const NETM=new T.MeshBasicMaterial({color:0xffffff,wireframe:true,transparent:true,opacity:.85});

/* ================= 場景地形 ================= */
const BX=16,LAND0=-5,LAND1=12,RIV0=-9,BACK0=-12;
const world=new T.Group();scene.add(world);
let water=null,decor=null,waterGeo=null;
function sideMats(top,side){return [side,side,top,side,side,side]}
function buildWorld(){
  world.clear();
  const A=AREAS[S.area],isl=A.d==='island',mang=A.d==='mangrove';
  scene.background=new T.Color(A.sky);
  scene.fog=new T.Fog(A.sky,60,130);
  const top=mat(A.grass),dirt=mat(A.dirt),dirt2=mat(0x5a3d22);
  const land=new T.Mesh(BOX,sideMats(top,dirt));land.scale.set(BX*2,3,LAND1-LAND0);land.position.set(0,-1.5,(LAND0+LAND1)/2);land.receiveShadow=true;world.add(land);
  const back=new T.Mesh(BOX,sideMats(mat(A.grass2),dirt));back.scale.set(BX*2,3.6,RIV0-BACK0);back.position.set(0,-1.2,(BACK0+RIV0)/2);back.receiveShadow=true;world.add(back);
  const bed=new T.Mesh(BOX,sideMats(mat(0x8a7a55),dirt2));bed.scale.set(BX*2,2.2,LAND0-RIV0);bed.position.set(0,-2.3+.0,(RIV0+LAND0)/2);world.add(bed);
  waterGeo=new T.PlaneGeometry(BX*2,LAND0-RIV0,32,4);waterGeo.rotateX(-Math.PI/2);
  water=new T.Mesh(waterGeo,new T.MeshStandardMaterial({color:A.water,transparent:true,opacity:.86,roughness:.3,metalness:.1,flatShading:true}));
  water.position.set(0,-.35,(RIV0+LAND0)/2);water.receiveShadow=true;world.add(water);
  const wside=box(BX*2,1.85,.05,new T.MeshStandardMaterial({color:A.water,transparent:true,opacity:.7}));wside.position.set(0,-1.28,LAND0);wside.castShadow=false;
  /* 陸地邊上的水邊看得到，不需要另外的側面 */
  decor=new T.Group();world.add(decor);
  const rnd2=seed();
  const tree=(x,z,s,leaf)=>{
    const g=new T.Group();g.position.set(x,0,z);g.scale.setScalar(s);
    const tr=cyl(.22,2,mat(0x7a5232));tr.position.y=1;g.add(tr);
    const lm=mat(leaf||A.leaf);
    [[0,2.6,0,1.2],[.55,2.2,.3,.85],[-.5,2.3,-.25,.9],[0,3.3,.1,.8]].forEach(([a,b,c,r])=>{const l=mesh(ICO,lm);l.scale.setScalar(r);l.position.set(a,b,c);l.rotation.set(rnd2()*3,rnd2()*3,0);g.add(l)});
    decor.add(g);return g;
  };
  const palm=(x,z,s)=>{
    const g=new T.Group();g.position.set(x,0,z);g.scale.setScalar(s);
    let px=0,py=0;for(let i=0;i<6;i++){const seg=cyl(.2-i*.015,.75,mat(0x8f6c3c));seg.position.set(px,py+.37,0);seg.rotation.z=-.08*i;g.add(seg);px+=.06*i;py+=.72}
    const lm=mat(0x2f9a4f,{side:T.DoubleSide});
    for(let a=0;a<7;a++){const f=new T.Group();f.position.set(px,py,0);f.rotation.y=a*.9;const leaf=box(2.2,.06,.5,lm);leaf.position.x=1;leaf.rotation.z=-.35;f.add(leaf);g.add(f)}
    for(let i=0;i<3;i++){const c=sph(.18,mat(0x7a5a2a));c.position.set(px+Math.cos(i*2)*.25,py-.2,Math.sin(i*2)*.25);g.add(c)}
    decor.add(g);
  };
  const rock=(x,z,s)=>{const r=mesh(DOD,mat(0x9a9a8f));r.scale.set(s,s*.6,s*.8);r.position.set(x,s*.2,z);r.rotation.y=rnd2()*3;decor.add(r)};
  // 河對岸的樹
  for(let i=0;i<11;i++){
    const x=-BX+1.5+i*(BX*2-3)/10+rnd2()*.8,z=BACK0+1.2+rnd2()*1.2;
    if(isl)palm(x,z,.9+rnd2()*.3);else tree(x,z,.9+rnd2()*.5);
  }
  // 陸地邊緣的樹
  const edge=[[-14.5,10.5],[14.5,10.8],[-14.8,4],[14.6,2],[-10,11],[9,11.2]];
  edge.forEach(([x,z],i)=>{if(isl)palm(x,z,1);else tree(x,z,.85+rnd2()*.4)});
  for(let i=0;i<8;i++)rock(rnd2()*28-14,rnd2()*15-3.5,.25+rnd2()*.35);
  // 草叢（InstancedMesh）
  const tuft=new T.InstancedMesh(CONE,mat(A.grass2),160);const dm=new T.Object3D();
  for(let i=0;i<160;i++){dm.position.set(rnd2()*31-15.5,.15,LAND0+.3+rnd2()*16.5);dm.scale.set(.06,.35+rnd2()*.25,.06);dm.rotation.set(rnd2()*.4-.2,0,rnd2()*.4-.2);dm.updateMatrix();tuft.setMatrixAt(i,dm.matrix)}
  tuft.castShadow=false;decor.add(tuft);
  if(A.d==='river'||A.d==='mangrove'){
    const reed=new T.InstancedMesh(CYL,mat(0x6b8f3a),60);
    for(let i=0;i<60;i++){dm.position.set(rnd2()*31-15.5,.3,LAND0+rnd2()*.8-.6);dm.scale.set(.03,1.1+rnd2()*.6,.03);dm.rotation.set(rnd2()*.3-.15,0,rnd2()*.3-.15);dm.updateMatrix();reed.setMatrixAt(i,dm.matrix)}
    decor.add(reed);
  }
  if(A.d==='park'){
    for(const [x,z] of [[-8,9],[6,9.5]]){const g=new T.Group();g.position.set(x,0,z);const wood=mat(0x8a5a32),iron=mat(0x3b3f45);
      const s=box(2.2,.12,.6,wood);s.position.y=.55;g.add(s);const b=box(2.2,.5,.1,wood);b.position.set(0,.85,-.3);g.add(b);
      [-1,1].forEach(k=>{const l=box(.1,.55,.5,iron);l.position.set(k,.27,0);g.add(l)});decor.add(g)}
    for(const [x,z] of [[-12,6],[0,10.5],[12,6]]){const p=cyl(.08,3.2,mat(0x3b3f45));p.position.set(x,1.6,z);decor.add(p);const l=sph(.25,mat(0xfff6c0,{emissive:0xfff0a0,emissiveIntensity:.6}));l.position.set(x,3.3,z);decor.add(l)}
    const path=box(30,.04,1.6,mat(0xd8c8a0));path.position.set(0,.02,7.5);path.castShadow=false;decor.add(path);
  }
  if(A.d==='orchard'){
    for(let r=0;r<2;r++)for(let i=0;i<5;i++){const t=tree(-12+i*6,1.5+r*6.5,.7,0x4a8a3a);for(let k=0;k<5;k++){const f=sph(.18,mat(0xf39a2c),1);f.position.set(rnd2()*1.6-.8,2+rnd2()*1.2,rnd2()*1.6-.8);t.add(f)}}
  }
  if(A.d==='mangrove'){
    const rootM=mat(0x5a4630);
    for(let i=0;i<9;i++){const x=-14+i*3.5;const g=new T.Group();g.position.set(x,0,LAND0-.4);
      for(let j=0;j<5;j++){const r=cyl(.06,1.6,rootM);r.position.set(Math.cos(j*1.3)*.5,.3,Math.sin(j*1.3)*.5);r.rotation.set(Math.sin(j*1.3)*.5,0,-Math.cos(j*1.3)*.5);g.add(r)}
      const c=mesh(ICO,mat(0x2a6a3a));c.scale.set(1.3,.8,1.3);c.position.y=1.6;g.add(c);decor.add(g)}
  }
  if(isl){
    const sea=new T.Mesh(new T.PlaneGeometry(400,400),new T.MeshStandardMaterial({color:0x1fa8cf,roughness:.4}));
    sea.rotation.x=-Math.PI/2;sea.position.y=-1.2;sea.receiveShadow=true;world.add(sea);
  }else{
    const base=new T.Mesh(new T.CylinderGeometry(70,70,1,40),mat(0x6aa13f));base.position.y=-6;base.receiveShadow=true;world.add(base);
  }
}
function seed(){let s=12345+S.area*999;return()=>{s=(s*16807)%2147483647;return (s-1)/2147483646}}

/* ================= 綠鬣蜥 ================= */
const spineGeo=(()=>{const p=[];for(let i=0;i<10;i++){const x=-1.05+i*.27,h=i>1&&i<8?.3:.18;p.push(x-.1,0,0,x+.12,0,0,x+.02,h,0)}
  const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(p,3));g.computeVertexNormals();return g})();
const TAILN=7,TAILL=.55;
const tailGeos=[...Array(TAILN)].map((_,i)=>{const r0=.24*(1-i/TAILN)+.03,r1=.24*(1-(i+1)/TAILN)+.03;const g=new T.CylinderGeometry(r1,r0,TAILL,6);g.rotateZ(Math.PI/2);g.translate(-TAILL/2,0,0);return g});
const netGeo=new T.SphereGeometry(1.4,10,6,0,Math.PI*2,0,Math.PI/2);

let igs=[],hitboxes=[];
function makeIg(ty,gold){
  const P=gold?GOLD:ty;
  const ex=gold?{emissive:0x6a4a00,emissiveIntensity:.6,metalness:.3,roughness:.4}:undefined;
  const M1=mat(P.c,ex),M2=mat(P.c2,ex),MD=mat(P.dw);
  const g=new T.Group(),body=new T.Group();g.add(body);
  const b=sph(1,M1);b.scale.set(1.3,.48,.55);b.position.y=.5;body.add(b);
  const sp=mesh(spineGeo,mat(P.c2,{side:T.DoubleSide}));sp.position.set(.05,.88,0);body.add(sp);
  const head=new T.Group();head.position.set(1.35,.66,0);body.add(head);
  const hm=sph(1,M1);hm.scale.set(.55,.36,.38);head.add(hm);
  const sn=sph(1,M1);sn.scale.set(.32,.24,.27);sn.position.set(.42,-.05,0);head.add(sn);
  [-1,1].forEach(s=>{const e=sph(.075,BLACK,1);e.position.set(.2,.13,s*.27);head.add(e);
    const ch=sph(1,WHITE,1);ch.scale.set(.12,.12,.04);ch.position.set(-.08,-.08,s*.35);head.add(ch)});
  const dwl=sph(1,MD);dwl.scale.set(.3,.26,.05);dwl.position.set(.05,-.34,0);head.add(dwl);
  const legs=[[.68,.44],[.68,-.44],[-.6,.44],[-.6,-.44]].map(([x,z])=>{const p=new T.Group();p.position.set(x,.42,z);p.rotation.x=z>0?-.5:.5;
    const l=box(.13,.5,.13,M1);l.position.y=-.22;p.add(l);const f=box(.24,.06,.16,M2);f.position.set(.06,-.46,0);p.add(f);body.add(p);return p});
  const tail=[];let par=body;
  for(let i=0;i<TAILN;i++){const s=new T.Group();s.position.set(i?-TAILL:-1.18,i?0:.5,0);s.rotation.z=i?-.03:.22;
    s.add(mesh(tailGeos[i],i%2?M2:M1));par.add(s);tail.push(s);par=s}
  const hb=new T.Mesh(SPH,HIDE);hb.scale.set(2.1,.95,1.1);hb.position.set(.3,.55,0);g.add(hb);
  let spark=null;
  if(gold){spark=new T.Mesh(new T.OctahedronGeometry(.35,0),GLOW(0xfff3a0,.9));spark.position.set(.3,2.2,0);g.add(spark)}
  return {g,body,head,legs,tail,hb,spark};
}
function spawnIg(){
  const gold=Math.random()<.012*M.gold;
  let ty=TYPES[0];
  if(!gold){const tot=TYPES.reduce((a,t)=>a+t.w,0);let r=Math.random()*tot;for(const t of TYPES){if((r-=t.w)<0){ty=t;break}}}
  const P=makeIg(ty,gold),fromRiver=Math.random()<.65;
  const x=fromRiver?rnd(-14,14):(Math.random()<.5?-BX+.5:BX-.5),z=fromRiver?rnd(RIV0+.6,LAND0-1):rnd(LAND0+1,LAND1-1);
  const e=Object.assign(P,{ty,gold,x,z,hd:fromRiver?Math.PI/2:(x<0?0:Math.PI),sp:(gold?3.2:rnd(1,1.8))*(ty.s/.4)**.4,
    hp:gold?1:ty.hp,tx:rnd(-13,13),tz:rnd(LAND0+1.5,LAND1-1.5),pause:0,life:rnd(28,45),ph:rnd(0,6),cap:-1,held:false,tgt:null,bob:0,hit:0,dead:false});
  if(gold)e.life=12;
  e.g.scale.setScalar(gold?GOLD.s:ty.s);
  e.hb.userData.ig=e;hitboxes.push(e.hb);
  scene.add(e.g);igs.push(e);
  return e;
}
function removeIg(e){scene.remove(e.g);e.dead=true;const i=hitboxes.indexOf(e.hb);if(i>=0)hitboxes.splice(i,1)}
const groundY=z=>z<LAND0-.2?-.42:0;
function updIg(e,dt,t){
  if(e.cap>=0){
    e.cap+=dt;const k=e.cap;
    if(e.net){e.net.scale.setScalar(Math.min(1,k*5))}
    if(k>.35){e.g.position.y+=dt*6;e.g.scale.multiplyScalar(1-dt*2.2)}
    if(k>.8)removeIg(e);
    animIg(e,dt,t,3);return;
  }
  if(e.hit>0)e.hit-=dt;
  e.life-=dt;
  let moving=false;
  if(e.held){animIg(e,dt,t,2.5);e.g.position.set(e.x,groundY(e.z),e.z);return}
  if(e.life<=0){e.tx=e.x;e.tz=RIV0+1;if(e.z<LAND0-1.2){removeIg(e);if(e.tgt)e.tgt.tgtIg=null;return}}
  if(e.pause>0){e.pause-=dt}
  else{
    const dx=e.tx-e.x,dz=e.tz-e.z,d=Math.hypot(dx,dz);
    if(d<.4){e.pause=e.gold?0:rnd(.8,3);e.tx=rnd(-14,14);e.tz=rnd(LAND0+1,LAND1-1);if(e.gold&&Math.random()<.4)e.tz=RIV0+1}
    else{
      const want=Math.atan2(dz,dx);let dh=want-e.hd;dh=Math.atan2(Math.sin(dh),Math.cos(dh));
      e.hd+=clamp(dh,-dt*4,dt*4);
      const sp=e.sp*(e.z<LAND0?.7:1)*(Math.abs(dh)>1?.4:1);
      e.x+=Math.cos(e.hd)*sp*dt;e.z+=Math.sin(e.hd)*sp*dt;moving=true;
      e.x=clamp(e.x,-BX+.4,BX-.4);e.z=clamp(e.z,RIV0+.3,LAND1-.4);
    }
  }
  e.g.position.set(e.x+(e.hit>0?rnd(-.06,.06):0),groundY(e.z),e.z);
  e.g.rotation.y=-e.hd;
  animIg(e,dt,t,moving?1:0);
}
function animIg(e,dt,t,mode){
  e.ph+=dt*(mode===1?12:mode>=2?18:2);
  const w=mode===1||mode>=2?Math.sin(e.ph):0;
  e.legs[0].rotation.z=w*.6;e.legs[3].rotation.z=w*.6;e.legs[1].rotation.z=-w*.6;e.legs[2].rotation.z=-w*.6;
  const amp=mode===1?.22:mode>=2?.45:.08;
  e.tail.forEach((s,i)=>{s.rotation.y=Math.sin(e.ph*.5-i*.7)*amp});
  e.body.position.y=mode===1?Math.abs(Math.sin(e.ph))*.05:0;
  // 停下時的點頭
  e.head.rotation.z=mode===0&&Math.sin(t*.7+e.ph)>.6?Math.abs(Math.sin(t*10))*.25:0;
  if(e.spark){e.spark.rotation.y+=dt*3;e.spark.position.y=2.2+Math.sin(t*4)*.2}
}
function capture(e){
  if(e.cap>=0)return;
  e.cap=0;e.held=false;
  if(e.tgt){e.tgt.tgtIg=null;e.tgt=null}
  e.net=new T.Mesh(netGeo,NETM);e.net.position.y=.3;e.net.scale.setScalar(.01);e.g.add(e.net);
  const i=hitboxes.indexOf(e.hb);if(i>=0)hitboxes.splice(i,1);
}

/* ================= 飄字 ================= */
const fx=$('#fx');let floats=[];
function float(txt,pos,col,size){
  const d=document.createElement('div');d.textContent=txt;d.style.color=col||'#fff';d.style.fontSize=(size||20)+'px';fx.appendChild(d);
  floats.push({d,p:pos.clone(),t:0});
  if(floats.length>40){const f=floats.shift();f.d.remove()}
}
const vtmp=new T.Vector3();
function updFloats(dt){
  const w=innerWidth,h=innerHeight;
  floats=floats.filter(f=>{
    f.t+=dt;if(f.t>1.2){f.d.remove();return false}
    vtmp.copy(f.p);vtmp.y+=f.t*1.2;vtmp.project(cam);
    f.d.style.left=((vtmp.x+1)/2*w)+'px';f.d.style.top=((1-vtmp.y)/2*h)+'px';f.d.style.opacity=1-f.t/1.2;
    return true;
  });
}

/* ================= 獵人單位 ================= */
function person(o){
  const g=new T.Group(),P={g};
  const pants=mat(o.pants),shirt=mat(o.shirt);
  P.legs=[-1,1].map(s=>{const p=new T.Group();p.position.set(0,.9,s*.14);const m=box(.22,.9,.22,pants);m.position.y=-.45;p.add(m);const sh=box(.3,.12,.24,BLACK);sh.position.set(.05,-.88,0);p.add(sh);g.add(p);return p});
  P.torso=new T.Group();P.torso.position.y=.9;g.add(P.torso);
  const t=box(.34,.8,.56,shirt);t.position.y=.42;P.torso.add(t);
  if(o.vest){const v=box(.38,.6,.6,mat(o.vest));v.position.y=.48;P.torso.add(v);const st=box(.39,.08,.61,mat(0xf2f2f2,{emissive:0x555555}));st.position.y=.42;P.torso.add(st)}
  const h=sph(.24,SKIN);h.position.y=1.08;P.torso.add(h);
  [-1,1].forEach(s=>{const e=sph(.035,BLACK,1);e.position.set(.21,1.12,s*.09);P.torso.add(e)});
  if(o.hat==='cap'){const c=cyl(.26,.14,mat(o.hatC));c.position.y=1.24;P.torso.add(c);const br=box(.3,.04,.36,mat(o.hatC));br.position.set(.24,1.19,0);P.torso.add(br)}
  if(o.hat==='brim'){const br=cyl(.5,.04,mat(o.hatC));br.position.y=1.24;P.torso.add(br);const c=cyl(.25,.24,mat(o.hatC));c.position.y=1.36;P.torso.add(c)}
  if(o.hat==='helmet'){const c=sph(.28,mat(o.hatC));c.scale.y=.2;c.position.y=1.2;P.torso.add(c)}
  P.arms=[-1,1].map(s=>{const p=new T.Group();p.position.set(0,.74,s*.37);const m=box(.16,.66,.16,shirt);m.position.y=-.3;p.add(m);const hd=sph(.09,SKIN,1);hd.position.y=-.66;p.add(hd);P.torso.add(p);return p});
  if(o.net){
    const a=P.arms[1],pole=cyl(.035,1.5,mat(0x8a6a3a));pole.position.y=-1.35;a.add(pole);
    const ring=new T.Mesh(new T.TorusGeometry(.32,.03,5,12),mat(0xdddddd));ring.position.y=-2.12;ring.rotation.x=Math.PI/2;a.add(ring);
    const bag=new T.Mesh(CONE,NETM);bag.scale.set(.32,.5,.32);bag.position.set(0,-2.12,-.25);bag.rotation.x=-Math.PI/2;a.add(bag);
    P.netArm=a;
  }
  if(o.lamp){
    const l=sph(.07,mat(0xffffcc,{emissive:0xffffaa,emissiveIntensity:1}),1);l.position.set(.24,1.2,0);P.torso.add(l);
    const beam=new T.Mesh(new T.ConeGeometry(.9,4,12,1,true),GLOW(0xfff2a0,.18));beam.geometry.translate(0,-2,0);beam.rotation.z=Math.PI/2+.45;beam.position.set(.26,1.2,0);P.torso.add(beam);P.beam=beam;
  }
  return P;
}
function dog(){
  const g=new T.Group(),P={g},fur=mat(0x9a6a3a),dark=mat(0x5a3a1e);
  P.torso=new T.Group();g.add(P.torso);
  const b=box(1,.42,.38,fur);b.position.y=.62;P.torso.add(b);
  const h=box(.38,.34,.32,fur);h.position.set(.62,.88,0);P.torso.add(h);
  const sn=box(.24,.16,.2,dark);sn.position.set(.86,.82,0);P.torso.add(sn);
  [-1,1].forEach(s=>{const e=box(.08,.2,.1,dark);e.position.set(.55,1.08,s*.12);P.torso.add(e);const ey=sph(.035,BLACK,1);ey.position.set(.81,.94,s*.09);P.torso.add(ey)});
  const tl=box(.08,.08,.45,fur);tl.position.set(-.55,.82,0);tl.rotation.y=Math.PI/2;tl.rotation.x=.6;P.torso.add(tl);P.tl=tl;
  const col=box(.1,.38,.4,mat(0xd23c3c));col.position.set(.42,.78,0);P.torso.add(col);
  P.legs=[[.36,.13],[.36,-.13],[-.36,.13],[-.36,-.13]].map(([x,z])=>{const p=new T.Group();p.position.set(x,.48,z);const l=box(.12,.46,.12,fur);l.position.y=-.23;p.add(l);g.add(p);return p});
  return P;
}
function drone(){
  const g=new T.Group(),P={g},dk=mat(0x2c3035),wh=mat(0xe8e8e8);
  const b=box(.7,.2,.7,wh);g.add(b);const cam_=sph(.14,dk,1);cam_.position.set(.25,-.15,0);g.add(cam_);
  P.rot=[];
  [[1,1],[1,-1],[-1,1],[-1,-1]].forEach(([x,z])=>{const a=box(.9,.06,.08,dk);a.position.set(x*.4,0,z*.4);a.rotation.y=Math.atan2(z,x)*-1;g.add(a);
    const r=box(.75,.02,.08,mat(0x99a0a8));r.position.set(x*.72,.1,z*.72);g.add(r);P.rot.push(r);
    const led=sph(.05,GLOW(x>0?0x55ff77:0xff4444,1),1);led.position.set(x*.72,-.05,z*.72);g.add(led)});
  const beam=new T.Mesh(new T.ConeGeometry(.8,3,12,1,true),GLOW(0xff6b4a,.25));beam.position.y=-1.5;beam.visible=false;g.add(beam);P.beam=beam;
  return P;
}
function fence(){
  const g=new T.Group(),P={g},post=mat(0x6b4a2e);
  [-1.5,0,1.5].forEach(x=>{const p=cyl(.07,1.4,post);p.position.set(x,.7,0);g.add(p)});
  const pts=[];for(let i=0;i<=12;i++){pts.push(-1.5+i*.25,.1,0,-1.5+i*.25,1.3,0)}for(let j=0;j<=5;j++){pts.push(-1.5,.1+j*.24,0,1.5,.1+j*.24,0)}
  const lg=new T.BufferGeometry();lg.setAttribute('position',new T.Float32BufferAttribute(pts,3));
  P.net=new T.LineSegments(lg,new T.LineBasicMaterial({color:0xffffff,transparent:true,opacity:.7}));g.add(P.net);
  return P;
}
function lab(){
  const g=new T.Group(),P={g};
  const b=box(3,1.8,2.2,mat(0xf1f1ea));b.position.y=.9;g.add(b);
  const rf=box(3.3,.25,2.5,mat(0x2f8f7f));rf.position.y=1.9;g.add(rf);
  const win=box(.05,.5,1.6,mat(0x7fd3ff,{emissive:0x2a6a8a}));win.position.set(1.52,1.1,0);g.add(win);
  const door=box(.05,1,.6,mat(0x4a5a6a));door.position.set(1.52,.5,-.7);g.add(door);
  const an=cyl(.05,1.4,mat(0x999999));an.position.set(-.8,2.7,.5);g.add(an);
  P.dish=new T.Group();P.dish.position.set(-.8,3.4,.5);g.add(P.dish);
  const d=new T.Mesh(new T.SphereGeometry(.5,10,5,0,Math.PI*2,0,Math.PI/2.5),mat(0xdddddd,{side:T.DoubleSide}));d.rotation.z=Math.PI/2+.5;P.dish.add(d);
  const sign=box(.05,.45,1.4,mat(0x2f6b28));sign.position.set(1.53,1.65,0);g.add(sign);
  P.ring=new T.Mesh(new T.RingGeometry(.9,1,40),GLOW(0x7fffd0,.6));P.ring.rotation.x=-Math.PI/2;P.ring.position.y=.15;P.ring.visible=false;scene.add(P.ring);
  return P;
}
function truck(){
  const g=new T.Group(),P={g},wh=mat(0xf4f4f0),gr=mat(0x2f8a3f),dk=mat(0x222222);
  const cab=box(1.2,1.1,1.5,wh);cab.position.set(1.1,.95,0);g.add(cab);
  const win=box(.05,.45,1.3,mat(0x7fc8e8));win.position.set(1.71,1.15,0);g.add(win);
  const bed=box(2.2,.9,1.6,gr);bed.position.set(-.6,.85,0);g.add(bed);
  const cage=box(2,.8,1.5,NETM);cage.position.set(-.6,1.7,0);g.add(cage);
  P.lights=[sph(.12,GLOW(0xff3030,1),1),sph(.12,GLOW(0x3060ff,1),1)];P.lights[0].position.set(1.1,1.6,.35);P.lights[1].position.set(1.1,1.6,-.35);P.lights.forEach(l=>g.add(l));
  P.wheels=[[1.1,.8],[1.1,-.8],[-1,.8],[-1,-.8]].map(([x,z])=>{const w=new T.Mesh(CYL,dk);w.scale.set(.38,.25,.38);w.rotation.x=Math.PI/2;w.position.set(x,.38,z);w.castShadow=true;g.add(w);return w});
  return P;
}
const MAKERS={
  vol:()=>Object.assign(person({shirt:0x3f7fbf,pants:0x3a3f55,vest:0xff8a2b,hat:'cap',hatC:0x2f8a3f,net:1}),{speed:2.2,reach:1.9}),
  pro:()=>Object.assign(person({shirt:0xc9b27a,pants:0x6a5a3a,hat:'brim',hatC:0x8a6a3a}),{speed:3.6,reach:1.1}),
  dog:()=>Object.assign(dog(),{speed:4.6,reach:1}),
  night:()=>Object.assign(person({shirt:0x26355a,pants:0x1e2840,hat:'helmet',hatC:0x1e2840,lamp:1,net:1}),{speed:2.8,reach:1.9}),
  drone:()=>Object.assign(drone(),{speed:5,reach:.8,fly:1}),
  fence:()=>Object.assign(fence(),{static:1}),
  lab:()=>Object.assign(lab(),{static:1}),
  agency:()=>Object.assign(truck(),{speed:4,drive:1})
};
const FENCE_X=[-12,-4,4,12,-8,8],LAB_POS=[-12.5,9];
let units=[],lastCatch={};
function syncUnits(){
  for(const h of HUNTERS){
    const want=Math.min(hn(h.id),h.cap),have=units.filter(u=>u.type===h.id);
    for(let i=have.length;i<want;i++){
      const u=MAKERS[h.id]();u.type=h.id;u.idx=i;u.cd=rnd(.5,2);u.state='idle';u.tgtIg=null;u.t=0;u.ph=rnd(0,6);u.y=0;
      if(h.id==='fence'){u.x=FENCE_X[i];u.z=LAND0+.25;u.hd=0}
      else if(h.id==='lab'){u.x=LAB_POS[0];u.z=LAB_POS[1];u.hd=-.4}
      else if(h.id==='agency'){u.a=i*2.1}
      else{u.x=rnd(-10,10);u.z=rnd(LAND0+3,LAND1-2);u.hd=rnd(0,6);u.hx=u.x;u.hz=u.z}
      if(u.fly)u.y=4.5;
      u.g.position.set(u.x||0,u.y,u.z||0);u.g.rotation.y=-(u.hd||0);
      scene.add(u.g);units.push(u);
      if(!lastCatch[h.id])lastCatch[h.id]=performance.now();
    }
    for(let i=want;i<have.length;i++){const u=have[i];scene.remove(u.g);if(u.ring)scene.remove(u.ring);if(u.tgtIg){u.tgtIg.tgt=null;u.tgtIg.held=false}units=units.filter(x=>x!==u)}
  }
}
function freeIgs(u,water){return igs.filter(e=>!e.dead&&e.cap<0&&!e.tgt&&!e.gold&&(water||e.z>LAND0+.2))}
function nearest(u,list){let best=null,bd=1e9;for(const e of list){const d=Math.hypot(e.x-u.x,e.z-u.z);if(d<bd){bd=d;best=e}}return best}
function unitCatch(u,e){
  capture(e);
  const now=performance.now(),dtS=(now-lastCatch[u.type])/1000;lastCatch[u.type]=now;
  const v=(M.typeCps[u.type]||0)*M.bounty*dtS;
  if(v>0)float('+'+fmt(v),e.g.position.clone().setY(e.g.position.y+1),'#c9f59b',15);
  sfx.unit();
}
function walkAnim(u,dt,moving,fast){
  u.ph+=dt*(fast?14:9);const w=moving?Math.sin(u.ph):0;
  if(u.legs){if(u.legs.length===2){u.legs[0].rotation.z=w*.6;u.legs[1].rotation.z=-w*.6}else{u.legs[0].rotation.z=w*.7;u.legs[3].rotation.z=w*.7;u.legs[1].rotation.z=-w*.7;u.legs[2].rotation.z=-w*.7}}
  if(u.arms&&u.state!=='act'){u.arms[0].rotation.z=-w*.5;if(!u.netArm)u.arms[1].rotation.z=w*.5;else u.arms[1].rotation.z=1+w*.1}
  if(u.tl)u.tl.rotation.z=Math.sin(u.ph*1.5)*.5;
}
function moveTo(u,tx,tz,sp,dt){
  const dx=tx-u.x,dz=tz-u.z,d=Math.hypot(dx,dz);
  if(d<.05)return d;
  const want=Math.atan2(dz,dx);let dh=want-u.hd;dh=Math.atan2(Math.sin(dh),Math.cos(dh));u.hd+=clamp(dh,-dt*6,dt*6);
  const s=Math.min(sp*dt,d);u.x+=Math.cos(u.hd)*s;u.z+=Math.sin(u.hd)*s;
  u.x=clamp(u.x,-BX+.5,BX-.5);u.z=clamp(u.z,LAND0+.3,LAND1-.4);
  return d;
}
function updUnit(u,dt,t){
  const H=HUNTERS.find(h=>h.id===u.type);
  if(u.type==='fence'){
    u.cd-=dt;u.net.material.opacity=.55+.25*Math.sin(t*2+u.idx);
    if(u.cd<=0){u.cd=H.cd*rnd(.8,1.2);
      const c=igs.filter(e=>!e.dead&&e.cap<0&&!e.gold&&Math.abs(e.x-u.x)<4.5&&Math.abs(e.z-u.z)<4);
      const e=nearest(u,c);if(e){if(e.tgt){e.tgt.tgtIg=null;e.tgt.state='idle';e.tgt=null}unitCatch(u,e);u.net.material.opacity=1}
    }
    return;
  }
  if(u.type==='lab'){
    u.dish.rotation.y+=dt*1.2;u.cd-=dt;
    if(u.ring.visible){u.rt+=dt;const r=1+u.rt*11;u.ring.scale.set(r,r,r);u.ring.material.opacity=.6*(1-u.rt/1);if(u.rt>1)u.ring.visible=false}
    if(u.cd<=0){u.cd=H.cd;u.ring.visible=true;u.rt=0;u.ring.position.set(u.x,.15,u.z);
      const c=igs.filter(e=>!e.dead&&e.cap<0&&!e.gold&&Math.hypot(e.x-u.x,e.z-u.z)<12).slice(0,3);
      c.forEach((e,i)=>setTimeout(()=>{if(!e.dead&&e.cap<0){if(e.tgt){e.tgt.tgtIg=null;e.tgt.state='idle';e.tgt=null}unitCatch(u,e)}},200+i*250));
    }
    u.g.position.set(u.x,0,u.z);u.g.rotation.y=-u.hd;return;
  }
  if(u.drive){
    u.a+=dt*.18;const x=Math.cos(u.a)*11,z=3.5+Math.sin(u.a)*5.5,nx=Math.cos(u.a+.01)*11,nz=3.5+Math.sin(u.a+.01)*5.5;
    u.x=x;u.z=z;u.hd=Math.atan2(nz-z,nx-x);
    u.wheels.forEach(w=>w.rotation.y+=dt*8);
    const on=Math.sin(t*10)>0;u.lights[0].visible=on;u.lights[1].visible=!on;
    u.cd-=dt;
    if(u.cd<=0){const e=nearest(u,igs.filter(e=>!e.dead&&e.cap<0&&!e.gold&&Math.hypot(e.x-u.x,e.z-u.z)<3.2));if(e){u.cd=H.cd;if(e.tgt){e.tgt.tgtIg=null;e.tgt.state='idle';e.tgt=null}unitCatch(u,e)}}
    u.g.position.set(u.x,0,u.z);u.g.rotation.y=-u.hd;return;
  }
  let moving=false;
  if(u.state==='idle'){
    u.cd-=dt;
    if(Math.hypot(u.hx-u.x,u.hz-u.z)<.3||u.wt===undefined||u.wt<=0){u.hx=rnd(-12,12);u.hz=rnd(LAND0+1.5,LAND1-1.5);u.wt=rnd(2,5)}
    u.wt-=dt;
    if(moveTo(u,u.hx,u.hz,u.speed*.35,dt)>.3)moving=true;
    if(u.cd<=0){
      const e=nearest(u,freeIgs(u,u.fly));
      if(e){u.tgtIg=e;e.tgt=u;u.state='chase'}else u.cd=.5;
    }
  }else if(u.state==='chase'){
    const e=u.tgtIg;
    if(!e||e.dead||e.cap>=0){u.state='idle';u.tgtIg=null;u.cd=.3}
    else{
      const d=moveTo(u,e.x,e.z,u.speed,dt);moving=true;
      if(d<u.reach+(e.ty.s*1.5)){u.state='act';u.t=0;e.held=true}
    }
  }else if(u.state==='act'){
    u.t+=dt;const e=u.tgtIg,k=u.t/.6;
    if(e&&!e.dead&&e.cap<0){const want=Math.atan2(e.z-u.z,e.x-u.x);let dh=want-u.hd;dh=Math.atan2(Math.sin(dh),Math.cos(dh));u.hd+=clamp(dh,-dt*8,dt*8)}
    if(u.netArm)u.netArm.rotation.z=k<.5?1+k*3.2:2.6-(k-.5)*4.4;
    else if(u.arms){u.arms[0].rotation.z=u.arms[1].rotation.z=1.2+Math.sin(k*Math.PI)*.4;u.torso.rotation.z=-Math.sin(k*Math.PI)*.35}
    else if(u.torso)u.torso.rotation.z=-Math.sin(k*Math.PI)*.5;
    if(u.fly){u.y=4.5-Math.sin(Math.min(k,1)*Math.PI)*2.6;u.beam.visible=true}
    if(u.t>=.6){
      if(e&&!e.dead&&e.cap<0)unitCatch(u,e);
      u.state='idle';u.tgtIg=null;u.cd=H.cd*rnd(.8,1.2);
      if(u.torso)u.torso.rotation.z=0;if(u.beam&&u.fly)u.beam.visible=false;
    }
  }
  if(u.fly){u.rot.forEach((r,i)=>r.rotation.y+=dt*40);if(u.state!=='act')u.y+=(4.5+Math.sin(t*2+u.idx)*.2-u.y)*dt*3}
  walkAnim(u,dt,moving,u.state==='chase');
  u.g.position.set(u.x,u.fly?u.y:0,u.z);u.g.rotation.y=-u.hd;
  if(u.fly&&u.state!=='act')u.g.rotation.z=moving?-.12:0;
}

/* ================= 相機與操作 ================= */
const orb={th:0,ph:.95,r:40,tx:0,tz:1};
function camReset(){orb.th=0;orb.ph=.95;orb.r=innerWidth<innerHeight?62:40;orb.tx=0;orb.tz=innerWidth<760?3:1}
function camUpd(){
  cam.position.set(orb.tx+orb.r*Math.sin(orb.ph)*Math.sin(orb.th),orb.r*Math.cos(orb.ph),orb.tz+orb.r*Math.sin(orb.ph)*Math.cos(orb.th));
  cam.lookAt(orb.tx,0,orb.tz);
}
const ptrs=new Map();let drag=null,pinch=0;
const ray=new T.Raycaster(),ndc=new T.Vector2(),gplane=new T.Plane(new T.Vector3(0,1,0),0);
cv.addEventListener('pointerdown',ev=>{
  ac();cv.setPointerCapture(ev.pointerId);ptrs.set(ev.pointerId,{x:ev.clientX,y:ev.clientY});
  if(ptrs.size===1)drag={x:ev.clientX,y:ev.clientY,th:orb.th,ph:orb.ph,mv:0};
  else{drag=null;const [a,b]=[...ptrs.values()];pinch=Math.hypot(a.x-b.x,a.y-b.y)}
});
cv.addEventListener('pointermove',ev=>{
  if(!ptrs.has(ev.pointerId))return;ptrs.set(ev.pointerId,{x:ev.clientX,y:ev.clientY});
  if(ptrs.size===2){const [a,b]=[...ptrs.values()],d=Math.hypot(a.x-b.x,a.y-b.y);if(pinch){orb.r=clamp(orb.r*pinch/d,16,80)}pinch=d;return}
  if(drag){const dx=ev.clientX-drag.x,dy=ev.clientY-drag.y;drag.mv=Math.max(drag.mv,Math.hypot(dx,dy));
    if(drag.mv>8){orb.th=drag.th-dx*.006;orb.ph=clamp(drag.ph-dy*.005,.3,1.3)}}
});
const endPtr=ev=>{
  if(drag&&drag.mv<=8&&ptrs.size===1)click(ev.clientX,ev.clientY);
  ptrs.delete(ev.pointerId);if(ptrs.size<2)pinch=0;if(!ptrs.size)drag=null;
};
cv.addEventListener('pointerup',endPtr);cv.addEventListener('pointercancel',ev=>{ptrs.delete(ev.pointerId);drag=null});
cv.addEventListener('wheel',ev=>{ev.preventDefault();orb.r=clamp(orb.r*(1+ev.deltaY*.001),16,80)},{passive:false});

let rings=[];
const ringGeo=new T.RingGeometry(.3,.42,24);ringGeo.rotateX(-Math.PI/2);
function click(cx,cy){
  ndc.set(cx/innerWidth*2-1,-(cy/innerHeight)*2+1);ray.setFromCamera(ndc,cam);
  const hit=ray.intersectObjects(hitboxes,false)[0];
  const gp=new T.Vector3();
  if(ray.ray.intersectPlane(gplane,gp)){const m=new T.Mesh(ringGeo,GLOW(0xffffff,.8));m.position.copy(gp).setY(hit?hit.point.y:.05);scene.add(m);rings.push({m,t:0})}
  if(!hit)return;
  const e=hit.object.userData.ig;if(!e||e.cap>=0)return;
  e.hp--;e.hit=.2;
  if(e.hp>0){sfx.hit();e.sp*=1.2;e.pause=0;float('還差 '+e.hp+' 下',e.g.position.clone().setY(1.5),'#ffd29a',16);return}
  let v=M.click*(e.gold?1:e.ty.m);
  if(e.gold){v=Math.max(M.click*77,M.mps*60+M.click*20);S.gold++;toast('金色綠鬣蜥！獲得 '+fmt(v)+' 賞金');sfx.gold()}else sfx.catch();
  if(e.ty===TYPES[3]&&!e.gold)S.giant++;
  earn(v);S.caught++;S.clicks++;if(!S.endless)S.pop=Math.max(0,S.pop-1);
  float('+'+fmt(v),e.g.position.clone().setY(1.4),e.gold?'#ffe066':'#ffffff',e.gold||e.ty.m>=12?28:21);
  capture(e);
}

/* ================= 介面面板 ================= */
let tab='hunt',amt=1,sig='';
const visH=()=>{const out=[];for(let i=0;i<HUNTERS.length;i++){const h=HUNTERS[i];const ok=i===0||hn(h.id)>0||hn(HUNTERS[i-1].id)>0||S.run>=h.c*.4;out.push(ok);if(!ok)break}return out};
const visU=()=>UPG.filter(u=>!S.up[u.id]&&(!u.q||u.q())).slice(0,10);
const mkSig=()=>[tab,amt,visH().join(),visU().map(u=>u.id).join(),S.area,Object.keys(S.ach).length,S.log.length,S.done,Object.keys(S.tips||{}).length,HUNTERS.map(h=>hn(h.id)).join()].join('|');
function build(){
  sig=mkSig();
  document.querySelectorAll('.tabs button').forEach(b=>b.setAttribute('aria-selected',b.dataset.t===tab));
  let h='';
  if(tab==='hunt'){
    h='<div class="bar">購買數量'+[1,10,'max'].map(a=>`<button data-amt="${a}" class="${amt===a?'on':''}">${a==='max'?'最大':'×'+a}</button>`).join('')+'</div>';
    h+=visH().map((ok,i)=>{
      const x=HUNTERS[i];
      if(!ok)return '<div class="item lock"><span class="l"><span class="nm">？？？</span><span class="ds">累積更多賞金後出現</span></span></div>';
      const vis=Math.min(hn(x.id),x.cap);
      return `<button class="item" data-a="h" data-i="${i}"><span class="l"><span class="nm">${x.n}<em>${hn(x.id)}</em></span><span class="ds">${x.d}</span><span class="ds">每位每秒捕獲 ${fmt(hRate(x))} 隻${hn(x.id)>x.cap?`（場上顯示 ${vis} 位）`:''}</span></span><span class="r"><span class="cost"></span><span class="ds" id="ha${i}"></span></span></button>`;
    }).join('');
  }else if(tab==='up'){
    const L=visU();
    h=L.length?L.map(u=>`<button class="item" data-a="u" data-id="${u.id}" data-c="${u.c}"><span class="l"><span class="nm">${u.n}</span><span class="ds">${u.d}</span></span><span class="r"><span class="cost">${fmt(u.c)}</span></span></button>`).join(''):'<div class="box"><p>目前沒有新的裝備。多僱用一些獵人，新裝備就會出現。</p></div>';
    const own=UPG.filter(u=>S.up[u.id]);
    if(own.length)h+=`<div class="ds" style="padding:6px 2px">已擁有：${own.map(u=>u.n).join('、')}</div>`;
  }else if(tab==='area'){
    h=AREAS.map((a,i)=>{
      if(i<S.area||(i===S.area&&S.done))return `<div class="item lock"><span class="l"><span class="nm">${a.n}<em>已清除</em></span><span class="ds">移除了約 ${fmt(a.pop)} 隻綠鬣蜥</span></span></div>`;
      if(i===S.area)return `<div class="item cur"><span class="l"><span class="nm">${a.n}<em>狩獵中</em></span><span class="ds">剩餘 <b id="aPop">${fmt(S.pop)}</b> / ${fmt(a.pop)} 隻，每隻基本賞金 ${fmt(a.b)}</span></span></div>`;
      return '<div class="item lock"><span class="l"><span class="nm">？？？</span><span class="ds">清空目前的地區後解鎖</span></span></div>';
    }).join('')+'<div class="ds" style="padding:4px 2px">把目前地區的綠鬣蜥全部移除，就會前往下一個地區。獵人和裝備都會保留。</div>';
  }else if(tab==='story'){
    const tk=TIPS.filter(tp=>S.tips&&S.tips[tp.id]);
    h='<div class="ds">劇情</div>'+(S.log.length?[...S.log].reverse().map(id=>{const st=STORY.find(x=>x.id===id);return st?`<button class="item" data-a="replay" data-id="${id}"><span class="l"><span class="nm">${st.t}</span><span class="ds">${esc(CH[st.l[0][0]].n)}：${esc(st.l[0][1]).slice(0,34)}…</span></span><span class="r"><span class="ds">重看</span></span></button>`:''}).join(''):'<div class="box"><p>還沒有任何劇情。</p></div>')
      +`<div class="ds" style="margin-top:8px">綠鬣蜥小知識 ${tk.length} / ${TIPS.length}</div>`
      +tk.map(tp=>`<div class="box"><p class="nm">${tp.t}</p><p class="ds" style="margin:0">${tp.x}</p></div>`).join('');
  }else{
    h=`<div class="ds">已達成 ${Object.keys(S.ach).length} / ${ACH.length}，每個成就讓所有賞金 +2%</div><div class="ach">`+ACH.map((a,i)=>`<div class="${S.ach[i]?'got':''}"><b>${a.n}</b>${a.d}</div>`).join('')+'</div>';
  }
  $('#list').innerHTML=h;
  refresh(true);
}
function refresh(skip){
  if(!skip&&mkSig()!==sig)return build();
  $('#sM').textContent=fmt(S.m);$('#sR').textContent=fmt(M.mps)+'/秒';$('#sB').textContent=fmt(M.bounty);$('#sC').textContent=fmt(S.caught);
  $('#where').textContent=AREAS[S.area].n;
  document.querySelectorAll('#list [data-c]').forEach(b=>b.classList.toggle('no',S.m<+b.dataset.c));
  if(tab==='hunt')visH().forEach((ok,i)=>{
    if(!ok)return;const x=HUNTERS[i],n=amt==='max'?Math.max(1,maxN(x)):amt,c=costN(x,n);
    const b=document.querySelector(`[data-a="h"][data-i="${i}"]`);if(!b)return;
    b.querySelector('.cost').textContent=fmt(c);$('#ha'+i).textContent='買 '+n+' 位';b.classList.toggle('no',S.m<c);
  });
  if(tab==='area'&&$('#aPop'))$('#aPop').textContent=fmt(S.pop);
  const A=AREAS[S.area],fr=S.endless?0:S.pop/A.pop;
  $('#pName').textContent=S.endless?'自由遊玩':A.n+' 剩餘綠鬣蜥';$('#pNum').textContent=S.endless?'∞':fmt(Math.ceil(S.pop));$('#pBar').style.width=(fr*100)+'%';
  $('#t-up').classList.toggle('ping',visU().some(u=>S.m>=u.c));
}
$('.tabs').addEventListener('click',ev=>{const b=ev.target.closest('[data-t]');if(b){tab=b.dataset.t;build();if(document.body.classList.contains('min'))toggleMin()}});
function arm(b,label,fn){
  if(b.dataset.arm){fn();return}
  b.dataset.arm=1;const old=b.textContent;b.textContent=label;b.disabled=false;
  setTimeout(()=>{if(b.isConnected){delete b.dataset.arm;b.textContent=old}},4000);
}
function clearField(){igs.forEach(removeIg);igs=[];hitboxes=[];units.forEach(u=>{scene.remove(u.g);if(u.ring)scene.remove(u.ring)});units=[]}
$('#list').addEventListener('click',ev=>{
  ac();
  const am=ev.target.closest('[data-amt]');if(am){amt=am.dataset.amt==='max'?'max':+am.dataset.amt;build();return}
  const b=ev.target.closest('[data-a]');if(!b)return;const a=b.dataset.a;
  if(a==='h'){
    const x=HUNTERS[+b.dataset.i],n=amt==='max'?maxN(x):amt;if(n<1)return;const c=costN(x,n);if(S.m<c)return;
    S.m-=c;S.h[x.id]=hn(x.id)+n;calc();syncUnits();sfx.buy();build();
  }else if(a==='u'){
    const u=UPG.find(u=>u.id===b.dataset.id);if(!u||S.up[u.id]||S.m<u.c)return;
    S.m-=u.c;S.up[u.id]=1;calc();sfx.buy();toast('購得「'+u.n+'」：'+u.d);build();
  }else if(a==='replay'){
    const st=STORY.find(x=>x.id===b.dataset.id);if(st)say(st.l);
  }
});
function checkAch(){let got=false;ACH.forEach((a,i)=>{if(!S.ach[i]&&a.t()){S.ach[i]=1;got=true;toast('成就達成：'+a.n)}});if(got){calc();sfx.gold()}}

/* 設定 */
function setLabels(){$('#oSnd').textContent=S.opt.snd?'開':'關';$('#oShd').textContent=S.opt.shd?'開':'關'}
$('#bSet').onclick=()=>{setLabels();$('#set').classList.add('on')};
$('#oClose').onclick=()=>$('#set').classList.remove('on');
$('#set').addEventListener('click',ev=>{if(ev.target.id==='set')$('#set').classList.remove('on')});
$('#oSnd').onclick=()=>{S.opt.snd=S.opt.snd?0:1;setLabels();ac();sfx.buy()};
$('#oShd').onclick=()=>{S.opt.shd=S.opt.shd?0:1;setLabels();applyQuality()};
$('#oWipe').onclick=ev=>arm(ev.target,'再按一次，確定清除全部',()=>{const opt=S.opt;S=fresh();S.opt=opt;save();location.reload()});
$('#bCam').onclick=camReset;
function toggleMin(){document.body.classList.toggle('min');$('#panel').classList.toggle('min');$('#hide').textContent=document.body.classList.contains('min')?'展開面板':'收合面板'}
$('#hide').onclick=toggleMin;

/* ================= 劇情 ================= */
const esc=t=>String(t).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const CH={
  nar:{n:'旁白'},
  lin:{n:'林科長',c:'#2f8a3f',ch:'林'},
  de:{n:'阿德師',c:'#8a6a3a',ch:'德'},
  mei:{n:'王阿姨',c:'#e0782a',ch:'王'},
  jie:{n:'訓犬師阿傑',c:'#7a4a2a',ch:'傑'},
  yun:{n:'研究員小芸',c:'#3f7fbf',ch:'芸'},
  chen:{n:'公園管理員陳先生',c:'#4a5a6a',ch:'陳'},
  ama:{n:'果園阿嬤',c:'#c0583a',ch:'嬤'},
  you:{n:'你',c:'#9be15d',ch:'我'}
};
const LAST=AREAS.length-1;
const STORY=[
  {id:'intro',t:'序章：牠們從哪裡來',when:()=>true,l:[
    ['nar','很多年前，綠鬣蜥是寵物店裡的人氣明星。巴掌大的幼蜥，綠油油的，一隻只要幾百塊。'],
    ['nar','可是牠們會長到一百五十公分以上，還能活十幾二十年。'],
    ['nar','養不下去的飼主，打開了籠子，把牠們放到河邊。'],
    ['nar','南台灣溫暖潮濕，又沒有天敵。牠們就這樣住了下來，一窩接著一窩地生。'],
    ['nar','牠們在河堤挖洞、啃光田裡的作物。終於，縣政府成立了綠鬣蜥移除小組。'],
    ['lin','你就是新來的吧？我是移除小組的林科長。歡迎來到屏東河堤。'],
    ['lin','這一段河岸估計有三千隻綠鬣蜥。看到在爬的就點下去，用網子把牠抓起來。'],
    ['lin','每抓一隻，縣政府就會發賞金。存夠了，就到右邊的「獵人」分頁找幫手。'],
    ['you','三千隻……好，開工！']]},
  {id:'first',t:'第一隻',when:()=>S.clicks>=1,l:[
    ['lin','漂亮！就是這樣。'],
    ['lin','橘色的是成熟的公蜥，體型大的是巨蜥，牠們皮比較硬，要多點幾下才抓得到。']]},
  {id:'hire',t:'找幫手',when:()=>S.m>=15&&!hn('vol'),l:[
    ['lin','賞金夠請一位社區志工了。打開右邊的「獵人」分頁，請人來幫忙吧。']]},
  {id:'vol',t:'熱心的王阿姨',when:()=>hn('vol')>=1,l:[
    ['mei','哎呀，我就住在河堤旁邊啦！每天散步順便抓，運動又做公益。'],
    ['mei','我這支網子用了好多年，你看著吧！']]},
  {id:'pro',t:'獵蜥達人阿德師',when:()=>hn('pro')>=1,l:[
    ['de','年輕人，我抓綠鬣蜥抓了十幾年了。教你一招。'],
    ['de','要抓就抓尾巴根，不要抓尾巴尖。牠會自己把尾巴斷掉，然後跑走。'],
    ['you','原來尾巴會斷……我記住了。']]},
  {id:'giant',t:'大傢伙',when:()=>S.giant>=1,l:[
    ['de','喔，這隻大的不簡單。綠鬣蜥可以活很久，這種體型的大概在河邊住很多年了。']]},
  {id:'gold',t:'金色的？',when:()=>S.gold>=1,l:[
    ['yun','等等，剛剛那隻是金色的嗎？！'],
    ['yun','我是縣府合作的研究員小芸。這種顏色變異的個體非常少見，縣政府特別加發了賞金！']]},
  {id:'dog',t:'阿傑和阿黑',when:()=>hn('dog')>=1,l:[
    ['jie','我是訓犬師阿傑，這是阿黑。'],
    ['jie','牠鼻子很靈，草叢、樹洞裡的綠鬣蜥都聞得出來。不過放心，牠只負責找，不會亂咬。']]},
  {id:'half0',t:'過了一半',when:()=>S.area===0&&S.pop<=AREAS[0].pop/2,l:[
    ['lin','河堤已經清掉一半了！'],
    ['lin','但別鬆懈。母蜥一次可以下幾十顆蛋，只要漏掉幾隻，很快又會變多。']]},
  {id:'clear0',t:'河堤清空',when:()=>S.area===0&&S.pop<1,next:1,l:[
    ['lin','太好了，屏東河堤的綠鬣蜥清得差不多了！河堤終於不會再被挖得坑坑洞洞。'],
    ['lin','……等一下，我接個電話。'],
    ['lin','高雄都會公園說，步道上到處都是綠鬣蜥在曬太陽。我們的下一站就是那裡。']]},
  {id:'park',t:'高雄都會公園',when:()=>S.area===1,l:[
    ['chen','你們終於來了！我是這裡的管理員。'],
    ['chen','遊客一開始還覺得牠們很可愛，拍照拍得很開心。現在連涼亭的屋頂上都是。'],
    ['chen','這裡估計有二十萬隻，拜託你們了！']]},
  {id:'night',t:'夜間巡邏隊',when:()=>hn('night')>=1,l:[
    ['lin','綠鬣蜥晚上會爬到樹上睡覺，動作比較慢。'],
    ['lin','夜間巡邏隊戴著頭燈出動，一照到就抓。這是阿德師教的方法。']]},
  {id:'clear1',t:'公園恢復平靜',when:()=>S.area===1&&S.pop<1,next:1,l:[
    ['chen','步道上終於看得到慢跑的人，而不是曬太陽的綠鬣蜥了。謝謝你們！'],
    ['lin','剛接到南部果園的求救電話。走吧，有位阿嬤等著我們。']]},
  {id:'orchard',t:'南部果園',when:()=>S.area===2,l:[
    ['ama','少年仔，你看這棵木瓜，葉子跟花都被啃光光了！'],
    ['ama','芭樂、香蕉也一樣。我種了一輩子的果樹，從沒看過這種事。'],
    ['you','阿嬤放心，我們會把牠們都請走的。'],
    ['ama','這裡少說有五百萬隻，你們要加油喔！']]},
  {id:'drone',t:'空中之眼',when:()=>hn('drone')>=1,l:[
    ['yun','無人機的熱感應鏡頭可以找到躲在樹冠裡曬太陽的綠鬣蜥。'],
    ['yun','而且牠們很會游泳，躲進河裡也沒用，無人機照樣看得到。']]},
  {id:'clear2',t:'果實纍纍',when:()=>S.area===2&&S.pop<1,next:1,l:[
    ['ama','今年的木瓜終於可以採收了！來，帶幾顆回去吃。'],
    ['yun','科長，紅樹林那邊的狀況很不好。牠們爬上樹啃嫩葉，那裡是很多水鳥築巢的地方。'],
    ['lin','好，下一站：紅樹林濕地。']]},
  {id:'mangrove',t:'紅樹林濕地',when:()=>S.area===3,l:[
    ['yun','這裡是我的研究地點。泥灘下面有招潮蟹、彈塗魚，樹上有白鷺鷥築巢。'],
    ['yun','綠鬣蜥把樹葉啃光，鳥就沒地方住了。這裡估計有三億隻。'],
    ['de','三億？我這輩子大概抓不完……不過有你們在，應該可以。']]},
  {id:'lab',t:'研究站啟用',when:()=>hn('lab')>=1,l:[
    ['yun','研究站上線了！它會定期發出掃描，一次找出好幾隻。'],
    ['yun','我們也在記錄牠們的分布，以後才知道哪裡要優先處理。']]},
  {id:'clear3',t:'鳥回來了',when:()=>S.area===3&&S.pop<1,next:1,l:[
    ['yun','你看，白鷺鷥回來築巢了！'],
    ['lin','還剩最後一個地方。有人在離島看到綠鬣蜥抱著漂流木游過去了。'],
    ['you','牠們連海都游得過去……好，最後一戰。']]},
  {id:'island',t:'熱帶離島',when:()=>S.area===4,l:[
    ['lin','這是最後的戰場。島上沒有天敵，牠們已經繁殖到三百億隻了。'],
    ['lin','國家捕蜥署也派卡車支援了。把牠們全部移除，這件事就結束了。']]},
  {id:'agency',t:'國家隊出動',when:()=>hn('agency')>=1,l:[
    ['lin','捕蜥卡車到了！它們會繞著場地巡邏，路過的綠鬣蜥全部收走。']]},
  {id:'half4',t:'最後一半',when:()=>S.area===4&&S.pop<=AREAS[4].pop/2,l:[
    ['mei','我聽說你們打到離島了，阿姨特地坐船來幫忙！'],
    ['de','我也來了。最後一半，一起拚。']]},
  {id:'end',t:'終章：回到河邊',when:()=>S.area===LAST&&S.pop<1,end:1,l:[
    ['nar','最後一隻綠鬣蜥，被小心地送上了卡車。'],
    ['nar','河堤不再崩落，果園結滿了果子，紅樹林裡的水鳥回來築巢。'],
    ['lin','辛苦了。這次能成功，是王阿姨、阿德師、阿傑、阿黑、小芸，還有你，大家一起努力的結果。'],
    ['yun','不過我們要記得，這一切是從「棄養」開始的。'],
    ['yun','綠鬣蜥沒有做錯什麼，牠們只是在努力活下去。'],
    ['nar','養任何寵物之前，請先想清楚：你能不能照顧牠一輩子？']]}
];
const TIPS=[
  {id:'t1',when:()=>S.clicks>=3,t:'綠鬣蜥的老家',x:'綠鬣蜥原本生活在中美洲和南美洲的熱帶雨林。台灣的綠鬣蜥並不是本來就有的，而是人帶進來的「外來種」。'},
  {id:'t2',when:()=>S.caught>=30,t:'什麼是外來種？',x:'因為人類活動，被帶到原本不屬於牠的地方生活的生物，就叫外來種。如果牠在新環境大量繁殖、造成危害，就會變成「入侵種」。'},
  {id:'t3',when:()=>S.caught>=120,t:'寵物變成麻煩',x:'綠鬣蜥曾是熱門寵物。小時候只有手掌大，長大後連尾巴可以超過一百五十公分。不少飼主養不下去而棄養，這就是牠們出現在野外的主要原因。'},
  {id:'t4',when:()=>S.giant>=1,t:'很會長大',x:'綠鬣蜥壽命可達十幾年以上，而且一輩子都會慢慢長大。所以河邊越老的個體，體型就越驚人。'},
  {id:'t5',when:()=>S.caught>=600,t:'繁殖力驚人',x:'一隻母綠鬣蜥一次可以產下二十到七十顆蛋，埋在土裡的洞穴中。只要漏掉少數幾隻，族群很快又會回來。'},
  {id:'t6',when:()=>S.caught>=2000,t:'河堤上的洞',x:'綠鬣蜥會在河堤、田埂挖洞產卵和躲藏。洞多了，河堤的土會變得鬆散，下大雨時可能崩落。'},
  {id:'t7',when:()=>S.area>=1&&S.caught>=8000,t:'為什麼在南台灣？',x:'綠鬣蜥喜歡溫暖的氣候。台灣南部冬天也不太冷，加上天敵很少，牠們在屏東、高雄、台南一帶特別多。'},
  {id:'t8',when:()=>S.area>=1&&S.caught>=40000,t:'牠們吃什麼？',x:'成年綠鬣蜥主要吃植物：葉子、花、果實都吃。農民種的木瓜、香蕉、蔬菜嫩葉，常常一夜之間就被啃光。'},
  {id:'t9',when:()=>S.area>=2&&S.caught>=4e5,t:'游泳高手',x:'綠鬣蜥很會游泳，可以在水裡憋氣很久。遇到危險時，牠們常常從樹上直接跳進河裡逃走。'},
  {id:'t10',when:()=>S.area>=2&&S.caught>=2e6,t:'斷尾求生',x:'被抓住尾巴時，綠鬣蜥可以自己把尾巴斷掉逃走，之後還會再長出來，只是顏色和形狀會不太一樣。'},
  {id:'t11',when:()=>S.area>=3&&S.caught>=3e7,t:'頭頂的第三隻眼',x:'綠鬣蜥頭頂有一個叫「顱頂眼」的小點，看不清楚東西，但能感覺光線明暗，幫助牠察覺從上方來的天敵。'},
  {id:'t12',when:()=>S.area>=3&&S.caught>=1.5e8,t:'搶走本土動物的家',x:'入侵種會和本土動物搶食物、搶棲地。綠鬣蜥啃光紅樹林和溪邊植物的嫩葉，也會影響在那裡生活的鳥類和昆蟲。'},
  {id:'t13',when:()=>S.area>=4&&S.caught>=3e9,t:'真實的移除行動',x:'台灣南部的縣市政府和林業保育單位，長期委託專業人員移除綠鬣蜥。屏東縣一年的捕捉量就曾超過十萬隻。'},
  {id:'t14',when:()=>S.area>=4&&S.caught>=1.2e10,t:'預防勝於治療',x:'入侵種一旦在野外建立族群，要移除就要花非常多的人力和經費。最好的方法，是一開始就不要棄養、不要放生。'},
  {id:'t15',when:()=>S.area>=4&&S.caught>=2.4e10,t:'你可以怎麼做？',x:'想養寵物前，先查清楚牠會長多大、活多久、要吃什麼。真的無法照顧時，請聯絡動物保護單位，千萬不要把牠放到野外。'}
];
let tipT=null;
function showTip(tp){
  $('#tipT').textContent=tp.t;$('#tipX').textContent=tp.x;$('#tip').classList.add('on');
  tone(880,1320,.12,'triangle',.06);
  clearTimeout(tipT);tipT=setTimeout(()=>$('#tip').classList.remove('on'),16000);
}
$('#tipClose').onclick=()=>$('#tip').classList.remove('on');
function checkTips(){
  if(dq||$('#tip').classList.contains('on'))return;
  S.tips=S.tips||{};
  for(const tp of TIPS)if(!S.tips[tp.id]&&tp.when()){S.tips[tp.id]=1;showTip(tp);build();return}
}

let dq=null;
function say(lines,done){
  dq={lines,i:0,done,typing:null,shown:''};showLine();
}
function showLine(){
  const [who,txt]=dq.lines[dq.i],c=CH[who],nar=who==='nar';
  $('#veil').classList.toggle('on',nar);$('#dlg').classList.toggle('on',!nar);
  const el=nar?$('#vText'):$('#dText');
  if(!nar){$('#dName').textContent=c.n;const a=$('#dAva');a.textContent=c.ch;a.style.background=c.c}
  el.textContent='';let k=0;clearInterval(dq.typing);
  dq.full=txt;dq.el=el;
  dq.typing=setInterval(()=>{k++;el.textContent=txt.slice(0,k);if(k>=txt.length){clearInterval(dq.typing);dq.typing=null}},28);
  tone(500+Math.random()*80,520,.04,'sine',.03);
}
function advance(){
  if(!dq)return;
  if(dq.typing){clearInterval(dq.typing);dq.typing=null;dq.el.textContent=dq.full;return}
  dq.i++;
  if(dq.i>=dq.lines.length)closeDlg();else showLine();
}
function closeDlg(){
  const d=dq&&dq.done;if(dq&&dq.typing)clearInterval(dq.typing);dq=null;
  $('#veil').classList.remove('on');$('#dlg').classList.remove('on');
  if(d)d();
}
$('#veil').addEventListener('click',ev=>{if(ev.target.id!=='vSkip')advance()});
$('#dlg').addEventListener('click',ev=>{if(ev.target.id!=='dSkip')advance()});
$('#vSkip').onclick=$('#dSkip').onclick=()=>{if(dq){dq.i=dq.lines.length-1;if(dq.typing){clearInterval(dq.typing);dq.typing=null}closeDlg()}};
addEventListener('keydown',ev=>{if(dq&&(ev.key===' '||ev.key==='Enter')){ev.preventDefault();advance()}});
function nextArea(){
  if(S.area>=LAST)return;
  S.area++;S.pop=AREAS[S.area].pop;calc();clearField();buildWorld();syncUnits();sfx.area();toast('抵達'+AREAS[S.area].n+'！每隻賞金大幅提高');build();save();
}
function fmtTime(s){const h=Math.floor(s/3600),m=Math.floor(s%3600/60);return (h?h+' 小時 ':'')+m+' 分'}
function showEnd(){
  $('#eStats').innerHTML=[['遊玩時間',fmtTime(S.play)],['總共捕獲',fmt(S.caught)+' 隻'],['親手捕獲',fmt(S.clicks)+' 隻'],['金色綠鬣蜥',S.gold+' 隻'],['僱用的獵人',fmt(HUNTERS.reduce((a,h)=>a+hn(h.id),0))+' 位'],['達成成就',Object.keys(S.ach).length+' / '+ACH.length]].map(([a,b])=>`<div><span>${a}</span><b>${esc(b)}</b></div>`).join('');
  $('#end').classList.add('on');sfx.area();
}
$('#eGo').onclick=()=>{S.endless=1;$('#end').classList.remove('on');save();build()};
$('#eNew').onclick=ev=>arm(ev.target,'再按一次，確定重新開始',()=>{const opt=S.opt,ach=S.ach;S=fresh();S.opt=opt;S.ach=ach;save();location.reload()});
function checkStory(){
  if(dq||$('#end').classList.contains('on'))return;
  if(S.done&&!S.endless){showEnd();return}
  if(S.endless)return;
  for(const st of STORY){
    if(S.story[st.id]||!st.when())continue;
    say(st.l,()=>{
      S.story[st.id]=1;if(!S.log.includes(st.id))S.log.push(st.id);
      if(st.next)nextArea();
      if(st.end){S.done=1;checkAch();save();showEnd()}
      build();save();
    });
    return;
  }
}

/* ================= 主迴圈 ================= */
calc();applyQuality();camReset();buildWorld();syncUnits();
for(let i=0;i<4;i++){const e=spawnIg();e.x=rnd(-10,10);e.z=rnd(LAND0+2,LAND1-2)}
{
  const away=Math.min((Date.now()-(S.t||Date.now()))/1000,8*3600);
  if(away>30&&M.mps>0){const v=M.mps*away*.5;earn(v);S.caught+=M.cps*away*.5;
    if(!S.endless)S.pop=Math.max(0,S.pop-M.cps*away*.5);
    setTimeout(()=>toast('你離開的期間，獵人捕獲了 '+fmt(M.cps*away*.5)+' 隻，賺得 '+fmt(v)+' 賞金'),600)}
}
build();
$('#load').remove();
if(!S.story.intro)setTimeout(checkStory,300);
let spawnAcc=0,last=performance.now(),uiT=0,achT=0,saveT=0,clock=0;
function loop(now){
  const real=Math.min((now-last)/1000,3600);last=now;
  if(M.mps>0){earn(M.mps*real);S.caught+=M.cps*real;if(!S.endless)S.pop=Math.max(0,S.pop-M.cps*real)}
  S.play+=real;
  const dt=Math.min(real,.05);clock+=dt;
  // 生成
  const vis=units.filter(u=>!u.static||u.type==='fence').length;
  const live=igs.filter(e=>e.cap<0&&!e.dead).length;
  const frac=S.endless?.5:S.pop/AREAS[S.area].pop;
  const cap=S.pop<1&&!S.endless?0:Math.max(1,Math.ceil((6+M.max+Math.min(Math.round(vis*1.2),24))*(.3+.7*Math.min(1,frac))));
  spawnAcc+=dt*(M.spawn/1.4+vis*.28);
  while(spawnAcc>=1){spawnAcc-=1;if(live<cap)spawnIg()}
  for(const e of igs)updIg(e,dt,clock);
  igs=igs.filter(e=>!e.dead);
  for(const u of units)updUnit(u,dt,clock);
  rings=rings.filter(r=>{r.t+=dt;r.m.scale.setScalar(1+r.t*5);r.m.material.opacity=.8*(1-r.t/.4);if(r.t>.4){scene.remove(r.m);return false}return true});
  if(waterGeo){const p=waterGeo.attributes.position;for(let i=0;i<p.count;i++){const x=p.getX(i),z=p.getZ(i);p.setY(i,Math.sin(x*.6+clock*1.5)*.06+Math.cos(z*1.3+clock)*.04)}p.needsUpdate=true}
  camUpd();R.render(scene,cam);updFloats(dt);
  uiT+=real;achT+=real;saveT+=real;
  if(uiT>.2){uiT=0;if(M.trap)calc();refresh()}
  if(achT>.5){achT=0;checkAch();checkStory();checkTips()}
  if(saveT>5){saveT=0;save()}
  requestAnimationFrame(loop);
}
requestAnimationFrame(loop);
addEventListener('visibilitychange',()=>{if(document.hidden)save()});
addEventListener('pagehide',save);
window.__ig={S:()=>S,igs:()=>igs,units:()=>units,cam,orb};
})();
