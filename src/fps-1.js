/* ================= 渲染器（第一人稱） ================= */
T.ColorManagement.legacyMode=false;
const cv=$('#cv');
const R=new T.WebGLRenderer({canvas:cv,antialias:true,powerPreference:'high-performance'});
R.outputEncoding=T.sRGBEncoding;R.toneMapping=T.ACESFilmicToneMapping;R.toneMappingExposure=.95;
R.shadowMap.enabled=true;R.shadowMap.type=T.PCFSoftShadowMap;
const scene=new T.Scene();
const cam=new T.PerspectiveCamera(72,1,.05,700);cam.rotation.order='YXZ';scene.add(cam);
const hemi=new T.HemisphereLight(0xdff2ff,0x5a7a3a,.55);scene.add(hemi);
const sun=new T.DirectionalLight(0xfff0d0,1.7);sun.castShadow=true;
sun.shadow.mapSize.set(4096,4096);Object.assign(sun.shadow.camera,{left:-45,right:45,top:45,bottom:-45,near:1,far:200});
sun.shadow.bias=-.0004;sun.shadow.normalBias=.04;scene.add(sun);scene.add(sun.target);
const SUN_DIR=new T.Vector3(.55,.75,.35).normalize();
function applyQuality(){R.setPixelRatio(S.opt.shd?Math.min(devicePixelRatio||1,2):1);sun.castShadow=!!S.opt.shd;resize()}
function resize(){const w=innerWidth,h=innerHeight;R.setSize(w,h,false);cam.aspect=w/h;cam.updateProjectionMatrix()}
addEventListener('resize',resize);
