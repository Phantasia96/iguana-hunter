/* ================= 世界（單位：公尺） ================= */
const WS=240,HALF=100,WATER=-.8;
const smooth=(a,b,x)=>{const t=clamp((x-a)/(b-a),0,1);return t*t*(3-2*t)};
const rivZ=x=>Math.sin(x*.025)*16+Math.sin(x*.061+1)*5;
function hAt(x,z){
  let h=1.1+Math.sin(x*.045)*.9+Math.cos(z*.05)*.8+Math.sin((x+z)*.09)*.35+Math.sin(x*.17+z*.13)*.15;
  const d=Math.abs(z-rivZ(x)),bank=smooth(4,11,d);
  h=h*bank+(-2.2)*(1-bank);
  const r=Math.max(Math.abs(x),Math.abs(z));
  if(r>78)h+=Math.min((r-78)**2*.012,22);
  return h;
}
const riverD=(x,z)=>Math.abs(z-rivZ(x));
let terrain=null,trees=[],treeMeshes=[],grassMat=null,skyU=null,waterMesh=null;
const gTime={value:0};
const rng=(()=>{let s=20261216;return()=>{s=(s*16807)%2147483647;return (s-1)/2147483646}})();

function buildStatic(){
  // 天空
  skyU={top:{value:new T.Color()},bot:{value:new T.Color()},sunDir:{value:SUN_DIR}};
  const sky=new T.Mesh(new T.SphereGeometry(600,32,16),new T.ShaderMaterial({uniforms:skyU,side:T.BackSide,depthWrite:false,fog:false,
    vertexShader:'varying vec3 vP;void main(){vP=normalize(position);gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
    fragmentShader:'uniform vec3 top;uniform vec3 bot;uniform vec3 sunDir;varying vec3 vP;void main(){float h=max(vP.y,0.);vec3 c=mix(bot,top,pow(h,.55));float s=max(dot(normalize(vP),sunDir),0.);c+=vec3(1.,.9,.7)*(pow(s,600.)*4.+pow(s,12.)*.25);gl_FragColor=vec4(c,1.);\n#include <tonemapping_fragment>\n#include <encodings_fragment>\n}'}));
  sky.renderOrder=-1;sky.name='sky';scene.add(sky);
  // 地形
  const g=new T.PlaneGeometry(WS,WS,200,200);g.rotateX(-Math.PI/2);
  const p=g.attributes.position;for(let i=0;i<p.count;i++)p.setY(i,hAt(p.getX(i),p.getZ(i)));
  g.computeVertexNormals();g.setAttribute('color',new T.Float32BufferAttribute(new Float32Array(p.count*3),3));
  terrain=new T.Mesh(g,new T.MeshStandardMaterial({vertexColors:true,roughness:.95,metalness:0}));terrain.receiveShadow=true;scene.add(terrain);
  // 水面
  const wg=new T.PlaneGeometry(WS,WS,1,1);wg.rotateX(-Math.PI/2);
  waterMesh=new T.Mesh(wg,new T.MeshStandardMaterial({color:0x3d93b8,roughness:.12,metalness:.2,transparent:true,opacity:.82}));waterMesh.position.y=WATER;waterMesh.receiveShadow=true;scene.add(waterMesh);
  // 遠山
  for(let i=0;i<46;i++){const a=i/46*Math.PI*2+rng()*.1,r=240+rng()*80,hh=18+rng()*30;
    const m=new T.Mesh(new T.ConeGeometry(40+rng()*40,hh,7),mat(0x7fa58a,{flatShading:true}));m.position.set(Math.cos(a)*r,hh/2-6,Math.sin(a)*r);m.rotation.y=rng()*3;scene.add(m)}
  // 樹
  const trunkG=new T.CylinderGeometry(.22,.38,1,7);trunkG.translate(0,.5,0);
  const leafG=new T.IcosahedronGeometry(1,1);
  const N=170;
  const trunkM=new T.InstancedMesh(trunkG,mat(0x6e4a2c,{flatShading:true}),N),leafM=new T.InstancedMesh(leafG,new T.MeshStandardMaterial({flatShading:true,roughness:.9}),N*3);
  trunkM.castShadow=leafM.castShadow=true;trunkM.receiveShadow=leafM.receiveShadow=true;
  const o=new T.Object3D();let k=0,n=0;
  while(n<N&&k<5000){k++;const x=rng()*180-90,z=rng()*180-90;if(riverD(x,z)<9||Math.hypot(x,z-rivZ(0)-14)<10)continue;
    const s=.8+rng()*.7,y=hAt(x,z);trees.push({x,z,r:.55*s});
    o.position.set(x,y-.2,z);o.scale.set(s,3.2*s,s);o.rotation.set(0,rng()*6,0);o.updateMatrix();trunkM.setMatrixAt(n,o.matrix);
    for(let j=0;j<3;j++){const a=rng()*6;o.position.set(x+Math.cos(a)*.9*s*(j?1:0),y+3.4*s+j*.8*s,z+Math.sin(a)*.9*s*(j?1:0));o.scale.setScalar((1.9-j*.35)*s*(.85+rng()*.3));o.rotation.set(rng()*3,rng()*3,0);o.updateMatrix();leafM.setMatrixAt(n*3+j,o.matrix)}
    n++}
  trunkM.count=n;leafM.count=n*3;scene.add(trunkM,leafM);treeMeshes=[trunkM,leafM];
  // 石頭
  const rockM=new T.InstancedMesh(new T.DodecahedronGeometry(1,0),mat(0x9c9a90,{flatShading:true}),140);rockM.castShadow=rockM.receiveShadow=true;
  for(let i=0;i<140;i++){const x=rng()*180-90,z=rng()*180-90,s=.25+rng()**2*1.4;o.position.set(x,hAt(x,z)+s*.15,z);o.scale.set(s,s*.6,s*.85);o.rotation.set(rng(),rng()*6,rng());o.updateMatrix();rockM.setMatrixAt(i,o.matrix)}
  scene.add(rockM);
  // 會隨風擺動的草
  const bladeG=new T.ConeGeometry(.03,.5,3);bladeG.translate(0,.27,0);
  grassMat=new T.MeshStandardMaterial({color:0xffffff,roughness:1});
  grassMat.onBeforeCompile=sh=>{sh.uniforms.uT=gTime;sh.vertexShader='uniform float uT;\n'+sh.vertexShader.replace('#include <begin_vertex>','#include <begin_vertex>\nvec4 wp=instanceMatrix[3];transformed.x+=sin(uT*1.8+wp.x*.35+wp.z*.2)*.09*position.y*2.;transformed.z+=cos(uT*1.3+wp.z*.3)*.05*position.y*2.;')};
  const GN=48000,grass=new T.InstancedMesh(bladeG,grassMat,GN);grass.receiveShadow=true;
  const col=new T.Color();let gi=0;
  for(let i=0;i<GN*1.6&&gi<GN;i++){const x=rng()*200-100,z=rng()*200-100;const h=hAt(x,z);if(h<WATER+.15||riverD(x,z)<5)continue;
    o.position.set(x,h-.03,z);const s=.5+rng()*.6;o.scale.set(s,s*(.6+rng()*.7),s);o.rotation.set(rng()*.3-.15,rng()*6,rng()*.3-.15);o.updateMatrix();grass.setMatrixAt(gi,o.matrix);gi++}
  grass.count=gi;grass.name='grass';scene.add(grass);
  // 花
  const fl=new T.InstancedMesh(new T.IcosahedronGeometry(.07,0),new T.MeshStandardMaterial({roughness:.6}),1600);const FC=[0xfff36b,0xffffff,0xff8fb0,0xc59bff,0xff9a3c];
  for(let i=0;i<1600;i++){const x=rng()*190-95,z=rng()*190-95,h=hAt(x,z);if(h<WATER+.2||riverD(x,z)<6){o.position.set(0,-50,0)}else o.position.set(x,h+.28,z);o.scale.setScalar(1);o.updateMatrix();fl.setMatrixAt(i,o.matrix);fl.setColorAt(i,col.set(FC[i%5]))}
  scene.add(fl);
  // 蘆葦
  const reed=new T.InstancedMesh(new T.CylinderGeometry(.018,.03,1,4).translate(0,.5,0),new T.MeshStandardMaterial({color:0x7a9a42,roughness:.9}),1800);
  for(let i=0;i<1800;i++){const x=rng()*200-100,side=rng()<.5?-1:1,z=rivZ(x)+side*(4.5+rng()*3.5);o.position.set(x,hAt(x,z)-.1,z);o.scale.set(1,1.2+rng()*1.3,1);o.rotation.set(rng()*.3-.15,0,rng()*.3-.15);o.updateMatrix();reed.setMatrixAt(i,o.matrix)}
  reed.castShadow=true;scene.add(reed);
  // 雲
  for(let i=0;i<18;i++){const c=new T.Group(),x=rng()*400-200,z=rng()*400-200;for(let j=0;j<5;j++){const b=new T.Mesh(new T.IcosahedronGeometry(1,1),new T.MeshStandardMaterial({color:0xffffff,roughness:1,flatShading:true,fog:false}));b.scale.set(8+rng()*6,3+rng()*2,6+rng()*4);b.position.set(j*7-14,rng()*3,rng()*6);c.add(b)}c.position.set(x,70+rng()*25,z);c.userData.v=.6+rng()*.8;c.name='cloud';scene.add(c)}
}
function buildWorld(){
  const A=AREAS[S.area],isl=A.d==='island';
  const top=new T.Color(A.sky).offsetHSL(0,0,-.18),bot=new T.Color(A.sky).lerp(new T.Color(0xffffff),.45);
  skyU.top.value.copy(top);skyU.bot.value.copy(bot);
  scene.fog=new T.Fog(bot.clone(),70,260);
  const g1=new T.Color(A.grass),g2=new T.Color(A.grass2),sand=new T.Color(isl?0xf0dcaa:0xb9a77a),mud=new T.Color(0x6e5f45),c=new T.Color();
  const p=terrain.geometry.attributes.position,cl=terrain.geometry.attributes.color;
  for(let i=0;i<p.count;i++){const x=p.getX(i),z=p.getZ(i),y=p.getY(i),d=riverD(x,z);
    const n=(Math.sin(x*.21+z*.07)+Math.sin(z*.17-x*.11))*.25+.5;
    c.copy(g1).lerp(g2,n);
    if(isl)c.lerp(sand,.75);
    c.lerp(sand,1-smooth(5,9,d));
    if(y<WATER-.2)c.copy(mud);
    if(y>6)c.lerp(new T.Color(0x7a8a6a),smooth(6,14,y));
    cl.setXYZ(i,c.r,c.g,c.b)}
  cl.needsUpdate=true;
  waterMesh.material.color.set(A.water);
  const lm=treeMeshes[1],lc=new T.Color();
  for(let i=0;i<lm.count;i++){lc.set(isl?0x3a9a55:A.leaf).offsetHSL((rng()-.5)*.03,0,(rng()-.5)*.08);lm.setColorAt(i,lc)}
  lm.instanceColor.needsUpdate=true;
  grassMat.color.set(A.grass).offsetHSL(0,.05,.02);
}

/* ================= 玩家 ================= */
const PL={x:0,z:rivZ(0)+14,y:0,vy:0,yaw:0,pitch:-.05,ground:true,bob:0,swing:-1,hitDone:false};
PL.y=hAt(PL.x,PL.z);
const keys={};
let locked=false,menuOpen=false,started=false;
// 第一人稱的捕網
const vm=new T.Group();cam.add(vm);
{
  const pole=new T.Mesh(new T.CylinderGeometry(.018,.022,1.5,8),new T.MeshStandardMaterial({color:0x8a6a3a,roughness:.7}));pole.rotation.x=Math.PI/2.3;pole.position.set(0,.1,-.55);vm.add(pole);
  const ring=new T.Mesh(new T.TorusGeometry(.17,.011,6,24),new T.MeshStandardMaterial({color:0xd8d8d8,metalness:.6,roughness:.3}));ring.position.set(0,.42,-1.25);ring.rotation.x=-.35;vm.add(ring);
  const bag=new T.Mesh(new T.ConeGeometry(.17,.38,12,1,true),new T.MeshBasicMaterial({color:0xffffff,wireframe:true,transparent:true,opacity:.6}));bag.position.set(0,.2,-1.3);bag.rotation.x=Math.PI+.3;vm.add(bag);
  const hand=new T.Mesh(new T.SphereGeometry(.07,10,8),new T.MeshStandardMaterial({color:0xf0c39a,roughness:.8}));hand.position.set(0,-.2,-.25);vm.add(hand);
  const sleeve=new T.Mesh(new T.CylinderGeometry(.08,.09,.4,10),new T.MeshStandardMaterial({color:0x2f8a3f,roughness:.9}));sleeve.rotation.x=Math.PI/2.2;sleeve.position.set(0,-.25,-.02);vm.add(sleeve);
  vm.position.set(.5,-.5,-.25);vm.rotation.set(0,-.25,0);
  vm.traverse(m=>{m.castShadow=false;m.renderOrder=10});
}
const fwd=new T.Vector3();
function swing(){if(PL.swing>=0)return;PL.swing=0;PL.hitDone=false;tone(300,120,.15,'sine',.05)}
function trySwingHit(){
  cam.getWorldDirection(fwd);
  let best=null,bd=1e9;
  for(const e of igs){if(e.dead||e.cap>=0)continue;
    const dx=e.x-PL.x,dz=e.z-PL.z,dy=(e.g.position.y+.15)-(PL.y+1.65),d=Math.hypot(dx,dy,dz);
    if(d>3.6)continue;
    const dot=(dx*fwd.x+dy*fwd.y+dz*fwd.z)/d;
    if(dot<.72)continue;
    if(d<bd){bd=d;best=e}}
  if(!best)return;
  const e=best;e.hp--;e.hit=.2;
  if(e.hp>0){sfx.hit();e.flee=3;float('還差 '+e.hp+' 下',e.g.position.clone().setY(e.g.position.y+.8),'#ffd29a',18);return}
  let v=M.click*(e.gold?1:e.ty.m);
  if(e.gold){v=Math.max(M.click*77,M.mps*60+M.click*20);S.gold++;toast('金色綠鬣蜥！獲得 '+fmt(v)+' 賞金');sfx.gold()}else sfx.catch();
  if(e.ty===TYPES[3]&&!e.gold)S.giant++;
  earn(v);S.caught++;S.clicks++;if(!S.endless)S.pop=Math.max(0,S.pop-1);
  float('+'+fmt(v),e.g.position.clone().setY(e.g.position.y+.9),e.gold?'#ffe066':'#ffffff',e.gold||e.ty.m>=12?30:24);
  capture(e);
}
function updPlayer(dt){
  const busy=!!dq||menuOpen||!started;
  let mx=0,mz=0;
  if(!busy){if(keys.KeyW||keys.ArrowUp)mz-=1;if(keys.KeyS||keys.ArrowDown)mz+=1;if(keys.KeyA||keys.ArrowLeft)mx-=1;if(keys.KeyD||keys.ArrowRight)mx+=1}
  const len=Math.hypot(mx,mz);
  const inWater=hAt(PL.x,PL.z)<WATER-.3;
  const sp=(keys.ShiftLeft||keys.ShiftRight?7.2:4.2)*(inWater?.5:1);
  if(len){mx/=len;mz/=len;const s=Math.sin(PL.yaw),c=Math.cos(PL.yaw);
    PL.x+=(mx*c+mz*s)*sp*dt;PL.z+=(-mx*s+mz*c)*sp*dt;PL.bob+=dt*sp*1.6}
  PL.x=clamp(PL.x,-HALF+8,HALF-8);PL.z=clamp(PL.z,-HALF+8,HALF-8);
  for(const t of trees){const dx=PL.x-t.x,dz=PL.z-t.z,d=Math.hypot(dx,dz),r=t.r+.35;if(d<r&&d>0){PL.x=t.x+dx/d*r;PL.z=t.z+dz/d*r}}
  const gy=Math.max(hAt(PL.x,PL.z),WATER-1.2);
  PL.vy-=22*dt;PL.y+=PL.vy*dt;
  if(PL.y<=gy){PL.y=gy;PL.vy=0;PL.ground=true}else PL.ground=PL.y-gy<.05;
  if(!busy&&keys.Space&&PL.ground){PL.vy=7;PL.ground=false}
  const bobY=len&&PL.ground?Math.sin(PL.bob)*.05:0;
  cam.position.set(PL.x,PL.y+1.65+bobY,PL.z);cam.rotation.set(PL.pitch,PL.yaw,0);
  // 揮網動畫
  if(PL.swing>=0){PL.swing+=dt;const k=PL.swing/.42;
    const a=k<.35?-k/.35*1.1:-1.1+(k-.35)/.65*1.1;vm.rotation.set(a,-.25+Math.sin(k*Math.PI)*.25,k<.5?k*.6:.3-(k-.5)*.6);vm.position.set(.5-Math.sin(k*Math.PI)*.35,-.5+Math.sin(k*Math.PI)*.1,-.25-Math.sin(k*Math.PI)*.25);
    if(k>.3&&!PL.hitDone){PL.hitDone=true;trySwingHit()}
    if(k>=1){PL.swing=-1;vm.rotation.set(0,-.25,0);vm.position.set(.5,-.5,-.25)}}
  else{vm.position.y=-.5+(len?Math.sin(PL.bob*2)*.012:0);vm.position.x=.5+(len?Math.cos(PL.bob)*.01:0)}
  // 陽光跟著玩家，讓陰影保持清晰
  sun.position.set(PL.x+SUN_DIR.x*80,SUN_DIR.y*80,PL.z+SUN_DIR.z*80);sun.target.position.set(PL.x,0,PL.z);
}

/* ================= 綠鬣蜥（世界版） ================= */
const IGS=.5;
function spawnIg(near){
  const gold=Math.random()<.012*M.gold;
  let ty=TYPES[0];
  if(!gold){const tot=TYPES.reduce((a,t)=>a+t.w,0);let r=Math.random()*tot;for(const t of TYPES){if((r-=t.w)<0){ty=t;break}}}
  let x,z,k=0;
  do{const a=Math.random()*Math.PI*2,r=near?rnd(8,30):rnd(22,55);x=PL.x+Math.cos(a)*r;z=PL.z+Math.sin(a)*r;k++}while((Math.abs(x)>88||Math.abs(z)>88)&&k<20);
  const P=makeIg(ty,gold);
  const e=Object.assign(P,{ty,gold,x,z,hd:Math.random()*6,sp:(gold?4.5:rnd(1.4,2.2)),hp:gold?1:ty.hp,tx:x,tz:z,pause:rnd(0,2),ph:rnd(0,6),cap:-1,held:false,tgt:null,hit:0,dead:false,flee:0});
  e.g.scale.setScalar((gold?GOLD.s:ty.s)*IGS);
  e.g.traverse(m=>{if(m.isMesh)m.castShadow=true});
  scene.add(e.g);igs.push(e);return e;
}
function removeIg(e){scene.remove(e.g);e.dead=true}
function igY(e){const h=hAt(e.x,e.z);return h<WATER-.1?WATER-.12:h}
function updIg(e,dt,t){
  if(e.cap>=0){e.cap+=dt;if(e.net)e.net.scale.setScalar(Math.min(1,e.cap*5));if(e.cap>.35){e.g.position.y+=dt*3;e.g.scale.multiplyScalar(1-dt*2.2)}if(e.cap>.8)removeIg(e);animIg(e,dt,t,3);return}
  if(e.hit>0)e.hit-=dt;
  const pd=Math.hypot(e.x-PL.x,e.z-PL.z);
  if(pd>75){removeIg(e);if(e.tgt){e.tgt.tgtIg=null;e.tgt.state='idle'}return}
  if(e.held){animIg(e,dt,t,2.5);e.g.position.set(e.x,igY(e),e.z);return}
  let moving=false,sp=e.sp;
  if(started&&pd<(e.gold?12:6.5))e.flee=Math.max(e.flee,1.2);
  if(e.flee>0){e.flee-=dt;const a=Math.atan2(e.z-PL.z,e.x-PL.x)+Math.sin(t*2+e.ph)*.5;e.tx=e.x+Math.cos(a)*6;e.tz=e.z+Math.sin(a)*6;sp=e.sp*(e.ty===TYPES[3]?1.3:2);e.pause=0}
  if(e.pause>0)e.pause-=dt;
  else{const dx=e.tx-e.x,dz=e.tz-e.z,d=Math.hypot(dx,dz);
    if(d<.3){if(e.flee<=0){e.pause=rnd(1,4);const a=Math.random()*6;e.tx=e.x+Math.cos(a)*rnd(3,9);e.tz=e.z+Math.sin(a)*rnd(3,9)}}
    else{const want=Math.atan2(dz,dx);let dh=want-e.hd;dh=Math.atan2(Math.sin(dh),Math.cos(dh));e.hd+=clamp(dh,-dt*5,dt*5);
      const s=sp*(hAt(e.x,e.z)<WATER-.1?.6:1);e.x+=Math.cos(e.hd)*s*dt;e.z+=Math.sin(e.hd)*s*dt;moving=true;
      e.x=clamp(e.x,-90,90);e.z=clamp(e.z,-90,90);
      for(const tr of trees){const ddx=e.x-tr.x,ddz=e.z-tr.z,dd=Math.hypot(ddx,ddz);if(dd<tr.r+.2&&dd>0){e.x=tr.x+ddx/dd*(tr.r+.2);e.z=tr.z+ddz/dd*(tr.r+.2)}}}}
  e.g.position.set(e.x+(e.hit>0?rnd(-.04,.04):0),igY(e),e.z);e.g.rotation.y=-e.hd;
  animIg(e,dt,t,moving?(e.flee>0?2:1):0);
}
function animIg(e,dt,t,mode){
  e.ph+=dt*(mode===1?12:mode>=2?20:2);
  const w=mode?Math.sin(e.ph):0;
  e.legs[0].rotation.z=w*.6;e.legs[3].rotation.z=w*.6;e.legs[1].rotation.z=-w*.6;e.legs[2].rotation.z=-w*.6;
  const amp=mode===1?.22:mode>=2?.4:.08;
  e.tail.forEach((s,i)=>{s.rotation.y=Math.sin(e.ph*.5-i*.7)*amp});
  e.body.position.y=mode?Math.abs(Math.sin(e.ph))*.05:0;
  e.head.rotation.z=mode===0&&Math.sin(t*.7+e.ph)>.6?Math.abs(Math.sin(t*10))*.25:0;
  if(e.spark){e.spark.rotation.y+=dt*3;e.spark.position.y=2.2+Math.sin(t*4)*.2}
}
function capture(e){
  if(e.cap>=0)return;e.cap=0;e.held=false;
  if(e.tgt){e.tgt.tgtIg=null;e.tgt.state='idle';e.tgt=null}
  e.net=new T.Mesh(netGeo,NETM);e.net.position.y=.3;e.net.scale.setScalar(.01);e.g.add(e.net);
}

/* ================= 獵人（世界版） ================= */
const USCALE={vol:.78,pro:.78,dog:.7,night:.78,drone:.8,fence:1.2,lab:1.6,agency:1.3};
const USPEED={vol:2.8,pro:4.6,dog:6,night:3.4,drone:7,agency:6};
const UREACH={vol:2.2,pro:1.2,dog:1,night:2.2,drone:1};
let units=[],lastCatch={};
function fenceSpots(){const out=[];for(let i=0;i<6;i++){const x=PL0x+(i-2.5)*7;out.push([x,rivZ(x)+6.5])}return out}
const PL0x=0;
function syncUnits(){
  for(const h of HUNTERS){
    const want=Math.min(hn(h.id),h.cap),have=units.filter(u=>u.type===h.id);
    for(let i=have.length;i<want;i++){
      const u=MAKERS[h.id]();u.type=h.id;u.idx=i;u.cd=rnd(.5,2);u.state='idle';u.tgtIg=null;u.t=0;u.ph=rnd(0,6);
      u.g.scale.setScalar(USCALE[h.id]);u.speed=USPEED[h.id]||3;u.reach=UREACH[h.id]||1.5;
      if(h.id==='fence'){const [x,z]=fenceSpots()[i];u.x=x;u.z=z;u.hd=Math.atan2(rivZ(x+1)-rivZ(x),1)}
      else if(h.id==='lab'){u.x=14;u.z=rivZ(14)+20;u.hd=Math.PI*.8}
      else if(h.id==='agency'){u.a=i*2.1}
      else{const a=Math.random()*6;u.x=PL.x+Math.cos(a)*rnd(8,16);u.z=PL.z+Math.sin(a)*rnd(8,16);u.hd=rnd(0,6);u.hx=u.x;u.hz=u.z}
      u.y=h.id==='drone'?6:0;
      u.g.traverse(m=>{if(m.isMesh)m.castShadow=true});
      scene.add(u.g);units.push(u);
      if(!lastCatch[h.id])lastCatch[h.id]=performance.now();
    }
  }
}
function clearField(){igs.forEach(removeIg);igs=[];units.forEach(u=>{scene.remove(u.g);if(u.ring)scene.remove(u.ring)});units=[]}
function unitCatch(u,e){
  capture(e);
  const now=performance.now(),dtS=(now-lastCatch[u.type])/1000;lastCatch[u.type]=now;
  const v=(M.typeCps[u.type]||0)*M.bounty*dtS;
  if(v>0&&Math.hypot(e.x-PL.x,e.z-PL.z)<40)float('+'+fmt(v),e.g.position.clone().setY(e.g.position.y+1),'#c9f59b',16);
  if(Math.hypot(e.x-PL.x,e.z-PL.z)<25)sfx.unit();
}
const freeIgs=water=>igs.filter(e=>!e.dead&&e.cap<0&&!e.tgt&&!e.gold&&(water||hAt(e.x,e.z)>WATER));
function nearest(u,list,max){let best=null,bd=max||1e9;for(const e of list){const d=Math.hypot(e.x-u.x,e.z-u.z);if(d<bd){bd=d;best=e}}return best}
function turnTo(u,want,rate,dt){let dh=want-u.hd;dh=Math.atan2(Math.sin(dh),Math.cos(dh));u.hd+=clamp(dh,-dt*rate,dt*rate)}
function moveTo(u,tx,tz,sp,dt){
  const dx=tx-u.x,dz=tz-u.z,d=Math.hypot(dx,dz);if(d<.05)return d;
  turnTo(u,Math.atan2(dz,dx),6,dt);const s=Math.min(sp*dt,d);u.x+=Math.cos(u.hd)*s;u.z+=Math.sin(u.hd)*s;
  u.x=clamp(u.x,-90,90);u.z=clamp(u.z,-90,90);
  if(!u.fly)for(const tr of trees){const ddx=u.x-tr.x,ddz=u.z-tr.z,dd=Math.hypot(ddx,ddz),r=tr.r+.4;if(dd<r&&dd>0){u.x=tr.x+ddx/dd*r;u.z=tr.z+ddz/dd*r}}
  return d;
}
function walkAnim(u,dt,moving,fast){
  u.ph+=dt*(fast?14:9);const w=moving?Math.sin(u.ph):0;
  if(u.legs){if(u.legs.length===2){u.legs[0].rotation.z=w*.6;u.legs[1].rotation.z=-w*.6}else{u.legs[0].rotation.z=w*.7;u.legs[3].rotation.z=w*.7;u.legs[1].rotation.z=-w*.7;u.legs[2].rotation.z=-w*.7}}
  if(u.arms&&u.state!=='act'){u.arms[0].rotation.z=-w*.5;if(!u.netArm)u.arms[1].rotation.z=w*.5;else u.arms[1].rotation.z=1+w*.1}
  if(u.tl)u.tl.rotation.z=Math.sin(u.ph*1.5)*.5;
}
const gy=(x,z)=>Math.max(hAt(x,z),WATER-.5);
function updUnit(u,dt,t){
  const H=HUNTERS.find(h=>h.id===u.type);
  if(u.type==='fence'){
    u.cd-=dt;u.net.material.opacity=.55+.25*Math.sin(t*2+u.idx);
    if(u.cd<=0){u.cd=H.cd*rnd(.8,1.2);const e=nearest(u,igs.filter(e=>!e.dead&&e.cap<0&&!e.gold),9);if(e){if(e.tgt){e.tgt.tgtIg=null;e.tgt.state='idle';e.tgt=null}unitCatch(u,e);u.net.material.opacity=1}}
    u.g.position.set(u.x,gy(u.x,u.z),u.z);u.g.rotation.y=-u.hd;return;
  }
  if(u.type==='lab'){
    u.dish.rotation.y+=dt*1.2;u.cd-=dt;
    if(u.ring.visible){u.rt+=dt;const r=1+u.rt*22;u.ring.scale.set(r,r,r);u.ring.material.opacity=.6*(1-u.rt);if(u.rt>1)u.ring.visible=false}
    if(u.cd<=0){u.cd=H.cd;u.ring.visible=true;u.rt=0;u.ring.position.set(u.x,gy(u.x,u.z)+.3,u.z);
      igs.filter(e=>!e.dead&&e.cap<0&&!e.gold&&Math.hypot(e.x-u.x,e.z-u.z)<24).slice(0,3).forEach((e,i)=>setTimeout(()=>{if(!e.dead&&e.cap<0){if(e.tgt){e.tgt.tgtIg=null;e.tgt.state='idle';e.tgt=null}unitCatch(u,e)}},200+i*250))}
    u.g.position.set(u.x,gy(u.x,u.z),u.z);u.g.rotation.y=-u.hd;return;
  }
  if(u.type==='agency'){
    // 卡車繞著玩家附近的大圈巡邏
    u.a+=dt*.11;const cx=clamp(PL.x,-50,50),cz=clamp(PL.z,-50,50),R0=26;
    const tx=cx+Math.cos(u.a)*R0,tz=cz+Math.sin(u.a)*R0;
    moveTo(u,tx,tz,u.speed*1.3,dt);
    u.wheels.forEach(w=>w.rotation.y+=dt*8);const on=Math.sin(t*10)>0;u.lights[0].visible=on;u.lights[1].visible=!on;
    u.cd-=dt;if(u.cd<=0){const e=nearest(u,igs.filter(e=>!e.dead&&e.cap<0&&!e.gold),5);if(e){u.cd=H.cd;if(e.tgt){e.tgt.tgtIg=null;e.tgt.state='idle';e.tgt=null}unitCatch(u,e)}}
    u.g.position.set(u.x,gy(u.x,u.z),u.z);u.g.rotation.y=-u.hd;return;
  }
  let moving=false;
  const far=Math.hypot(u.x-PL.x,u.z-PL.z);
  if(far>45&&u.state==='idle'){const a=Math.random()*6;u.x=PL.x+Math.cos(a)*30;u.z=PL.z+Math.sin(a)*30}
  if(u.state==='idle'){
    u.cd-=dt;
    if(u.wt===undefined||u.wt<=0||Math.hypot(u.hx-u.x,u.hz-u.z)<.4){const a=Math.random()*6;u.hx=PL.x+Math.cos(a)*rnd(6,20);u.hz=PL.z+Math.sin(a)*rnd(6,20);u.wt=rnd(2,5)}
    u.wt-=dt;if(moveTo(u,u.hx,u.hz,u.speed*.4,dt)>.3)moving=true;
    if(u.cd<=0){const e=nearest(u,freeIgs(u.fly),30);if(e){u.tgtIg=e;e.tgt=u;u.state='chase'}else u.cd=.5}
  }else if(u.state==='chase'){
    const e=u.tgtIg;
    if(!e||e.dead||e.cap>=0){u.state='idle';u.tgtIg=null;u.cd=.3}
    else{const d=moveTo(u,e.x,e.z,u.speed,dt);moving=true;if(d<u.reach+.4){u.state='act';u.t=0;e.held=true}}
  }else if(u.state==='act'){
    u.t+=dt;const e=u.tgtIg,k=u.t/.6;
    if(e&&!e.dead&&e.cap<0)turnTo(u,Math.atan2(e.z-u.z,e.x-u.x),8,dt);
    if(u.netArm)u.netArm.rotation.z=k<.5?1+k*3.2:2.6-(k-.5)*4.4;
    else if(u.arms){u.arms[0].rotation.z=u.arms[1].rotation.z=1.2+Math.sin(k*Math.PI)*.4;u.torso.rotation.z=-Math.sin(k*Math.PI)*.35}
    else if(u.torso)u.torso.rotation.z=-Math.sin(k*Math.PI)*.5;
    if(u.fly){u.y=6-Math.sin(Math.min(k,1)*Math.PI)*4;u.beam.visible=true}
    if(u.t>=.6){if(e&&!e.dead&&e.cap<0)unitCatch(u,e);u.state='idle';u.tgtIg=null;u.cd=H.cd*rnd(.8,1.2);if(u.torso)u.torso.rotation.z=0;if(u.fly)u.beam.visible=false}
  }
  if(u.fly){u.rot.forEach(r=>r.rotation.y+=dt*40);if(u.state!=='act')u.y+=(6+Math.sin(t*2+u.idx)*.3-u.y)*dt*3}
  walkAnim(u,dt,moving,u.state==='chase');
  u.g.position.set(u.x,(u.fly?u.y:0)+gy(u.x,u.z),u.z);u.g.rotation.y=-u.hd;
  if(u.fly)u.g.rotation.z=moving&&u.state!=='act'?-.12:0;
}

/* ================= 輸入 ================= */
function lock(){if(!menuOpen){try{const p=cv.requestPointerLock();if(p&&p.catch)p.catch(()=>{})}catch(e){}}}
document.addEventListener('pointerlockchange',()=>{locked=document.pointerLockElement===cv;
  $('#pause').classList.toggle('on',!locked&&!menuOpen&&started);$('#cross').style.display=locked?'':'none'});
cv.addEventListener('mousedown',ev=>{ac();if(!locked){lock();return}if(ev.button!==0)return;if(dq){advance();return}swing()});
document.addEventListener('mousemove',ev=>{if(!locked)return;const s=.0022*(S.opt.sens||1);PL.yaw-=ev.movementX*s;PL.pitch=clamp(PL.pitch-ev.movementY*s,-1.45,1.45)});
addEventListener('keydown',ev=>{
  keys[ev.code]=true;
  if(ev.code==='Tab'||ev.code==='KeyE'){ev.preventDefault();if(started)toggleMenu()}
  if(ev.code==='Space'&&locked)ev.preventDefault();
});
addEventListener('keyup',ev=>{keys[ev.code]=false});
addEventListener('blur',()=>{for(const k in keys)keys[k]=false});
function toggleMenu(force){
  menuOpen=force!==undefined?force:!menuOpen;
  $('#menu').classList.toggle('on',menuOpen);
  if(menuOpen){if(document.pointerLockElement)document.exitPointerLock();$('#pause').classList.remove('on');build()}
  else lock();
}
function toggleMin(){}
$('#mClose').onclick=()=>toggleMenu(false);
$('#pause').onclick=()=>lock();
$('#start').onclick=()=>{ac();started=true;$('#title').classList.remove('on');lock();setTimeout(checkStory,400)};
$('#bSet').onclick=()=>{setLabels();$('#set').classList.add('on')};
function setLabels(){$('#oSnd').textContent=S.opt.snd?'開':'關';$('#oShd').textContent=S.opt.shd?'高':'低';$('#oSens').value=S.opt.sens||1}
$('#oClose').onclick=()=>$('#set').classList.remove('on');
$('#oSnd').onclick=()=>{S.opt.snd=S.opt.snd?0:1;setLabels();ac();sfx.buy()};
$('#oShd').onclick=()=>{S.opt.shd=S.opt.shd?0:1;setLabels();applyQuality()};
$('#oSens').oninput=ev=>{S.opt.sens=+ev.target.value};
$('#oWipe').onclick=ev=>arm(ev.target,'再按一次，確定清除全部',()=>{const opt=S.opt;S=fresh();S.opt=opt;save();location.reload()});
