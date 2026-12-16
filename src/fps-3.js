/* ================= 主迴圈 ================= */
calc();buildStatic();buildWorld();applyQuality();syncUnits();
for(let i=0;i<10;i++)spawnIg(true);
{
  const away=Math.min((Date.now()-(S.t||Date.now()))/1000,8*3600);
  if(away>30&&M.mps>0){const v=M.mps*away*.5;earn(v);S.caught+=M.cps*away*.5;if(!S.endless)S.pop=Math.max(0,S.pop-M.cps*away*.5);
    setTimeout(()=>toast('你離開的期間，獵人捕獲了 '+fmt(M.cps*away*.5)+' 隻，賺得 '+fmt(v)+' 賞金'),600)}
}
build();
$('#load').remove();
let spawnAcc=0,last=performance.now(),uiT=0,achT=0,saveT=0,clock=0;
function loop(now){
  const real=Math.min((now-last)/1000,3600);last=now;
  if(M.mps>0){earn(M.mps*real);S.caught+=M.cps*real;if(!S.endless)S.pop=Math.max(0,S.pop-M.cps*real)}
  if(started)S.play+=real;
  const dt=Math.min(real,.05);clock+=dt;gTime.value=clock;
  const vis=units.filter(u=>u.type!=='lab').length;
  const live=igs.filter(e=>e.cap<0&&!e.dead).length;
  const frac=S.endless?.5:S.pop/AREAS[S.area].pop;
  const cap=S.pop<1&&!S.endless?0:Math.max(2,Math.ceil((14+M.max*2+Math.min(vis*2,36))*(.3+.7*Math.min(1,frac))));
  spawnAcc+=dt*(M.spawn/1.2+vis*.3);
  while(spawnAcc>=1){spawnAcc-=1;if(live<cap)spawnIg(false)}
  updPlayer(dt);
  for(const e of igs)updIg(e,dt,clock);
  igs=igs.filter(e=>!e.dead);
  for(const u of units)updUnit(u,dt,clock);
  scene.traverse(o=>{if(o.name==='cloud'){o.position.x+=dt*o.userData.v;if(o.position.x>250)o.position.x=-250}});
  const sky=scene.getObjectByName('sky');if(sky)sky.position.copy(cam.position);
  R.render(scene,cam);updFloats(dt);
  uiT+=real;achT+=real;saveT+=real;
  if(uiT>.2){uiT=0;if(M.trap)calc();refresh()}
  if(achT>.5){achT=0;checkAch();if(started)checkStory();checkTips()}
  if(saveT>5){saveT=0;save()}
  requestAnimationFrame(loop);
}
requestAnimationFrame(loop);
addEventListener('visibilitychange',()=>{if(document.hidden)save()});
addEventListener('pagehide',save);
window.__ig={S:()=>S,igs:()=>igs,units:()=>units,cam,PL,start:()=>{started=true;$('#title').classList.remove('on')},swing,toggleMenu};
})();
