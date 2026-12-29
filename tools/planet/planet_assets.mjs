// Gezegenin nesne üreticileri (ağaç, çalı, kaya, mezar, sokak eşyası, eski binalar, Viktorya evleri): kullanıcının
// "Neogotik Gezegen" editöründen (claude.ai artifact R8DgVTkJEU3h31GE9iVirQ) KELİMESİ KELİMESİNE kopyalandı (editörün
// 0, 2, 3, 4, 4b ve 4c bölümleri; 4c: Viktorya yapı üreticisi VIC, konak / sıra ev / kır evi / kilise / şapel). Değiştirme: Godot'daki nesneler editördekilerle aynı çıksın.
// Node'da çalışsın diye yalnızca başa eklenenler var: THREE ve mergeGeometries içe aktarımı, <canvas> yerine
// mini_canvas.mjs (document.createElement taklidi). Tarayıcıya özgü $ / toast satırları alınmadı.
// Bir de kancalar (HOOKS): boşken hiçbir şeyi değiştirmez; facades.mjs doldurunca pencere, kapı, köşe taşı gibi ayrıntılar oradan çizilir.
import * as THREE from 'three';
import {mergeGeometries} from 'three/addons/utils/BufferGeometryUtils.js';
import {MiniCanvas} from './mini_canvas.mjs';
const document = {createElement: () => new MiniCanvas()};
const HOOKS = {};

function mulberry32(a){return function(){a|=0;a=a+0x6D2B79F5|0;let t=Math.imul(a^a>>>15,1|a);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296}}
function hash2(i,j,k=0){let h=(Math.imul(i|0,374761393)+Math.imul(j|0,668265263)+Math.imul(k|0,2246822519))|0;h=Math.imul(h^(h>>>13),1274126177);return (h^(h>>>16))>>>0}
const pick=(r,a)=>a[Math.floor(r()*a.length)];
const clamp=(v,a,b)=>Math.max(a,Math.min(b,v));
const lerp=(a,b,t)=>a+(b-a)*t;
const V=(x,y,z)=>new THREE.Vector3(x,y,z);
function vnoise(x,y,seed){const xi=Math.floor(x),yi=Math.floor(y),xf=x-xi,yf=y-yi;const h=(a,b)=>hash2(a,b,seed)/4294967296;const s=t=>t*t*(3-2*t);const u=s(xf),v=s(yf);return (h(xi,yi)*(1-u)+h(xi+1,yi)*u)*(1-v)+(h(xi,yi+1)*(1-u)+h(xi+1,yi+1)*u)*v}
function fbm(x,y,seed){return vnoise(x,y,seed)*.6+vnoise(x*2.1,y*2.1,seed+7)*.3+vnoise(x*4.3,y*4.3,seed+13)*.1}

// =====================================================================
// 2) DOKULAR & MALZEMELER
// =====================================================================
function canvasTex(size,draw){const c=document.createElement('canvas');c.width=c.height=size;const g=c.getContext('2d');draw(g,size);const t=new THREE.CanvasTexture(c);t.wrapS=t.wrapT=THREE.RepeatWrapping;t.colorSpace=THREE.SRGBColorSpace;t.anisotropy=8;return t}
const TEX={
  brick:canvasTex(256,(g,s)=>{const r=mulberry32(11);g.fillStyle='#a49c90';g.fillRect(0,0,s,s);for(let row=0;row<16;row++){const off=row%2?32:0;for(let k=-1;k<5;k++){const v=185+r()*55|0,band=row%8===5?.62:1;g.fillStyle=`rgb(${v*band|0},${(v-12)*band|0},${(v-22)*band|0})`;g.fillRect(k*64+off+1,row*16+1,62,14);for(let q=0;q<6;q++){g.fillStyle=`rgba(0,0,0,${r()*.12})`;g.fillRect(k*64+off+r()*60,row*16+1+r()*12,3,2)}}}}),
  stone:canvasTex(256,(g,s)=>{const r=mulberry32(5);g.fillStyle='#8c867c';g.fillRect(0,0,s,s);for(let row=0;row<4;row++){let x=-(r()*40|0);while(x<s){const w=50+r()*60|0,v=180+r()*50|0;g.fillStyle=`rgb(${v},${v-4},${v-12})`;g.fillRect(x+2,row*64+2,w-3,60);for(let q=0;q<14;q++){g.fillStyle=`rgba(${r()<.5?0:255},${r()<.5?0:255},0,${r()*.06})`;g.fillRect(x+r()*w,row*64+r()*60,4,3)}x+=w}}}),
  slate:canvasTex(256,(g,s)=>{const r=mulberry32(9);g.fillStyle='#4c4c50';g.fillRect(0,0,s,s);for(let row=0;row<8;row++){const off=row%2?16:0,fish=row===3||row===4;for(let k=-1;k<9;k++){const v=150+r()*60|0;g.fillStyle=`rgb(${v},${v},${v+6})`;const x=k*32+off+1,y=row*32;g.beginPath();if(fish){g.moveTo(x,y);g.lineTo(x+30,y);g.lineTo(x+30,y+18);g.arc(x+15,y+18,15,0,Math.PI);}else g.rect(x,y,30,31);g.fill()}}}),
  stain:canvasTex(128,(g,s)=>{const r=mulberry32(21);g.fillStyle='#1a1410';g.fillRect(0,0,s,s);const C=['#9a2a22','#284a9a','#d8a838','#2f7a46','#6a2f7a','#c5622a','#3a6aa8'];for(let y=0;y<s;y+=16)for(let x=0;x<s;x+=16){g.fillStyle=pick(r,C);g.fillRect(x+2,y+2,12,12);g.fillStyle='rgba(255,255,255,.12)';g.fillRect(x+3,y+3,4,3)}}),
};
const LEAFMAT_NAMES=['lvOak','lvOak2','lvMaple','lvMaple2','lvBirch','lvBirch2'];
function mat(o){const m=new THREE.MeshStandardMaterial({color:o.c||'#ffffff',roughness:o.ro??.9,metalness:o.me??0,map:o.map||null,flatShading:!!o.flat,side:o.side||THREE.FrontSide});
  if(o.em){m.emissive=new THREE.Color(o.em);m.emissiveIntensity=o.ei??1;if(o.emap)m.emissiveMap=o.map}
  m.userData={ts:o.ts||1,uv:o.uv||'box',ns:!!o.ns};return m}
const DS=THREE.DoubleSide;
const MATS={
  brick:mat({c:'#b8705a',map:TEX.brick}), brickY:mat({c:'#cdb58c',map:TEX.brick}), brickD:mat({c:'#7a5144',map:TEX.brick}),
  stone:mat({c:'#c2b8a8',map:TEX.stone,ts:1.8}), stoneD:mat({c:'#77716a',map:TEX.stone,ts:1.8}), graveS:mat({c:'#9c988e',map:TEX.stone,ts:1.1}),
  slate:mat({c:'#8a92a2',map:TEX.slate,ts:1.1,uv:'roof',side:DS}), slateD:mat({c:'#666b78',map:TEX.slate,ts:1.1,uv:'roof',side:DS}),
  trim:mat({c:'#dccfb8',ro:.7,side:DS}), trimD:mat({c:'#2b2b2c',ro:.6,side:DS}), trimG:mat({c:'#2e4636',ro:.65,side:DS}),
  wood:mat({c:'#5a3f2c'}), door:mat({c:'#5e211d',ro:.6}), doorG:mat({c:'#223a2c',ro:.6}),
  iron:mat({c:'#1d1d20',ro:.45,me:.6}), gold:mat({c:'#c09a46',ro:.35,me:.8}), pot:mat({c:'#9b5a3c'}),
  glassLit:mat({c:'#3a2412',ro:.25,em:'#ffad5c',ei:.5}), glassDark:mat({c:'#14171e',ro:.15,me:.4}),
  stain:mat({c:'#ffffff',map:TEX.stain,ts:.9,ro:.3,em:'#ffffff',ei:.3,emap:true}),
  lampGlow:mat({c:'#ffe2a8',em:'#ffc46b',ei:1,ns:true}), clock:mat({c:'#efe6cf',em:'#ffe0a0',ei:.1}),
  lhRed:mat({c:'#8e2b22',ro:.6}),
  bark:mat({c:'#4c3a2c',ro:1}), birch:mat({c:'#dcd6ca',ro:.95}), statue:mat({c:'#cfccc2',ro:.85}),
  rock:mat({c:'#7d786f',flat:true}), water:mat({c:'#26342f',ro:.08,me:.3}), pumpkin:mat({c:'#d4681c',ro:.55}), stem:mat({c:'#4c5a2a'}),
  lvOak:mat({c:'#c0621c',flat:true}), lvOak2:mat({c:'#dc8a2c',flat:true}), lvMaple:mat({c:'#b02e1c',flat:true}), lvMaple2:mat({c:'#d6521e',flat:true}),
  lvBirch:mat({c:'#d8a628',flat:true}), lvBirch2:mat({c:'#ecc54c',flat:true}), lvYew:mat({c:'#2a3a29',flat:true}), lvYew2:mat({c:'#3a4b31',flat:true}),
  lvBush:mat({c:'#8e3a20',flat:true}), lvBush2:mat({c:'#ab762a',flat:true}), beech:mat({c:'#8c4e24',flat:true}), dead:mat({c:'#6b4a2c',flat:true}),
};

// =====================================================================
// 3) KİT
// =====================================================================
const _e=new THREE.Euler(),_q=new THREE.Quaternion(),_p=new THREE.Vector3(),_s=new THREE.Vector3();
function M(x=0,y=0,z=0,ry=0,rx=0,rz=0,sx=1,sy=1,sz=1){_e.set(rx,ry,rz,'YXZ');_q.setFromEuler(_e);return new THREE.Matrix4().compose(_p.set(x,y,z),_q,_s.set(sx,sy,sz))}
function autoUV(g,ts,mode){const p=g.attributes.position,n=g.attributes.normal,uv=new Float32Array(p.count*2);
  for(let i=0;i<p.count;i++){const x=p.getX(i),y=p.getY(i),z=p.getZ(i),nx=n.getX(i),ny=n.getY(i),nz=n.getZ(i),ax=Math.abs(nx),ay=Math.abs(ny),az=Math.abs(nz);let u,v;
    if(mode==='roof'&&ay<.97){const hl=Math.hypot(nx,nz)||1;u=x*(-nz/hl)+z*(nx/hl);v=y*1.35}
    else if(ay>=ax&&ay>=az){u=x;v=z}else if(ax>=az){u=z;v=y}else{u=x;v=y}
    uv[i*2]=u/ts;uv[i*2+1]=v/ts}
  g.setAttribute('uv',new THREE.BufferAttribute(uv,2))}
class Kit{
  constructor(){this.parts=new Map();this.T=new THREE.Matrix4()}
  with(m,fn){const p=this.T;this.T=p.clone().multiply(m);fn();this.T=p}
  add(geo,mk,m){const g=geo.index?geo.toNonIndexed():geo;if(geo.index)geo.dispose();
    const mm=this.T.clone();if(m)mm.multiply(m);g.applyMatrix4(mm);
    const keepUV=MATS[mk].userData.uv==='keep';for(const a of Object.keys(g.attributes))if(a!=='position'&&a!=='normal'&&!(keepUV&&a==='uv'))g.deleteAttribute(a);
    if(!g.attributes.normal)g.computeVertexNormals();g.clearGroups();
    const u=MATS[mk].userData;if(!keepUV)autoUV(g,u.ts,u.uv);
    if(!this.parts.has(mk))this.parts.set(mk,[]);this.parts.get(mk).push(g)}
  build(){const grp=new THREE.Group();for(const [mk,list] of this.parts){const geo=mergeGeometries(list,false);list.forEach(g=>g.dispose());geo.computeBoundingSphere();geo.computeBoundingBox();
    const me=new THREE.Mesh(geo,MATS[mk]);me.castShadow=!MATS[mk].userData.ns;me.receiveShadow=true;grp.add(me)}return grp}
}
const BX=(w,h,d)=>new THREE.BoxGeometry(w,h,d);
function B(k,m,x,y,z,w,h,d,ry=0){k.add(BX(w,h,d),m,M(x,y+h/2,z,ry))}
function CY(k,m,x,y,z,rt,rb,h,s=8,ry=0){k.add(new THREE.CylinderGeometry(rt,rb,h,s),m,M(x,y+h/2,z,ry))}
function CO(k,m,x,y,z,r,h,s=8,ry=0){k.add(new THREE.ConeGeometry(r,h,s),m,M(x,y+h/2,z,ry))}
function SP(k,m,x,y,z,r,sy=1){k.add(new THREE.SphereGeometry(r,10,7),m,M(x,y,z,0,0,0,1,sy,1))}
const _up=new THREE.Vector3(0,1,0);
function limb(k,m,a,b,r0,r1,s=6){const d=new THREE.Vector3().subVectors(b,a),L=d.length();const q=new THREE.Quaternion().setFromUnitVectors(_up,d.normalize());
  const mid=new THREE.Vector3().addVectors(a,b).multiplyScalar(.5);k.add(new THREE.CylinderGeometry(r1,r0,L,s),m,new THREE.Matrix4().compose(mid,q,new THREE.Vector3(1,1,1)))}
let LITE=false;
function blob(k,m,x,y,z,r,sy=1,det=1,seed=0){const g=new THREE.IcosahedronGeometry(r,LITE?0:det),p=g.attributes.position;
  for(let i=0;i<p.count;i++){const X=p.getX(i),Y=p.getY(i),Z=p.getZ(i);const f=1+(hash2(Math.round(X*97)+seed,Math.round(Y*89),Math.round(Z*83))/4294967296-.5)*.42;p.setXYZ(i,X*f,Y*f*sy,Z*f)}
  g.computeVertexNormals();k.add(g,m,M(x,y,z))}
// sivri (lanset) kemer çizimi
function arch(p,w,h,yo=0,xo=0){const sh=Math.max(0,h-.866*w);p.moveTo(xo-w/2,yo);p.lineTo(xo+w/2,yo);p.lineTo(xo+w/2,yo+sh);p.absarc(xo-w/2,yo+sh,w,0,Math.PI/3,false);p.absarc(xo+w/2,yo+sh,w,2*Math.PI/3,Math.PI,false);p.lineTo(xo-w/2,yo);return p}
function win(k,x,y,z,ry,w,h,o={}){if(HOOKS.win)return HOOKS.win(k,x,y,z,ry,w,h,o);const f=o.f??.09,fr=o.frame||'stone';
  k.with(M(x,y,z,ry),()=>{const outer=arch(new THREE.Shape(),w+2*f,h+1.6*f,-f);outer.holes.push(arch(new THREE.Path(),w,h,0));
    k.add(new THREE.ExtrudeGeometry(outer,{depth:.12,bevelEnabled:false,curveSegments:5}),fr);
    if(!o.open)k.add(new THREE.ShapeGeometry(arch(new THREE.Shape(),w,h,0),5),o.glass||'glassDark',M(0,0,.03));
    const sh=Math.max(0,h-.866*w);
    if(!o.door){if(w>.55){const mh=sh+.866*w*.7;k.add(BX(.05,mh,.05),fr,M(0,mh/2,.05))}
      if(h>1.3)k.add(BX(w,.05,.05),fr,M(0,sh*.55,.05));k.add(BX(w+.32,.08,.22),fr,M(0,-f-.04,.09))}
    else{k.add(BX(w*.75,.05,.03),'iron',M(0,h*.25,.05));k.add(BX(w*.75,.05,.03),'iron',M(0,h*.62,.05))}})}
function door(k,x,y,z,ry,w,h,m='door'){win(k,x,y,z,ry,w,h,{glass:m,door:true,f:.15})}
function rose(k,x,y,z,ry,R){if(HOOKS.rose)return HOOKS.rose(k,x,y,z,ry,R);k.with(M(x,y,z,ry),()=>{const s=new THREE.Shape();s.absarc(0,0,R+.16,0,Math.PI*2,false);const hp=new THREE.Path();hp.absarc(0,0,R,0,Math.PI*2,true);s.holes.push(hp);
  k.add(new THREE.ExtrudeGeometry(s,{depth:.14,bevelEnabled:false,curveSegments:24}),'stone');k.add(new THREE.CircleGeometry(R,24),'stain',M(0,0,.03));
  for(let a=0;a<8;a++)k.add(BX(.06,R*2,.05),'stone',M(0,0,.07,0,0,a*Math.PI/8));k.add(new THREE.CylinderGeometry(R*.22,R*.22,.1,12),'stone',M(0,0,.08,0,Math.PI/2))})}
function roofGeo(w,d,rise,ov){const hw=w/2+ov,dr=ov*rise/(w/2),hd=d/2,P=[];const q=(a,b,c,e)=>P.push(...a,...b,...c,...a,...c,...e);
  q([-hw,-dr,hd],[0,rise,hd],[0,rise,-hd],[-hw,-dr,-hd]);q([hw,-dr,-hd],[0,rise,-hd],[0,rise,hd],[hw,-dr,hd]);
  const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(P,3));g.computeVertexNormals();return g}
function triGeo(w,h){const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute([-w/2,0,0,w/2,0,0,0,h,0],3));g.computeVertexNormals();return g}
// beşik çatı: mahya yerel z boyunca; süslü saçak tahtaları, alem, demir mahya süsü
function gable(k,o){const {x=0,y,z=0,w,d,rise,ry=0,ov=.32,ovz=.32,wall=null,roof='slate',trim='trim',front=true,back=true,crest=true,fin=true,fancy=false}=o;
  k.with(M(x,y,z,ry),()=>{k.add(roofGeo(w,d+2*ovz,rise,ov),roof);
    const hw=w/2+ov,dr=ov*rise/(w/2),a=Math.atan2(rise+dr,hw),L=Math.hypot(hw,rise+dr);
    for(const s of[-1,1])k.add(BX(.07,.2,d+2*ovz),trim,M(s*hw,-dr-.08,0));
    const ends=[];if(front)ends.push(1);if(back)ends.push(-1);
    for(const s of ends){if(wall)k.add(triGeo(w,rise),wall,M(0,0,s*d/2,s>0?0:Math.PI));
      const ez=s*(d/2+ovz-.03);
      for(const sx of[-1,1]){k.add(BX(L,.24,.06),trim,M(sx*hw/2,(rise-dr)/2-.12,ez,0,0,-sx*a));
        if(fancy){const n=Math.floor(L/.42);for(let i=1;i<n;i++){const t=i/n;k.add(new THREE.ConeGeometry(.045,.2,4),trim,M(sx*hw*(1-t),-dr+(rise+dr)*t-.34,ez,0,Math.PI))}}}
      if(fin){k.add(BX(.09,.8,.09),trim,M(0,rise+.25,ez));k.add(new THREE.ConeGeometry(.1,.34,4),trim,M(0,rise+.82,ez,Math.PI/4));k.add(new THREE.ConeGeometry(.07,.4,4),trim,M(0,rise-.45,ez,Math.PI/4,Math.PI))}}
    if(crest){const len=d+2*ovz-.3;k.add(BX(.05,.05,len),'iron',M(0,rise+.04,0));const n=Math.floor(len/.3);for(let i=0;i<=n;i++)k.add(BX(.025,.22,.025),'iron',M(0,rise+.14,-len/2+i*len/n))}})}
function chimney(k,x,y,z,h,m='brick'){B(k,m,x,y,z,.75,h,.95);B(k,'stoneD',x,y+h,z,.95,.16,1.15);CY(k,'pot',x-.17,y+h+.16,z,.1,.13,.55);CY(k,'pot',x+.17,y+h+.16,z,.1,.13,.42)}
function plinth(k,x,z,w,d,top=.6){B(k,'stoneD',x,-2.5,z,w+.14,2.5+top,d+.14)}
function buttress(k,x,z,ry,h,m='stone',pin=false){k.with(M(x,0,z,ry),()=>{B(k,m,0,-2,.42,.55,h*.58+2,.84);B(k,m,0,h*.58,.28,.46,h*.3,.56);k.add(BX(.5,.14,.72),'stoneD',M(0,h*.88+.08,.22,0,-.5));
  if(pin){B(k,m,0,h*.88,.12,.3,.75,.3);CO(k,'stone',0,h*.88+.75,.12,.24,1.0,4,Math.PI/4)}})}
function faces(bx,bz,w,d){return[{cx:bx,cz:bz+d/2,ry:0,L:w},{cx:bx,cz:bz-d/2,ry:Math.PI,L:w},{cx:bx+w/2,cz:bz,ry:Math.PI/2,L:d},{cx:bx-w/2,cz:bz,ry:-Math.PI/2,L:d}]}

// =====================================================================
// 4) VARLIKLAR
// =====================================================================
function bManor(r){const k=new Kit();const W=pick(r,['brick','brick','brickY','stone']),Tm=pick(r,['trim','trimD','trimG']),Rf=pick(r,['slate','slate','slateD']),lit=.3+r()*.4,L=()=>r()<lit?'glassLit':'glassDark';
  const fh=3.1,base=.6,wh=base+2*fh,tower=r()<.75;
  plinth(k,0,-.8,7.2,5,base);B(k,W,0,base,-.8,7.2,2*fh,5);B(k,'stoneD',0,base+fh-.08,-.8,7.32,.16,5.12);
  gable(k,{x:0,y:wh,z:-.8,w:5,d:7.2,rise:4.2,ry:Math.PI/2,wall:W,roof:Rf,trim:Tm,fancy:true});
  plinth(k,-1.6,1.6,3.2,3,base);B(k,W,-1.6,base,1.6,3.2,2*fh,3);B(k,'stoneD',-1.6,base+fh-.08,1.6,3.32,.16,3.12);
  gable(k,{x:-1.6,y:wh,z:1.6,w:3.2,d:3,rise:3.3,wall:W,roof:Rf,trim:Tm,back:false,fancy:true});
  for(let f=0;f<2;f++)for(const dx of[-.48,.48])win(k,-1.6+dx,base+.8+f*fh,3.1,0,.6,1.75,{glass:L()});
  win(k,-1.6,wh+.5,3.1,0,.55,1.1,{glass:L()});
  if(tower){const tx=2.6,tz=1.2,s=2.3,th=wh+2.6;plinth(k,tx,tz,s,s,base);B(k,W,tx,base,tz,s,th-base,s);B(k,Tm,tx,th-.05,tz,s+.3,.22,s+.3);
    if(r()<.5)CO(k,Rf,tx,th+.15,tz,1.8,4.8,4,Math.PI/4);else CO(k,Rf,tx,th+.15,tz,1.6,5.2,8,Math.PI/8);
    B(k,'iron',tx,th+4.9,tz,.06,1.1,.06);CO(k,'gold',tx,th+5.9,tz,.1,.4,6);
    for(let f=0;f<3;f++){win(k,tx,base+.8+f*fh,tz+s/2,0,.6,1.6,{glass:L()});win(k,tx+s/2,base+.8+f*fh,tz,Math.PI/2,.6,1.6,{glass:L()})}}
  else{B(k,W,2.65,base,2.15,1.7,fh-.2,.9);B(k,Rf,2.65,base+fh-.2,2.2,1.9,.22,1.1);win(k,2.65,base+.7,2.6,0,.6,1.6,{glass:L()});win(k,2.65,base+fh+.8,1.7,0,.6,1.7,{glass:L()})}
  const px=.75;door(k,px,base,1.7,0,1.0,2.3,pick(r,['door','doorG']));B(k,'stoneD',px,0,2.35,1.5,base,1.3);
  for(const dx of[-.65,.65])B(k,Tm,px+dx,base,2.85,.1,2.5,.1);
  gable(k,{x:px,y:base+2.5,z:2.35,w:1.5,d:1.1,rise:1.0,roof:Rf,trim:Tm,back:false,crest:false,fancy:true,ov:.14,ovz:.12});
  win(k,px,base+fh+.8,1.7,0,.6,1.7,{glass:L()});
  for(let f=0;f<2;f++){for(const o of[-2.4,0,2.4])win(k,o,base+.8+f*fh,-3.3,Math.PI,.6,1.75,{glass:L()});
    win(k,3.6,base+.8+f*fh,-2,Math.PI/2,.6,1.75,{glass:L()});if(!tower)win(k,3.6,base+.8+f*fh,.4,Math.PI/2,.6,1.75,{glass:L()});
    for(const zz of[-2,.4])win(k,-3.6,base+.8+f*fh,zz,-Math.PI/2,.6,1.75,{glass:L()})}
  win(k,3.6,wh+.7,-.8,Math.PI/2,.6,1.3,{glass:L()});win(k,-3.6,wh+.7,-.8,-Math.PI/2,.6,1.3,{glass:L()});
  const cm=W==='stone'?'stone':W;chimney(k,-2.3,wh+1.2,-1.9,4.4,cm);chimney(k,1.4,wh+2,-.2,3.8,cm);
  return k.build()}

function bChurch(r){const k=new Kit();const W=pick(r,['stone','stone','brickD']),BW=W==='brickD'?'stone':W;const wh=7.2,z0=-5,z1=6.4,nd=z1-z0,nc=(z0+z1)/2;
  plinth(k,0,nc,7,nd,.3);B(k,W,0,.3,nc,7,wh-.3,nd);
  gable(k,{x:0,y:wh,z:nc,w:7,d:nd,rise:6,wall:W,roof:'slate',trim:'stoneD',fin:false,ovz:.25});
  for(let z=z0+.9;z<z1-.4;z+=2.3){for(const s of[-1,1]){if(s<0&&z>3.3)continue;buttress(k,s*3.5,z,s*Math.PI/2,wh,BW,true)}
    for(const s of[-1,1]){const wz=z+1.15;if(wz>z1-.6||(s<0&&wz>3.3))continue;win(k,s*3.5,1.7,wz,s*Math.PI/2,1.0,3.9,{glass:'stain'})}}
  door(k,0,.3,z1,0,1.7,3.3,'door');rose(k,0,wh+1.7,z1,0,1.25);buttress(k,2.95,z1,0,wh,BW,true);
  plinth(k,0,-6.4,4.6,2.8,.3);B(k,W,0,.3,-6.4,4.6,5.3,2.8);gable(k,{x:0,y:5.6,z:-6.4,w:4.6,d:2.8,rise:3.9,wall:W,roof:'slate',trim:'stoneD',front:false,ovz:.2});
  win(k,0,1.6,-7.8,Math.PI,1.0,3.8,{glass:'stain'});for(const s of[-1,1])win(k,s*1.25,1.6,-7.8,Math.PI,.7,2.9,{glass:'stain'});
  for(const s of[-1,1])win(k,s*2.3,1.5,-6.4,s*Math.PI/2,.8,2.8,{glass:'stain'});
  const tx=-3.5,tz=5.1,ts=3.1,th=15.5;plinth(k,tx,tz,ts,ts,.3);B(k,W,tx,.3,tz,ts,th-.3,ts);
  for(const yy of[5,10.2])B(k,'stoneD',tx,yy,tz,ts+.16,.18,ts+.16);
  for(const cx of[-1,1])for(const cz of[-1,1])B(k,W,tx+cx*ts/2,0,tz+cz*ts/2,.5,th-2.5,.5);
  win(k,tx,2.2,tz+ts/2,0,.8,2.4,{glass:'stain'});win(k,tx-ts/2,6.2,tz,-Math.PI/2,.55,1.8);win(k,tx,6.2,tz+ts/2,0,.55,1.8);
  for(const fc of faces(tx,tz,ts,ts))for(const o of[-.42,.42])win(k,fc.cx+Math.cos(fc.ry)*o,11.2,fc.cz-Math.sin(fc.ry)*o,fc.ry,.55,2.6);
  B(k,'stoneD',tx,th,tz,ts+.3,.35,ts+.3);
  for(const cx of[-1,1])for(const cz of[-1,1]){B(k,'stone',tx+cx*1.4,th+.35,tz+cz*1.4,.45,1,.45);CO(k,'stone',tx+cx*1.4,th+1.35,tz+cz*1.4,.32,2.2,4,Math.PI/4)}
  CO(k,'slate',tx,th+.35,tz,1.6,10.5,8,Math.PI/8);B(k,'gold',tx,th+10.6,tz,.08,1.3,.08);B(k,'gold',tx,th+11.4,tz,.6,.08,.08);
  return k.build()}

function bRow(r){const k=new Kit();const W=pick(r,['brick','brickY','brickD','brick']),Tm=pick(r,['trim','trimD','trimG','trim']),Rf=pick(r,['slate','slateD']);
  const fh=3,base=.5,wh=base+3*fh,lit=.25+r()*.45,L=()=>r()<lit?'glassLit':'glassDark',z0=-.3,d=5.2,zf=z0+d/2;
  plinth(k,0,z0,3.9,d,base);B(k,W,0,base,z0,3.9,3*fh,d);for(let f=1;f<3;f++)B(k,'stone',0,base+f*fh-.07,z0,3.98,.14,d+.08);
  gable(k,{x:0,y:wh,z:z0,w:3.9,d,rise:3.4,wall:W,roof:Rf,trim:Tm,fancy:r()<.6,ov:.22,ovz:.28});
  B(k,W,-.55,base,zf+.3,2.3,fh-.25,.6);B(k,Rf,-.55,base+fh-.25,zf+.33,2.5,.2,.8);win(k,-.55,base+.7,zf+.6,0,.85,1.6,{glass:L()});
  door(k,1.15,base,zf,0,.92,2.25,pick(r,['door','doorG','door']));B(k,'stoneD',1.15,0,zf+.35,1.1,base,.7);
  for(let f=1;f<3;f++)for(const dx of[-.85,.85])win(k,dx,base+.7+f*fh,zf,0,.62,1.7,{glass:L()});
  win(k,0,wh+.55,zf,0,.5,1.1,{glass:L()});
  for(let f=0;f<3;f++)for(const dx of[-.85,.85])win(k,dx,base+.7+f*fh,z0-d/2,Math.PI,.6,1.6,{glass:L()});
  chimney(k,1.45,wh-.4,z0-1.6,4.3,W);return k.build()}

function bClock(r){const k=new Kit();const S=pick(r,['stone','stone','brickY']);
  B(k,'stoneD',0,-2.5,0,3.7,3.1,3.7);B(k,S,0,.6,0,3.2,10.4,3.2);B(k,'stoneD',0,5.6,0,3.32,.16,3.32);
  for(const fc of faces(0,0,3.2,3.2))win(k,fc.cx,3.2,fc.cz,fc.ry,.5,1.5);
  B(k,S,0,11,0,3.5,2.8,3.5);B(k,'stoneD',0,10.9,0,3.62,.2,3.62);B(k,'stoneD',0,13.8,0,3.8,.25,3.8);
  const ang=r()*Math.PI*2;
  for(const fc of faces(0,0,3.5,3.5))k.with(M(fc.cx,12.4,fc.cz,fc.ry),()=>{
    k.add(new THREE.CylinderGeometry(1.18,1.18,.08,28),'gold',M(0,0,.04,0,Math.PI/2));k.add(new THREE.CylinderGeometry(1.02,1.02,.1,28),'clock',M(0,0,.09,0,Math.PI/2));
    for(let h=0;h<12;h++){const a=h/12*Math.PI*2;k.add(BX(.05,.17,.03),'iron',M(Math.sin(a)*.85,Math.cos(a)*.85,.15,0,0,-a))}
    k.add(BX(.06,.55,.03),'iron',M(Math.sin(ang)*.24,Math.cos(ang)*.24,.17,0,0,-ang));k.add(BX(.045,.78,.03),'iron',M(Math.sin(ang*12)*.36,Math.cos(ang*12)*.36,.19,0,0,-ang*12))});
  B(k,S,0,14.05,0,3.0,2.7,3.0);
  for(const fc of faces(0,0,3,3))for(const o of[-.42,.42])win(k,fc.cx+Math.cos(fc.ry)*o,14.4,fc.cz-Math.sin(fc.ry)*o,fc.ry,.5,1.7);
  B(k,'stoneD',0,16.75,0,3.3,.22,3.3);
  for(const cx of[-1,1])for(const cz of[-1,1]){B(k,S,cx*1.6,14.05,cz*1.6,.5,1.1,.5);CO(k,'stone',cx*1.6,15.15,cz*1.6,.34,2.6,4,Math.PI/4)}
  CO(k,'slate',0,16.97,0,2.3,6.2,4,Math.PI/4);B(k,'iron',0,23,0,.06,1,.06);SP(k,'gold',0,23.25,0,.14);B(k,'iron',0,23.7,0,.9,.05,.05);
  return k.build()}

function bChapel(r){const k=new Kit();const W=pick(r,['stone','stone','brickD']),wh=4.8,base=.4,glass=r()<.6?'stain':'glassDark';
  plinth(k,0,0,4.6,6.6,base);B(k,W,0,base,0,4.6,wh-base,6.6);
  gable(k,{x:0,y:wh,z:0,w:4.6,d:6.6,rise:3.9,wall:W,roof:pick(r,['slate','slateD']),trim:'stoneD',fin:false,ovz:.25});
  for(const s of[-1,1])for(const zz of[-2,0,2])win(k,s*2.3,1.3,zz,s*Math.PI/2,.65,2.3,{glass});
  door(k,0,base,3.3,0,1.2,2.4,'door');win(k,0,wh+.4,3.3,0,.6,1.5,{glass:'stain'});win(k,0,1.4,-3.3,Math.PI,.8,2.8,{glass:'stain'});
  for(const sx of[-1,1])for(const sz of[-1,1])buttress(k,sx*2.3,sz*3.3,Math.atan2(sx,sz),wh,'stone',false);
  const by=wh+3.2,bz=3.0;B(k,'stone',0,by,bz,1.0,1.5,.55);win(k,0,by+.25,bz+.28,0,.45,.95);
  CO(k,'slate',0,by+1.5,bz,.72,1.0,4,Math.PI/4);B(k,'iron',0,by+2.45,bz,.06,.6,.06);B(k,'iron',0,by+2.75,bz,.35,.06,.06);
  return k.build()}

function bLodge(r){const k=new Kit();const W=pick(r,['stone','brick','brickY']),Tm=pick(r,['trim','trimD','trimG']),Rf=pick(r,['slate','slateD']),base=.4,wh=3.6,L=()=>r()<.6?'glassLit':'glassDark';
  plinth(k,0,-.4,5.2,4.2,base);B(k,W,0,base,-.4,5.2,wh-base,4.2);
  gable(k,{x:0,y:wh,z:-.4,w:4.2,d:5.2,rise:3.9,ry:Math.PI/2,wall:W,roof:Rf,trim:Tm,fancy:true});
  plinth(k,-1.1,2.05,2.4,1.3,base);B(k,W,-1.1,base,2.05,2.4,wh-base,1.3);
  gable(k,{x:-1.1,y:wh,z:1.55,w:2.4,d:2.3,rise:2.3,wall:W,roof:Rf,trim:Tm,back:false,fancy:true});
  for(const dx of[-.45,.45])win(k,-1.1+dx,base+.7,2.7,0,.55,1.6,{glass:L()});win(k,-1.1,wh+.4,2.7,0,.45,1.0,{glass:L()});
  door(k,1.3,base,1.7,0,1.0,2.2,pick(r,['door','doorG']));B(k,'stoneD',1.3,0,2.3,1.6,base,1.1);
  for(const dx of[-.7,.7])B(k,Tm,1.3+dx,base,2.75,.1,2.3,.1);
  gable(k,{x:1.3,y:base+2.3,z:2.3,w:1.6,d:1.1,rise:1.1,roof:Rf,trim:Tm,back:false,crest:false,fancy:true,ov:.14,ovz:.1});
  for(const s of[-1,1]){win(k,s*2.6,base+.7,-.4,s*Math.PI/2,.6,1.6,{glass:L()});win(k,s*2.6,wh+.5,-.4,s*Math.PI/2,.5,1.2,{glass:L()})}
  for(const o of[-1.2,1.2])win(k,o,base+.7,-2.5,Math.PI,.6,1.6,{glass:L()});
  B(k,'brick',2.0,wh-.3,-.9,1.1,.6,.6);for(const dx of[-.33,0,.33])B(k,'brick',2.0+dx,wh+.3,-.9,.28,4.7,.36);B(k,'stoneD',2.0,wh+5,-.9,1.25,.14,.6);
  return k.build()}

function bMaus(r){const k=new Kit();const W=pick(r,['stone','graveS']),wh=3.2;
  B(k,'stoneD',0,-1.5,0,3.4,1.9,4.6);B(k,W,0,.4,0,3,wh-.4,4.2);B(k,'stoneD',0,wh-.15,0,3.14,.2,4.34);
  gable(k,{x:0,y:wh,z:0,w:3,d:4.2,rise:2.3,wall:W,roof:'slateD',trim:'stoneD',crest:false,ovz:.2,ov:.15});
  door(k,0,.4,2.1,0,1.1,2.1,'iron');B(k,'stoneD',0,0,2.5,1.8,.4,.8);
  for(const sx of[-1,1])for(const sz of[-1,1]){B(k,W,sx*1.5,.4,sz*2.1,.4,wh+.2,.4);CO(k,'stone',sx*1.5,wh+.6,sz*2.1,.28,1.1,4,Math.PI/4)}
  for(const s of[-1,1])win(k,s*1.5,1.3,0,s*Math.PI/2,.35,1.3,{glass:'stain'});
  return k.build()}

function bGate(){const k=new Kit();
  for(const s of[-1,1]){B(k,'stone',s*2.1,0,0,.9,2.9,.9);B(k,'stoneD',s*2.1,2.9,0,1.05,.15,1.05);CO(k,'stone',s*2.1,3.05,0,.74,.8,4,Math.PI/4);SP(k,'stone',s*2.1,3.95,0,.16);
    B(k,'stone',s*2.8,0,0,.5,1.5,.5);B(k,'stoneD',s*2.8,1.5,0,.6,.1,.6)}
  const span=1.65,ah=x=>2.0+1.25*Math.pow(Math.max(0,1-Math.abs(x)/span),.55);
  for(let x=-span+.07;x<span;x+=.13){const h=ah(x);B(k,'iron',x,0,0,.035,h,.035);CO(k,'iron',x,h,0,.05,.16,4)}
  for(const yy of[.25,1.05,1.85])B(k,'iron',0,yy,0,span*2,.05,.05);B(k,'iron',0,0,0,.06,3.3,.06);
  for(let i=0;i<16;i++){const x1=-span+i*span/8,x2=x1+span/8;limb(k,'iron',V(x1,ah(x1)-.12,0),V(x2,ah(x2)-.12,0),.03,.03,4)}
  return k.build()}

function crown(k,r,cx,cy,cz,n,rad,spread,mats,sy=1){for(let q=0;q<n;q++){const a=r()*6.283,d=Math.sqrt(r())*spread;blob(k,pick(r,mats),cx+Math.cos(a)*d,cy+(r()-.4)*spread*.8*sy,cz+Math.sin(a)*d,rad*(.65+r()*.5),sy*(.8+r()*.3),1,(r()*1e6)|0)}}
function bOak(r){const k=new Kit();const h=2.3+r()*.9;limb(k,'bark',V(0,-.3,0),V(r()*.3-.15,h,r()*.3-.15),.34,.24,7);const top=V(0,h,0),nl=3+(r()*2|0),mats=r()<.7?['lvOak','lvOak2','lvOak']:['lvOak2','lvMaple2','lvOak'];
  for(let q=0;q<nl;q++){const a=q/nl*6.283+r(),e=V(Math.cos(a)*(1.2+r()*.8),h+1+r()*1.2,Math.sin(a)*(1.2+r()*.8));limb(k,'bark',top,e,.2,.09,5);blob(k,pick(r,mats),e.x,e.y+.3,e.z,1.0+r()*.5,.85,1,(r()*1e6)|0)}
  crown(k,r,0,h+1.9,0,5,1.35,1.3,mats,.85);return k.build()}
function bMaple(r){const k=new Kit();const h=2.6+r()*.8;limb(k,'bark',V(0,-.3,0),V(0,h,0),.3,.22,7);for(let q=0;q<2;q++){const a=r()*6.283;limb(k,'bark',V(0,h*.8,0),V(Math.cos(a)*1.1,h+1.2,Math.sin(a)*1.1),.16,.08,5)}
  crown(k,r,0,h+2,0,8,1.25,1.4,r()<.75?['lvMaple','lvMaple2','lvMaple']:['lvMaple2','lvOak2','lvMaple'],1);return k.build()}
function bBirch(r){const k=new Kit();const lx=(r()-.5)*.8,lz=(r()-.5)*.8,h=5+r()*1.2;limb(k,'birch',V(0,-.3,0),V(lx,h,lz),.17,.07,6);
  for(let q=0;q<2;q++){const t=.45+q*.2,a=r()*6.283;limb(k,'birch',V(lx*t,h*t,lz*t),V(lx*t+Math.cos(a)*.9,h*t+1,lz*t+Math.sin(a)*.9),.06,.03,4)}
  for(let q=0;q<7;q++){const t=(2.4+q*.55)/h;blob(k,pick(r,['lvBirch','lvBirch2']),lx*t+(r()-.5)*.6,2.4+q*.55,lz*t+(r()-.5)*.6,.95-q*.07,1,1,(r()*1e6)|0)}
  return k.build()}
function branch(k,r,p,dir,len,rad,depth){const e=p.clone().addScaledVector(dir,len);limb(k,'bark',p,e,rad,rad*.62,depth>1?5:4);
  if(depth<=0){if(r()<.3)blob(k,'dead',e.x,e.y,e.z,.2,.7,0,(r()*1e6)|0);return}
  const n=2+(r()<.4?1:0);for(let q=0;q<n;q++){const nd=dir.clone().add(V((r()-.5)*1.3,(r()-.1)*.7,(r()-.5)*1.3)).normalize();branch(k,r,e,nd,len*(.62+r()*.15),rad*.62,depth-1)}}
function bBare(r){const k=new Kit();branch(k,r,V(0,-.3,0),V((r()-.5)*.2,1,(r()-.5)*.2).normalize(),2.4+r()*.6,.3,3);return k.build()}
function bYew(r){const k=new Kit();limb(k,'bark',V(0,-.3,0),V(0,1.2,0),.3,.24,6);const col=r()<.5,n=col?6:5;
  for(let q=0;q<n;q++){const rad=(col?.85:1.35)*(1-q/(n+2));blob(k,pick(r,['lvYew','lvYew2']),(r()-.5)*.3,1+q*(col?.7:.65),(r()-.5)*.3,rad,col?1.4:1.05,1,(r()*1e6)|0)}return k.build()}
function bBush(r){const k=new Kit();const n=3+(r()*3|0),mats=pick(r,[['lvBush','lvBush2'],['lvBush2','lvOak'],['lvYew2','lvBush']]);for(let q=0;q<n;q++)blob(k,pick(r,mats),(r()-.5)*.9,.35+r()*.2,(r()-.5)*.9,.4+r()*.3,.85,1,(r()*1e6)|0);return k.build()}
function bRock(r){const k=new Kit();blob(k,'rock',0,.05,0,.5+r()*.4,.6,0,(r()*1e6)|0);if(r()<.6)blob(k,'rock',.55,0,.2,.25+r()*.2,.7,0,(r()*1e6)|0);return k.build()}
function bLeaves(r){const k=new Kit();const n=5+(r()*4|0);for(let q=0;q<n;q++)blob(k,pick(r,['lvOak','lvMaple','lvBirch','dead','lvOak2']),(r()-.5)*1.1,.02,(r()-.5)*1.1,.25+r()*.2,.3,0,(r()*1e6)|0);return k.build()}
function bPumpkin(r){const k=new Kit();const n=1+(r()*3|0);for(let q=0;q<n;q++){const x=(r()-.5)*.9,z=(r()-.5)*.9,rr=.18+r()*.14;k.add(new THREE.SphereGeometry(rr,12,8),'pumpkin',M(x,rr*.7,z,0,0,0,1,.72,1));CY(k,'stem',x,rr*1.35,z,.025,.035,.12,5)}return k.build()}
function bCrates(r){const k=new Kit();const bar=(x,z,y=0)=>{CY(k,'wood',x,y,z,.3,.3,.85,10);for(const yy of[.15,.65])CY(k,'iron',x,y+yy,z,.315,.315,.05,10)};
  bar(-.3,.1);if(r()<.6)bar(.35,-.3);B(k,'wood',.35,0,.35,.7,.6,.7,r());if(r()<.4)B(k,'wood',.3,.6,.3,.5,.45,.5,r());return k.build()}
function bLamp(){const k=new Kit();CY(k,'iron',0,0,0,.2,.26,.5);CY(k,'iron',0,.5,0,.065,.09,2.5);B(k,'iron',0,2.72,0,.62,.04,.04);CY(k,'iron',0,2.95,0,.11,.08,.12,8);
  CY(k,'lampGlow',0,3.07,0,.25,.15,.48,4,Math.PI/4);CO(k,'iron',0,3.55,0,.34,.32,4,Math.PI/4);SP(k,'iron',0,3.93,0,.05);return k.build()}
function bFence(){const k=new Kit();B(k,'stoneD',0,0,0,2,.25,.32);for(const s of[-1,1]){B(k,'iron',s*.97,.25,0,.08,1.25,.08);SP(k,'iron',s*.97,1.55,0,.07)}
  for(const yy of[.5,1.15])B(k,'iron',0,yy,0,1.94,.04,.04);for(let x=-.86;x<.9;x+=.143){B(k,'iron',x,.25,0,.025,1.05,.025);CO(k,'iron',x,1.3,0,.04,.14,4)}return k.build()}
function bWall(){const k=new Kit();B(k,'stone',0,-.3,0,2,1.35,.5);B(k,'stoneD',0,1.05,0,2.04,.14,.64);return k.build()}
function bHedge(r){const k=new Kit();B(k,'beech',0,0,0,1.9,.9,.7);for(let q=0;q<4;q++)blob(k,pick(r,['beech','beech','lvBush']),-.75+q*.5,.75,(r()-.5)*.1,.55,1.25,1,(r()*1e6)|0);return k.build()}
function bBench(){const k=new Kit();for(const s of[-1,1]){B(k,'iron',s*.7,0,0,.06,.45,.45);B(k,'iron',s*.7,.45,-.2,.06,.5,.06)}for(let q=0;q<3;q++)B(k,'wood',0,.45,-.15+q*.13,1.6,.04,.1);for(let q=0;q<2;q++)B(k,'wood',0,.62+q*.17,-.22,1.6,.1,.04);return k.build()}
function bWell(){const k=new Kit();CY(k,'stone',0,0,0,.9,.98,.85,14);CY(k,'water',0,.85,0,.74,.74,.02,14);for(const s of[-1,1])B(k,'wood',s*.82,.85,0,.12,1.65,.12);
  gable(k,{x:0,y:2.45,z:0,w:1.3,d:1.9,rise:.75,ry:Math.PI/2,roof:'slate',trim:'wood',crest:false,fin:false,ov:.15,ovz:.12});B(k,'wood',0,1.95,0,1.7,.08,.08);CY(k,'wood',0,1.15,0,.14,.11,.24,8);return k.build()}
function bFountain(){const k=new Kit();CY(k,'stone',0,0,0,1.75,1.85,.6,8,Math.PI/8);CY(k,'water',0,.5,0,1.55,1.55,.06,8,Math.PI/8);CY(k,'stoneD',0,0,0,.5,.6,1.6,8);
  CY(k,'stone',0,1.6,0,.85,.35,.35,8);CY(k,'water',0,1.9,0,.72,.72,.04,8);B(k,'stone',0,1.95,0,.8,1.3,.8);for(const fc of faces(0,0,.8,.8))win(k,fc.cx,2.15,fc.cz,fc.ry,.3,.85,{f:.06});
  B(k,'stoneD',0,3.25,0,.95,.12,.95);for(const cx of[-1,1])for(const cz of[-1,1])CO(k,'stone',cx*.4,3.37,cz*.4,.1,.7,4,Math.PI/4);CO(k,'stone',0,3.37,0,.55,2.4,8,Math.PI/8);SP(k,'gold',0,5.85,0,.1);return k.build()}
function bGrave(r,v){const k=new Kit();const tv=v%4;k.with(M(0,0,0,0,(r()-.5)*.12,(r()-.5)*.12),()=>{
  if(tv===0){B(k,'graveS',0,0,0,.8,.12,.5);B(k,'graveS',0,.12,0,.6,.62,.14);k.add(new THREE.CylinderGeometry(.3,.3,.14,14),'graveS',M(0,.74,0,0,Math.PI/2))}
  else if(tv===1){B(k,'graveS',0,0,0,.7,.3,.5);B(k,'graveS',0,.3,0,.5,.2,.4);B(k,'graveS',0,.5,0,.14,1.3,.12);B(k,'graveS',0,1.38,0,.6,.13,.12)}
  else if(tv===2){B(k,'graveS',0,0,0,.8,.25,.8);B(k,'graveS',0,.25,0,.6,.4,.6);CY(k,'graveS',0,.65,0,.17,.27,1.7,4,Math.PI/4);CO(k,'graveS',0,2.35,0,.2,.35,4,Math.PI/4)}
  else{B(k,'stoneD',0,0,0,.95,.7,1.8);B(k,'graveS',0,.7,0,1.08,.12,1.95)}});return k.build()}
function bAngel(){const k=new Kit();B(k,'stone',0,0,0,.9,.3,.9);B(k,'stone',0,.3,0,.7,1.0,.7);B(k,'stoneD',0,1.3,0,.85,.15,.85);
  CO(k,'statue',0,1.45,0,.36,1.45,10);SP(k,'statue',0,3.05,0,.15);B(k,'statue',0,2.45,.14,.32,.22,.18);
  for(const s of[-1,1])k.add(BX(.07,1.0,.5),'statue',M(s*.2,2.65,-.25,s*.45,0,s*.15));return k.build()}

function shedGeo(w,d,rise,ov){const hw=w+ov,dr=ov*rise/w,hd=d/2,P=[hw,-dr,-hd,0,rise,-hd,0,rise,hd,hw,-dr,-hd,0,rise,hd,hw,-dr,hd];const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(P,3));g.computeVertexNormals();return g}
// Gotik katedral: yan nefler, uçan payandalar, ikiz kuleler, gül pencere, apsis
function bCathedral(r){const k=new Kit();const W=pick(r,['stone','graveS']),nw=9,wh=12,z0=-7,z1=11,nd=z1-z0,nc=(z0+z1)/2,aw=3,ah=6.5;
  plinth(k,0,nc,nw+2*aw,nd,.4);B(k,W,0,.4,nc,nw,wh-.4,nd);
  gable(k,{x:0,y:wh,z:nc,w:nw,d:nd,rise:7.5,wall:W,roof:'slate',trim:'stoneD',fin:false,ovz:.2,ov:.25});
  for(const s of[-1,1]){const ax=s*(nw/2+aw/2),ox=s*(nw/2+aw);B(k,W,ax,.4,nc,aw,ah-.4,nd);
    k.with(M(s*nw/2,ah,nc,s>0?0:Math.PI),()=>k.add(shedGeo(aw,nd+.3,2.4,.3),'slate'));
    for(let z=z0+.3;z<=z1-.2;z+=3){buttress(k,ox,z,s*Math.PI/2,ah+1.5,'stone',true);
      limb(k,'stone',V(ox+s*.25,ah+1.1,z),V(s*nw/2,wh-1.2,z),.22,.17,4);limb(k,'stone',V(ox+s*.25,ah+1.7,z),V(s*nw/2,wh-.3,z),.13,.11,4);
      const wz=z+1.5;if(wz<z1-.6){win(k,ox,1.4,wz,s*Math.PI/2,1.0,3.6,{glass:'stain'});win(k,s*nw/2,9.3,wz,s*Math.PI/2,.8,2.2,{glass:'stain'})}}}
  door(k,0,.4,z1,0,2.2,4.4,'door');rose(k,0,8.7,z1,0,2.1);
  for(let x=-3.2;x<=3.25;x+=.8)win(k,x,5.4,z1,0,.36,1.1,{f:.06});
  const th=24,ts=4.2,tz=z1+1.1;
  for(const s of[-1,1]){const tx=s*6;plinth(k,tx,tz,ts,ts,.4);B(k,W,tx,.4,tz,ts,th-.4,ts);for(const yy of[8,15.5])B(k,'stoneD',tx,yy,tz,ts+.2,.2,ts+.2);
    for(const cx of[-1,1])for(const cz of[-1,1])B(k,W,tx+cx*ts/2,0,tz+cz*ts/2,.6,th-3,.6);
    door(k,tx,.4,tz+ts/2,0,1.4,3.0,'door');win(k,tx,9.5,tz+ts/2,0,.9,3.6,{glass:'stain'});
    for(const fc of faces(tx,tz,ts,ts))for(const o of[-.55,.55])win(k,fc.cx+Math.cos(fc.ry)*o,17,fc.cz-Math.sin(fc.ry)*o,fc.ry,.65,3.4);
    B(k,'stoneD',tx,th,tz,ts+.4,.4,ts+.4);
    for(const cx of[-1,1])for(const cz of[-1,1]){B(k,'stone',tx+cx*1.9,th+.4,tz+cz*1.9,.5,1.2,.5);CO(k,'stone',tx+cx*1.9,th+1.6,tz+cz*1.9,.35,2.8,4,Math.PI/4)}
    CO(k,'slate',tx,th+.4,tz,2.1,14,8,Math.PI/8);B(k,'gold',tx,th+14.4,tz,.1,1.6,.1);B(k,'gold',tx,th+15.3,tz,.75,.1,.1)}
  plinth(k,0,z0-2,7,4,.4);B(k,W,0,.4,z0-2,7,wh-2.4,4);gable(k,{x:0,y:wh-2,z:z0-2,w:7,d:4,rise:6,wall:W,roof:'slate',trim:'stoneD',front:false,back:false,fin:false,ovz:0});
  CY(k,W,0,.4,z0-4,3.5,3.5,wh-2.4,8,Math.PI/8);CY(k,'stoneD',0,-2,z0-4,3.6,3.6,2.4,8,Math.PI/8);CO(k,'slate',0,wh-2,z0-4,3.85,5.4,8,Math.PI/8);
  const ap=3.5*Math.cos(Math.PI/8);for(const a of[3*Math.PI/4,Math.PI,5*Math.PI/4])win(k,Math.sin(a)*ap,1.6,z0-4+Math.cos(a)*ap,a,.85,4.2,{glass:'stain'});
  CO(k,'slate',0,wh+6.3,z0+1.2,.55,7,8,Math.PI/8);B(k,'gold',0,wh+13.3,z0+1.2,.07,.9,.07);
  return k.build()}
// Yıkık manastır: çatısız nef, boş lanset kemerler, kırık kule, moloz, sarmaşık
function bRuin(r){const k=new Kit();const W='graveS';B(k,'stoneD',0,-1.5,0,7.6,1.62,12.6);
  for(const s of[-1,1])for(let z=-5.4;z<=5.5;z+=2.7){const ph=Math.min(7.2,1.5+r()*6);B(k,W,s*3.5,0,z,.75,ph,1.0);B(k,W,s*3.85,0,z,.5,ph*.7,.8);
    const wz=z+1.35;if(wz<5.6){B(k,W,s*3.5,0,wz,.55,1.3,1.7);if(r()<.55)win(k,s*3.5,1.3,wz,s*Math.PI/2,1.1,3.4,{open:true,frame:W})}}
  B(k,W,-2.55,0,6.2,1.9,8,.9);B(k,W,2.55,0,6.2,1.9,6.2+r()*2,.9);B(k,W,0,0,6.2,3.2,.9,.9);
  win(k,0,.9,6.65,0,2.9,5.6,{open:true,f:.22,frame:W});if(r()<.6)k.add(triGeo(5,2.6),W,M(-.6,8,6.2,0,0,0,.7,1,1));
  B(k,W,0,0,-6.1,7,1+r()*1.8,.8);B(k,W,-3.0,0,-6.1,1.2,6+r()*2,.9);
  const th=8+r()*4;B(k,W,3.6,0,-4.6,2.6,th,2.6);for(let q=0;q<5;q++)B(k,W,3.6+(r()-.5)*1.8,th,-4.6+(r()-.5)*1.8,.7,r()*1.6,.7);
  for(let q=0;q<12;q++)blob(k,'rock',(r()-.5)*9,.05,(r()-.5)*14,.25+r()*.45,.6,0,(r()*1e6)|0);
  for(let q=0;q<3;q++)k.add(new THREE.CylinderGeometry(.3,.3,1.4+r(),8),W,M((r()-.5)*5,.3,(r()-.5)*9,r()*3,Math.PI/2));
  for(let q=0;q<7;q++){const s=r()<.5?-1:1;blob(k,'lvYew2',s*3.9,1+r()*4,(r()-.5)*10,.35+r()*.3,1.3,1,(r()*1e6)|0)}
  branch(k,r,V(1.2,-.2,1.5),V(.1,1,.05).normalize(),1.8,.18,2);return k.build()}
// Taş köprü: üç sivri kemer, korkuluk, uç babaları
function bBridge(){const k=new Kit();const s=new THREE.Shape();s.moveTo(-5,-3);s.lineTo(5,-3);s.lineTo(5,.35);s.lineTo(-5,.35);s.lineTo(-5,-3);
  for(const xo of[-3.3,0,3.3])s.holes.push(arch(new THREE.Path(),2.3,2.0,-2.9,xo));
  k.with(M(0,0,0,Math.PI/2),()=>{k.add(new THREE.ExtrudeGeometry(s,{depth:3.6,bevelEnabled:false,curveSegments:6}),'stone',M(0,0,-1.8));
    B(k,'stoneD',0,.35,0,10,.06,3.0);
    for(const sd of[-1,1]){B(k,'stone',0,.35,sd*1.65,10,.85,.3);B(k,'stoneD',0,1.2,sd*1.65,10.1,.1,.42);
      for(const ex of[-4.85,4.85]){B(k,'stone',ex,.35,sd*1.65,.5,1.3,.5);CO(k,'stone',ex,1.65,sd*1.65,.3,.8,4,Math.PI/4)}}});return k.build()}

// Viktorya dönemi deniz feneri ve bekçi evi
function bLighthouse(r){const k=new Kit();CY(k,'stoneD',0,-2.5,0,3.4,3.6,3.1,8,Math.PI/8);CY(k,'stone',0,.6,0,3.1,3.2,.5,8,Math.PI/8);
  const hg=17,b0=1.1,rad=y=>2.3-.75*(y/hg);CY(k,'trim',0,b0,0,1.55,2.3,hg,16);
  for(const y of[3.5,9,14.2])CY(k,'lhRed',0,b0+y,0,rad(y+1.6)+.02,rad(y)+.02,1.6,16);
  door(k,0,b0,2.26,0,.9,2.0,'door');for(const [y,a] of[[6.5,0],[11.5,Math.PI/2],[11.5,-Math.PI/2]])win(k,Math.sin(a)*rad(y)*.98,b0+y,Math.cos(a)*rad(y)*.98,a,.4,1.0);
  CY(k,'iron',0,b0+hg,0,2.2,2.0,.25,16);k.add(new THREE.TorusGeometry(2.05,.035,4,28),'iron',M(0,b0+hg+1.0,0,0,Math.PI/2));
  for(let q=0;q<16;q++){const a=q/16*6.283;B(k,'iron',Math.cos(a)*2.05,b0+hg+.25,Math.sin(a)*2.05,.04,.8,.04)}
  CY(k,'lampGlow',0,b0+hg+.25,0,1.05,1.05,2.0,8);for(let q=0;q<8;q++){const a=q/8*6.283+Math.PI/8;B(k,'iron',Math.cos(a)*1.08,b0+hg+.25,Math.sin(a)*1.08,.06,2.0,.06)}
  CO(k,'iron',0,b0+hg+2.25,0,1.35,1.3,8,Math.PI/8);SP(k,'iron',0,b0+hg+3.65,0,.18);CO(k,'gold',0,b0+hg+3.8,0,.07,.6,6);
  const W=pick(r,['stone','brick']);plinth(k,3.7,-1.2,3,4.4,.4);B(k,W,3.7,.4,-1.2,3,2.8,4.4);gable(k,{x:3.7,y:3.2,z:-1.2,w:3,d:4.4,rise:2.4,wall:W,roof:'slate',trim:'trim',fancy:true,ov:.2,ovz:.2});
  door(k,3.7,.4,1.0,0,.85,2.0,'doorG');win(k,5.2,1.3,-1.2,Math.PI/2,.5,1.3,{glass:'glassLit'});chimney(k,3.7,4.2,-2.6,2.4,W);return k.build()}

// v: varyasyon sayısı, nat: doğal (rastgele dönüş/ölçek), decor: çakışma yok, line: çizgi aracıyla dizilir
const CATS=[['bina','Binalar'],['mezar','Mezarlık'],['doga','Doğa'],['sokak','Sokak']];
const ASSETS={
  manor:{n:'Viktorya konağı',c:'bina',fp:[5,4],v:4,b:bManor},
  row:{n:'Sıra ev',c:'bina',fp:[2,3],v:6,b:bRow},
  church:{n:'Neogotik kilise',c:'bina',fp:[5,8],v:2,b:bChurch},
  cathedral:{n:'Gotik katedral',c:'bina',fp:[9,15],v:2,b:bCathedral},
  ruin:{n:'Yıkık manastır',c:'bina',fp:[5,8],v:3,b:bRuin},
  clock:{n:'Saat kulesi',c:'bina',fp:[2,2],v:2,b:bClock},
  lodge:{n:'Bekçi kulübesi',c:'bina',fp:[3,3],v:4,b:bLodge},
  chapel:{n:'Şapel',c:'bina',fp:[3,4],v:3,b:bChapel},
  maus:{n:'Anıt mezar',c:'mezar',fp:[2,3],v:2,b:bMaus},
  grave:{n:'Mezar taşı',c:'mezar',fp:[1,1],v:8,b:bGrave},
  angel:{n:'Melek heykeli',c:'mezar',fp:[1,1],v:1,b:bAngel},
  gate:{n:'Mezarlık kapısı',c:'mezar',fp:[3,1],v:1,b:bGate},
  yew:{n:'Porsuk',c:'mezar',fp:[1,1],v:5,b:bYew,nat:true},
  mix:{n:'Karışık orman',c:'doga',fp:[1,1],mix:['oak','oak','maple','maple','birch','bare','bush']},
  oak:{n:'Meşe',c:'doga',fp:[1,1],v:6,b:bOak,nat:true},
  maple:{n:'Akçaağaç',c:'doga',fp:[1,1],v:6,b:bMaple,nat:true},
  birch:{n:'Huş',c:'doga',fp:[1,1],v:6,b:bBirch,nat:true},
  bare:{n:'Çıplak ağaç',c:'doga',fp:[1,1],v:5,b:bBare,nat:true},
  bush:{n:'Çalı',c:'doga',fp:[1,1],v:5,b:bBush,nat:true,decor:true},
  rock:{n:'Kaya',c:'doga',fp:[1,1],v:4,b:bRock,nat:true,decor:true},
  leaves:{n:'Yaprak yığını',c:'doga',fp:[1,1],v:4,b:bLeaves,nat:true,decor:true},
  pumpkin:{n:'Balkabakları',c:'doga',fp:[1,1],v:4,b:bPumpkin,nat:true,decor:true},
  lamp:{n:'Gaz lambası',c:'sokak',fp:[1,1],v:1,b:bLamp,light:3.3},
  fence:{n:'Dökme demir çit',c:'sokak',fp:[1,1],v:1,b:bFence,line:true},
  wall:{n:'Taş duvar',c:'sokak',fp:[1,1],v:1,b:bWall,line:true},
  hedge:{n:'Kayın çiti',c:'sokak',fp:[1,1],v:3,b:bHedge,line:true},
  bench:{n:'Bank',c:'sokak',fp:[1,1],v:1,b:bBench},
  well:{n:'Kuyu',c:'sokak',fp:[1,1],v:1,b:bWell},
  fountain:{n:'Gotik çeşme',c:'sokak',fp:[2,2],v:1,b:bFountain},
  bridge:{n:'Taş köprü',c:'sokak',fp:[2,5],v:1,b:bBridge,deck:true},
  lighthouse:{n:'Deniz feneri',c:'bina',fp:[5,5],v:2,b:bLighthouse,light:19.7},
  crates:{n:'Fıçı ve sandık',c:'sokak',fp:[1,1],v:3,b:bCrates,decor:true},
};
const TPL=new Map();
function tpl(t,v,lite=false){const key=t+':'+v+(lite?':L':'');let e=TPL.get(key);if(!e){const a=ASSETS[t];LITE=lite;const grp=a.b(mulberry32(hash2(v+1,t.length*131+t.charCodeAt(0)*7+t.charCodeAt(t.length-1),5)),v);LITE=false;e={grp,box:new THREE.Box3().setFromObject(grp)};TPL.set(key,e)}return e}


// =====================================================================
// 4b) DOĞAL AĞAÇLAR VE ÇEŞİTLİ EVLER (önceki varlıkların yerine geçer)
// =====================================================================
const tplRng=(t,v)=>mulberry32(hash2(v+1,t.length*131+t.charCodeAt(0)*7+t.charCodeAt(t.length-1),5));
// --- dokular
const PAL={oak:['#b85a1c','#d0802a','#8c4a1a','#a86a22','#c9952e','#7a5a22'],oak2:['#9a6a24','#c9952e','#6f5a22','#b07a2a'],maple:['#b02a1a','#d0401e','#e0662a','#8c1e14','#c8501a'],
  birch:['#d8a628','#e8c34a','#c49020','#f0d070','#b88a2a'],yew:['#23331f','#2e4128','#1c2a19','#3a4d2e'],bush:['#8e3a20','#ab762a','#7a2c1a','#c06a24'],beech:['#8c4e24','#a86030','#6e3a1a','#b8783a'],dead:['#6b4a2c','#7c5a34','#5a3c22']};
function leafTex(pal,seed,shape){const t=canvasTex(256,(g,s)=>{g.clearRect(0,0,s,s);const r=mulberry32(seed);
    g.strokeStyle='rgba(55,38,26,.9)';g.lineCap='round';for(let i=0;i<6;i++){g.lineWidth=1+r()*1.5;g.beginPath();g.moveTo(s/2+(r()-.5)*20,s/2+(r()-.5)*20);g.quadraticCurveTo(s/2+(r()-.5)*s*.6,s/2+(r()-.5)*s*.6,s/2+(r()-.5)*s*.85,s/2+(r()-.5)*s*.85);g.stroke()}
    const n=shape==='needle'?420:170;for(let i=0;i<n;i++){const a=r()*6.283,d=Math.pow(r(),.55)*s*.45,x=s/2+Math.cos(a)*d,y=s/2+Math.sin(a)*d*.92,L=shape==='needle'?6+r()*5:8+r()*10;
      g.save();g.translate(x,y);g.rotate(r()*6.283);g.fillStyle=pick(r,pal);g.beginPath();
      if(shape==='maple'){for(let q=0;q<10;q++){const aa=q/10*6.283-Math.PI/2,rr=q%2?L*.45:L;q?g.lineTo(Math.cos(aa)*rr,Math.sin(aa)*rr):g.moveTo(Math.cos(aa)*rr,Math.sin(aa)*rr)}g.closePath()}
      else if(shape==='needle'){g.rect(-.9,-L/2,1.8,L)}
      else{g.moveTo(0,-L);g.quadraticCurveTo(L*.6,-L*.2,0,L*.6);g.quadraticCurveTo(-L*.6,-L*.2,0,-L)}
      g.fill();if(shape!=='needle'){g.strokeStyle='rgba(40,20,10,.3)';g.lineWidth=.8;g.beginPath();g.moveTo(0,-L*.8);g.lineTo(0,L*.5);g.stroke()}g.restore()}});
  t.wrapS=t.wrapT=THREE.ClampToEdgeWrapping;return t}
function leafMat(pal,seed,shape){const m=new THREE.MeshStandardMaterial({map:leafTex(pal,seed,shape),alphaTest:.42,alphaToCoverage:true,side:THREE.DoubleSide,roughness:.85});m.userData={ts:1,uv:'keep',ns:false};return m}
const BARKT=canvasTex(128,(g,s)=>{const r=mulberry32(4);g.fillStyle='#8a7a68';g.fillRect(0,0,s,s);for(let i=0;i<80;i++){g.fillStyle=`rgba(${30+r()*40|0},${22+r()*30|0},${16+r()*20|0},${.3+r()*.5})`;g.fillRect(r()*s,0,1+r()*3,s)}for(let i=0;i<50;i++){g.fillStyle='rgba(20,14,10,.5)';g.fillRect(r()*s,r()*s,2+r()*6,1)}});
const BIRCHT=canvasTex(128,(g,s)=>{const r=mulberry32(6);g.fillStyle='#e4ded2';g.fillRect(0,0,s,s);for(let i=0;i<34;i++){g.fillStyle=`rgba(25,22,20,${.5+r()*.4})`;g.fillRect(r()*s,r()*s,6+r()*18,1.5+r()*3)}});
Object.assign(MATS,{bark:mat({c:'#6e5a48',map:BARKT,ts:1.4}),birch:mat({c:'#ffffff',map:BIRCHT,ts:1.1}),
  lfOak:leafMat(PAL.oak,1),lfOak2:leafMat(PAL.oak2,2),lfMaple:leafMat(PAL.maple,3,'maple'),lfBirch:leafMat(PAL.birch,4),lfYew:leafMat(PAL.yew,5,'needle'),lfBush:leafMat(PAL.bush,6),lfBeech:leafMat(PAL.beech,7),lfDead:leafMat(PAL.dead,8),
  yewCore:mat({c:'#1e2b1b'}),bushCore:mat({c:'#4a2416'}),beechCore:mat({c:'#5a3418'}),rockS:mat({c:'#8a857c',map:TEX.stone,ts:1.3}),
  plasterC:mat({c:'#cbbd9f'}),plasterG:mat({c:'#8c9488'}),plasterO:mat({c:'#7c3b31'}),plasterB:mat({c:'#56606c'}),trimR:mat({c:'#5a1f1c',ro:.6,side:DS}),sash:mat({c:'#e6dfcf',ro:.6}),
  roofM2:mat({c:'#6a6152',map:TEX.slate,ts:1.1,uv:'roof',side:DS})});
// --- yaprak kümesi kartları (ışık için taç merkezinden dışa bakan normaller)
const _Yv=new THREE.Vector3(0,1,0),_Xv=new THREE.Vector3(1,0,0);
function cards(k,mk,list,center,r){if(!list.length)return;const P=[],N=[],UV=[],I=[];let vi=0;
  for(const c of list){const n=new THREE.Vector3(r()-.5,r()-.5,r()-.5).normalize(),u=new THREE.Vector3().crossVectors(n,Math.abs(n.y)<.9?_Yv:_Xv).normalize(),v=new THREE.Vector3().crossVectors(n,u),a=r()*6.283,ca=Math.cos(a),sa=Math.sin(a);
    const U=u.clone().multiplyScalar(ca).addScaledVector(v,sa).multiplyScalar(c.s/2),W=v.clone().multiplyScalar(ca).addScaledVector(u,-sa).multiplyScalar(c.s/2);
    for(const [a1,b1,tu,tw] of[[-1,-1,0,0],[1,-1,1,0],[1,1,1,1],[-1,1,0,1]]){const p=c.p.clone().addScaledVector(U,a1).addScaledVector(W,b1),nn=p.clone().sub(center).normalize().addScaledVector(n,.3).normalize();P.push(p.x,p.y,p.z);N.push(nn.x,nn.y,nn.z);UV.push(tu,tw)}
    I.push(vi,vi+1,vi+2,vi,vi+2,vi+3);vi+=4}
  const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(P,3));g.setAttribute('normal',new THREE.Float32BufferAttribute(N,3));g.setAttribute('uv',new THREE.Float32BufferAttribute(UV,2));g.setIndex(I);k.add(g,mk)}
function blobSmooth(k,mk,x,y,z,r0,sy=1,seed=0,amt=.3){const g=new THREE.SphereGeometry(r0,18,12),p=g.attributes.position;
  for(let i=0;i<p.count;i++){const X=p.getX(i),Y=p.getY(i),Z=p.getZ(i),f=1+(vnoise(X*3/r0+seed,Z*3/r0+Y*2/r0,seed&255)-.5)*amt;p.setXYZ(i,X*f,Y*f*sy,Z*f)}g.computeVertexNormals();k.add(g,mk,M(x,y,z))}
// --- dallanan iskelet
function grow(k,r,P,dir,len,rad,depth,o,tips,trunk){const wob=o.wob*len,mid=P.clone().addScaledVector(dir,len*.5).add(V((r()-.5)*wob,(r()-.5)*wob*.3,(r()-.5)*wob)),end=mid.clone().addScaledVector(dir,len*.5);
  const seg=LITE?5:o.seg;limb(k,o.bark,P,mid,rad,rad*.84,seg);limb(k,o.bark,mid,end,rad*.84,rad*.68,seg);
  if(depth<=0){tips.push(end);return}if(depth<=o.tipDepth)tips.push(mid);
  const n=o.split[0]+(r()<o.split[1]?1:0),az0=r()*6.283;
  for(let i=0;i<n;i++){const az=az0+i*6.283/n+(r()-.5)*.8,nd=dir.clone().multiplyScalar(o.up).add(V(Math.cos(az)*o.spread,(r()-.25)*.35,Math.sin(az)*o.spread)).normalize();grow(k,r,end,nd,len*(o.lf[0]+r()*o.lf[1]),rad*o.rf,depth-1,o,tips,false)}
  if(trunk&&o.leader)grow(k,r,end,dir.clone().add(V((r()-.5)*.25,0,(r()-.5)*.25)).normalize(),len*.75,rad*.72,depth-1,o,tips,true)}
const TO={
  oak:{h:[2.1,.9],rad:.34,depth:3,split:[2,.7],spread:1.0,up:.55,lf:[.62,.2],rf:.64,wob:.14,lean:.12,seg:8,bark:'bark',tipDepth:1,cards:[3,3],cr:.8,cs:[1.25,.65],droop:.05,mats:['lfOak','lfOak','lfOak2']},
  maple:{h:[2.5,.9],rad:.28,depth:3,split:[2,.55],spread:.7,up:1.0,lf:[.6,.16],rf:.65,wob:.1,lean:.1,seg:8,bark:'bark',tipDepth:1,cards:[4,3],cr:.75,cs:[1.15,.55],droop:0,mats:['lfMaple','lfMaple','lfOak']},
  birch:{h:[3.0,1.2],rad:.15,depth:3,split:[1,.8],spread:.45,up:1.5,lf:[.62,.15],rf:.66,wob:.05,lean:.4,seg:7,bark:'birch',tipDepth:2,cards:[2,2],cr:.55,cs:[.85,.4],droop:-.35,mats:['lfBirch'],leader:true},
  bare:{h:[2.0,.8],rad:.3,depth:4,split:[2,.5],spread:1.05,up:.45,lf:[.6,.16],rf:.62,wob:.22,lean:.28,seg:7,bark:'bark',tipDepth:0,cards:[0,.5],cr:.35,cs:[.5,.3],droop:0,mats:['lfDead']}};
function treeG(r,o){const k=new Kit(),tips=[],lean=V((r()-.5)*o.lean,1,(r()-.5)*o.lean).normalize();
  grow(k,r,V(0,-.35,0),lean,o.h[0]+r()*o.h[1],o.rad,o.depth,o,tips,true);
  const c=new THREE.Vector3();tips.forEach(t=>c.add(t));c.multiplyScalar(1/Math.max(1,tips.length));const by={};
  for(const t of tips){const n=Math.round((o.cards[0]+r()*o.cards[1])*(LITE?.6:1));for(let q=0;q<n;q++){const mk=pick(r,o.mats);(by[mk]=by[mk]||[]).push({p:t.clone().add(V((r()-.5)*2*o.cr,((r()-.5)*1.6+o.droop)*o.cr,(r()-.5)*2*o.cr)),s:o.cs[0]+r()*o.cs[1]})}}
  for(const mk in by)cards(k,mk,by[mk],c,r);return k.build()}
function bYew2(r){const k=new Kit(),col=r()<.5,hgt=col?4.5+r()*1.5:3+r();limb(k,'bark',V(0,-.3,0),V(0,1.1,0),.28,.22,7);
  const n=col?4:3;for(let q=0;q<n;q++){const y=1+q*(hgt-1)/n,rad=(col?.9:1.35)*(1-q/(n+1.5));blobSmooth(k,'yewCore',(r()-.5)*.2,y+.3,(r()-.5)*.2,rad,col?1.5:1.1,(r()*99)|0,.35)}
  const L=[],c=V(0,hgt*.55,0);for(let q=0;q<(LITE?50:90);q++){const a=r()*6.283,t=r(),y=.9+t*(hgt-.6),rad=(col?.95:1.45)*(1-t*.75)+.1;L.push({p:V(Math.cos(a)*rad,y,Math.sin(a)*rad),s:.8+r()*.5})}cards(k,'lfYew',L,c,r);return k.build()}
function bBush2(r){const k=new Kit(),mk=pick(r,['lfBush','lfBush','lfBeech','lfOak2']),L=[],cx=V(0,.55,0);blobSmooth(k,mk==='lfBeech'?'beechCore':'bushCore',0,.4,0,.55+r()*.2,.75,(r()*99)|0);
  for(let q=0;q<(LITE?16:28);q++){const a=r()*6.283,rad=.5+r()*.45;L.push({p:V(Math.cos(a)*rad,.25+r()*.75,Math.sin(a)*rad),s:.6+r()*.45})}cards(k,mk,L,cx,r);return k.build()}
function bHedge2(r){const k=new Kit();B(k,'beechCore',0,0,0,1.9,1.05,.7);const L=[];for(let q=0;q<(LITE?18:30);q++)L.push({p:V((r()-.5)*2.1,.25+r()*1.05,(r()-.5)*.9),s:.55+r()*.4});cards(k,'lfBeech',L,V(0,.5,0),r);return k.build()}
function bRock2(r){const k=new Kit();blobSmooth(k,'rockS',0,.1,0,.55+r()*.45,.62,(r()*99)|0,.5);if(r()<.6)blobSmooth(k,'rockS',.6,0,.25,.25+r()*.2,.7,(r()*99)|0,.5);return k.build()}
function bLeaves2(r){const k=new Kit(),by={};for(let q=0;q<(LITE?6:10);q++){const mk=pick(r,['lfOak','lfMaple','lfBirch','lfDead','lfOak2']);(by[mk]=by[mk]||[]).push(q)}
  for(const mk in by){const P=[],N=[],UV=[],I=[];let vi=0;for(const q of by[mk]){const x=(r()-.5)*1.2,z=(r()-.5)*1.2,y=.02+r()*.12,s=.5+r()*.5,a=r()*6.283,c=Math.cos(a)*s/2,sn=Math.sin(a)*s/2;
      for(const [a1,b1,tu,tw] of[[-1,-1,0,0],[1,-1,1,0],[1,1,1,1],[-1,1,0,1]]){P.push(x+a1*c-b1*sn,y,z+a1*sn+b1*c);N.push(0,1,0);UV.push(tu,tw)}I.push(vi,vi+1,vi+2,vi,vi+2,vi+3);vi+=4}
    const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(P,3));g.setAttribute('normal',new THREE.Float32BufferAttribute(N,3));g.setAttribute('uv',new THREE.Float32BufferAttribute(UV,2));g.setIndex(I);k.add(g,mk)}return k.build()}

// --- çeşitli Viktorya evleri: her varyasyon kendi ölçü ve kompozisyonuyla
function hipGeo(w,d,h,inset){const ix=Math.min(inset,w/2),iz=Math.min(inset,d/2),b=[[-w/2,0,-d/2],[w/2,0,-d/2],[w/2,0,d/2],[-w/2,0,d/2]],t=[[-w/2+ix,h,-d/2+iz],[w/2-ix,h,-d/2+iz],[w/2-ix,h,d/2-iz],[-w/2+ix,h,d/2-iz]],P=[];
  const tri=(a,b2,c)=>P.push(...a,...b2,...c);for(let i=0;i<4;i++){const j=(i+1)%4;tri(b[i],t[j],b[j]);tri(b[i],t[i],t[j])}
  if(w/2-ix>1e-3&&d/2-iz>1e-3){tri(t[0],t[2],t[1]);tri(t[0],t[3],t[2])}const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(P,3));g.computeVertexNormals();return g}
function rwin(k,x,y,z,ry,w,h,o={}){const fr=o.frame||'stone';k.with(M(x,y,z,ry),()=>{B(k,o.glass||'glassDark',0,0,.02,w,h,.04);
  for(const s of[-1,1])B(k,'sash',s*(w/2+.04),0,.07,.08,h,.08);B(k,'sash',0,h*.52,.07,w,.06,.06);B(k,'sash',0,0,.07,.05,h,.05);
  B(k,fr,0,h,.09,w+.34,.2,.18);B(k,fr,0,-.09,.11,w+.3,.09,.22);if(o.hood)k.add(new THREE.ConeGeometry((w+.4)*.72,.38,4),fr,M(0,h+.39,.05,Math.PI/4,0,0,1,1,.25))})}
const FACADE=['brick','brick','brickY','brickD','stone','plasterC','plasterG','plasterO','plasterB','brick'];
const HP=new Map();
function houseParams(r,style){const cot=style==='cottage',p={cot};
  p.w=cot?5.5+r()*3.5:3.8+r()*2.9;p.d=cot?4.8+r()*2.6:6+r()*3;p.fl=cot?(r()<.55?1:2):(r()<.22?2:r()<.78?3:4);p.fh=2.75+r()*.55;p.base=cot?.25+r()*.25:.35+r()*.8;
  p.wall=pick(r,FACADE);p.trim=pick(r,['trim','trimD','trimG','trimR','trim']);p.roofM=pick(r,['slate','slate','slateD','roofM2']);
  p.roof=pick(r,cot?['front','side','side','cross','hip']:['front','front','side','side','mansard','hip','cross']);p.pitch=.75+r()*.55;
  p.door=r()<.5?-1:1;p.doorOff=r()*.35;p.bay=r()<(cot?.35:.55)?(r()<.5?1:Math.min(2,p.fl)):0;p.oriel=!p.bay&&p.fl>=3&&r()<.4;
  p.lancet=r()<.45;p.dormers=(p.roof==='side'||p.roof==='mansard'||p.roof==='hip')?(r()*3|0):0;p.chims=1+(r()<.45?1:0)+(r()<.15?1:0);
  p.ed=r()<.5?1.6+r()*1.3:0;p.fancy=r()<.55;p.crest=r()<.35;p.turret=!cot&&p.w>5.5&&p.fl>=3&&r()<.35;p.porch=cot&&r()<.6;p.lit=.2+r()*.55;return p}
function houseFp(t,style){return v=>{const key=t+':'+v;let f=HP.get(key);if(!f){const p=houseParams(tplRng(t,v),style);f=[p.w/2,(p.d+p.ed)/2];HP.set(key,f)}return f}}
function bHouseG(r,style){const p=houseParams(r,style),k=new Kit(),{w,d,fl,fh,base}=p,W=p.wall,Tm=p.trim,H=base+fl*fh,L=()=>r()<p.lit?'glassLit':'glassDark',zf=d/2;
  const roofRise=p.roof==='front'?w*.5*p.pitch*1.35:d*.5*p.pitch;
  k.with(M(0,0,p.ed/2),()=>{
    plinth(k,0,0,w,d,base);B(k,W,0,base,0,w,fl*fh,d);for(let f=1;f<fl;f++)if(r()<.6)B(k,'stoneD',0,base+f*fh-.07,0,w+.06,.14,d+.06);
    const doorX=p.door*Math.max(0,w/2-.8-p.doorOff),bayW=Math.min(2.2,w*.46),bayX=clamp(-p.door*(w/2-bayW/2-.25),-w/2+bayW/2,w/2-bayW/2);
    B(k,'stoneD',doorX,0,zf+.42,1.2,base,.85);
    if(p.lancet)door(k,doorX,base,zf,0,.95,2.35,pick(r,['door','doorG','trimR']));else{B(k,pick(r,['door','doorG','trimR']),doorX,base,zf+.02,.95,2.2,.07);B(k,'stone',doorX,base+2.2,zf+.08,1.3,.24,.18);B(k,L(),doorX,base+2.24,zf+.05,.8,.3,.03)}
    if(p.porch){for(const s of[-1,1])B(k,Tm,doorX+s*.75,base,zf+1.3,.12,2.4,.12);gable(k,{x:doorX,y:base+2.4,z:zf+.75,w:1.8,d:1.3,rise:.9,roof:p.roofM,trim:Tm,back:false,crest:false,fin:r()<.5,fancy:p.fancy,ov:.12,ovz:.1})}
    const cols=[];const nOther=Math.max(0,Math.round((w-1.3)/1.75)-1);
    for(let i=0;i<nOther;i++){const span=[-w/2+.75,w/2-.75],x=lerp(span[0],span[1],(i+.5)/nOther)+(r()-.5)*.2;if(Math.abs(x-doorX)>1.05)cols.push(x)}
    const wW=[...Array(fl)].map(()=>.66+r()*.28);
    for(let f=0;f<fl;f++){const y0=base+f*fh,top=f===fl-1&&fl>2,hh=top?1.25:1.65,yy=y0+.75,lanc=p.lancet||(top&&r()<.35);
      const xs=f===0?cols:[doorX,...cols];
      for(const x of xs){if(p.bay&&f<p.bay&&Math.abs(x-bayX)<bayW/2+.35)continue;if(p.oriel&&f>=1&&f<3&&Math.abs(x-bayX)<1)continue;
        if(lanc)win(k,x,yy,zf,0,wW[f],hh+.2,{glass:L()});else rwin(k,x,yy,zf,0,wW[f],hh,{glass:L(),hood:r()<.25})}
      if(p.bay&&f<p.bay){B(k,W,bayX,y0,zf+.36,bayW-.5,fh-.02,.72);for(const s of[-1,1])k.add(BX(.8,fh-.02,.2),W,M(bayX+s*(bayW/2-.22),y0+(fh-.02)/2,zf+.3,s*Math.PI/4));
        rwin(k,bayX,yy,zf+.73,0,bayW-.85,1.6,{glass:L()})}
      if(p.oriel&&f===1){B(k,W,bayX,y0+.2,zf+.32,1.5,fh*.92,.64);rwin(k,bayX,yy+.1,zf+.65,0,.95,1.45,{glass:L()});k.add(new THREE.ConeGeometry(.6,.7,4),'stoneD',M(bayX,y0-.15,zf+.32,Math.PI/4,Math.PI,0,1.2,1,.5))}}
    if(p.bay&&p.bay<fl){B(k,p.roofM,bayX,base+p.bay*fh,zf+.42,bayW+.15,.2,.98);if(p.crest)for(let q=0;q<6;q++)B(k,'iron',bayX-bayW/2+q*bayW/5,base+p.bay*fh+.2,zf+.8,.03,.2,.03)}
    if(p.oriel)B(k,p.roofM,bayX,base+fh+.2+fh*.92,zf+.36,1.62,.16,.74);
    // arka ve yan pencereler
    for(let f=0;f<fl;f++)for(let i=0;i<Math.max(1,Math.round(w/2.4));i++)if(r()<.75)rwin(k,-w/2+(i+.5)*w/Math.max(1,Math.round(w/2.4))+(r()-.5)*.3,base+f*fh+.75,-d/2,Math.PI,.65,1.4,{glass:L()});
    if(p.cot||r()<.4)for(const s of[-1,1])if(r()<.6)for(let f=0;f<fl;f++)rwin(k,s*w/2,base+f*fh+.8,(r()-.5)*(d-2),s*Math.PI/2,.6,1.3,{glass:L()});
    // çatı
    if(p.roof==='front'){gable(k,{x:0,y:H,z:0,w,d,rise:roofRise,wall:W,roof:p.roofM,trim:Tm,fancy:p.fancy,crest:p.crest,ov:.25,ovz:.3});(p.lancet?win:rwin)(k,0,H+roofRise*.3,zf,0,.55,1.0,{glass:L()})}
    else if(p.roof==='side'||p.roof==='cross'){gable(k,{x:0,y:H,z:0,w:d,d:w,rise:roofRise,ry:Math.PI/2,wall:W,roof:p.roofM,trim:Tm,fancy:p.fancy,crest:p.crest,ov:.3,ovz:.25});
      if(p.roof==='cross'){const gw=Math.min(w*.5,3.2),gx=clamp(bayX,-w/2+gw/2,w/2-gw/2),gr=gw*.5*p.pitch*1.5;gable(k,{x:gx,y:H,z:d/4+.05,w:gw,d:d/2+.1,rise:gr,wall:W,roof:p.roofM,trim:Tm,back:false,fancy:p.fancy,crest:false,ov:.2,ovz:.3});win(k,gx,H+gr*.25,zf,0,.5,.95,{glass:L()})}}
    else if(p.roof==='mansard'){B(k,Tm,0,H-.04,0,w+.5,.18,d+.5);k.add(hipGeo(w+.4,d+.4,2.3,.6),p.roofM,M(0,H+.1,0));k.add(hipGeo(w-.8,d-.8,.6,(Math.min(w,d)-.8)/2),p.roofM,M(0,H+2.4,0));if(p.crest)B(k,'iron',0,H+3.0,0,.04,.12,d*.5)}
    else{const hr=Math.min(w,d)*.5*p.pitch*1.2;k.add(hipGeo(w+.5,d+.5,hr,Math.min(w,d)/2+.25),p.roofM,M(0,H,0));B(k,Tm,0,H-.1,0,w+.56,.16,d+.56)}
    // çatı pencereleri
    const used=[];for(let q=0;q<p.dormers;q++){const dx=(r()-.5)*(w-1.6);if(used.some(u=>Math.abs(u-dx)<1.4))continue;used.push(dx);const y0=p.roof==='mansard'?H+.35:H-.05,zz=p.roof==='mansard'?zf-.1:zf-.55;
      B(k,W==='stone'?'stone':'trimD',dx,y0,zz-.55,1.0,1.3,1.1);rwin(k,dx,y0+.2,zz,0,.6,.85,{glass:L()});gable(k,{x:dx,y:y0+1.3,z:zz-.55,w:1.15,d:1.2,rise:.55,roof:p.roofM,trim:Tm,back:false,crest:false,fin:r()<.5,ov:.1,ovz:.08,wall:'trimD'})}
    // bacalar
    for(let q=0;q<p.chims;q++){const s=q%2?-1:1,cx=(p.roof==='front'?(r()-.5)*(w-1.2):s*(w/2-.4)),cz=(p.roof==='front'?(q%2?-1:1)*(d/2-.6):(r()-.5)*(d-1.6));chimney(k,cx,H-.8,cz,roofRise+1.4+r()*1.4,pick(r,['brick','brickD',W==='stone'?'stone':'brick']))}
    // köşe kulesi
    if(p.turret){const tx=-p.door*(w/2-.15);CY(k,W,tx,base+fh,zf-.2,.85,.85,(fl-1)*fh,8,Math.PI/8);for(let f=1;f<fl;f++)win(k,tx,base+f*fh+.8,zf+.6,0,.4,1.2,{glass:L()});CO(k,p.roofM,tx,H,zf-.2,1.0,3.2,8,Math.PI/8);B(k,'iron',tx,H+3.1,zf-.2,.05,.8,.05)}});
  // arka ek
  if(p.ed>0){const ew=Math.min(w-.6,2.4+r()*1.8),ex=(r()<.5?-1:1)*(w-ew)/2*.8,eh=Math.min(fl,1+(r()<.4?1:0))*fh;k.with(M(0,0,p.ed/2),()=>{const ez=-d/2-p.ed/2;
    plinth(k,ex,ez,ew,p.ed,base);B(k,W,ex,base,ez,ew,eh,p.ed);k.add(BX(ew+.3,.14,p.ed+.3),p.roofM,M(ex,base+eh+.35,ez,0,-.32));rwin(k,ex,base+.8,ez-p.ed/2,Math.PI,.6,1.3,{glass:L()})})}
  return k.build()}
Object.assign(ASSETS.oak,{v:8,b:r=>treeG(r,TO.oak)});Object.assign(ASSETS.maple,{v:8,b:r=>treeG(r,TO.maple)});Object.assign(ASSETS.birch,{v:6,b:r=>treeG(r,TO.birch)});Object.assign(ASSETS.bare,{v:6,b:r=>treeG(r,TO.bare)});
Object.assign(ASSETS.yew,{v:5,b:bYew2});Object.assign(ASSETS.bush,{v:6,b:bBush2});Object.assign(ASSETS.hedge,{v:3,b:bHedge2});Object.assign(ASSETS.rock,{v:5,b:bRock2});Object.assign(ASSETS.leaves,{v:5,b:bLeaves2});
Object.assign(ASSETS.row,{n:'Kasaba evi',v:24,b:r=>bHouseG(r,'terrace'),fpv:houseFp('row','terrace')});
Object.assign(ASSETS.lodge,{n:'Köy evi',v:16,b:r=>bHouseG(r,'cottage'),fpv:houseFp('lodge','cottage')});

// =====================================================================
// 4c) VİKTORYA YAPI ÜRETİCİSİ — kullanıcının aracından taşınan bina üreticisi
//     (konak, kilise, şapel, sıra ev, kır evi). Her şablon rastgele tür
//     parametreleriyle üretilir; yakın için tam detay, uzak için hafif LOD.
// =====================================================================
const VIC=(()=>{
const PI=Math.PI,V2=THREE.Vector2,V3=THREE.Vector3;
// ---- palet ve malzemeler (gezegen MATS'ına eklenir) ----
const PAL=[
  {st:['#8d8a90','stone'],tr:'#a39f9f',rf:0},
  {st:['#a8977f','stone'],tr:'#bfb099',rf:1},
  {st:['#6f6d73','stone'],tr:'#8a8688',rf:2},
  {st:['#9a5a48','brick'],tr:'#bdb2a0',rf:0},
  {st:['#b39b76','brick'],tr:'#d3c7b0',rf:2},
  {st:['#7f8072','stone'],tr:'#9c9a8e',rf:1},
  {st:['#5f5c62','stone'],tr:'#7a7678',rf:2},
];
const RF=['#626674','#55505a','#4a4e5a'];
PAL.forEach((p,i)=>{MATS['vSt'+i]=mat({c:p.st[0],map:TEX[p.st[1]],ts:p.st[1]==='stone'?2.2:1.4});MATS['vTr'+i]=mat({c:p.tr,map:TEX.stone,ts:2.2,ro:.82})});
RF.forEach((c,i)=>{MATS['vRf'+i]=mat({c,map:TEX.slate,ts:1.2,uv:'roof',side:THREE.DoubleSide,ro:.78})});
Object.assign(MATS,{vIvyA:mat({c:'#8e3118',side:THREE.DoubleSide,ns:true}),vIvyG:mat({c:'#34421f',side:THREE.DoubleSide,ns:true})});

// ---- durum ----
let P,S,rnd,kit,MAP,WINS,IVA,IVG;
const rr=(a,b)=>a+(b-a)*rnd(), ri=(a,b)=>Math.floor(rr(a,b+1-1e-9)), pick=a=>a[Math.floor(rnd()*a.length)], chance=p=>rnd()<p;

// ---- geometri yardımcıları ----
const _q=new THREE.Quaternion(),_e=new THREE.Euler(),_v=new V3(),_s=new V3();
function T(x=0,y=0,z=0,ry=0,rx=0,rz=0,s=1){_e.set(rx,ry,rz,'YXZ');_q.setFromEuler(_e);if(typeof s==='number')_s.set(s,s,s);else _s.set(s[0],s[1],s[2]);return new THREE.Matrix4().compose(_v.set(x,y,z),_q,_s)}
const FM=(x,y,z,yaw)=>T(x,y,z,yaw);
const mul=(F,L)=>F.clone().multiply(L);
const box=(w,h,d)=>new THREE.BoxGeometry(w,h,d);
function add(m,g,F,L){if(L)g.applyMatrix4(L);if(F)g.applyMatrix4(F);kit.add(g,MAP[m]||m)}

// ---- sarmaşık tamponu (iki renk kümesi) ----
class Buf{constructor(){this.p=[]}
  quad(c,A,B){const v=[[c.x+A.x,c.y+A.y,c.z+A.z],[c.x+B.x,c.y+B.y,c.z+B.z],[c.x-A.x,c.y-A.y,c.z-A.z],[c.x-B.x,c.y-B.y,c.z-B.z]];for(const i of [0,1,2,0,2,3])this.p.push(...v[i])}
  geom(){const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(this.p,3));g.computeVertexNormals();return g}}

// sivri kemer
function archShape(w,h,k,yOff=0,n=6){const a=w/2,r=Math.max(a*k,a+1e-3),rise=Math.sqrt(r*r-(r-a)*(r-a)),s=Math.max(.05,h-rise);
 const pts=[new V2(-a,yOff),new V2(a,yOff),new V2(a,yOff+s)];const cx=a-r,t1=Math.acos((r-a)/r);
 for(let i=1;i<=n;i++){const t=t1*i/n;pts.push(new V2(cx+r*Math.cos(t),yOff+s+r*Math.sin(t)))}
 for(let i=1;i<=n;i++){const t=PI-t1+t1*i/n;pts.push(new V2(r-a+r*Math.cos(t),yOff+s+r*Math.sin(t)))}
 return {shape:new THREE.Shape(pts),pts,s,rise}}

// ---- parçalar ----
function win(F,w,h,o={}){
 const k=o.k??P.arch,b=.15,g=archShape(w,h,k),lit=o.lit??chance(P.lit);
 WINS.push({F:F.clone(),w,h:g.s+g.rise*.6,lit:!o.louver&&lit});
 if(HOOKS.vwin)return HOOKS.vwin({add,F,w,h,k,g,lit,o,P});
 add(o.louver?'glassDark':lit?'glassLit':'glassDark',new THREE.ShapeGeometry(g.shape),F,T(0,0,.04));
 const fr=archShape(w+2*b,h+2*b,k,-b);fr.shape.holes.push(new THREE.Path(g.pts));
 add('trim',new THREE.ExtrudeGeometry(fr.shape,{depth:o.depth??.24,bevelEnabled:false}),F);
 add('trim',box(w+2*b+.22,.12,.36),F,T(0,-b-.06,.16));
 if(o.louver){for(let y=.25;y<g.s+g.rise*.4;y+=.3)add('wood',box(w,.06,.1),F,T(0,y,.12,0,.5));return}
 if(w>.75){const mh=g.s+g.rise*.25;add('trim',box(.09,mh,.1),F,T(0,mh/2,.1));
  if(h>2.3)add('trim',box(w,.07,.09),F,T(0,g.s*.58,.1));
  if((w>1||o.twin)&&P.ornament>.25)add('trim',new THREE.TorusGeometry(w*.17,.045,5,12),F,T(0,g.s+g.rise*.5,.1))}
}
function rose(F,R,lit){
 const L=lit??chance(Math.min(1,P.lit+.2));WINS.push({F:F.clone(),w:R*1.6,h:R*1.6,lit:L,c:true});
 if(HOOKS.vrose)return HOOKS.vrose({add,F,R,lit:L,P});
 add(L?'glassLit':'glassDark',new THREE.CircleGeometry(R,24),F,T(0,0,.05));
 const sh=new THREE.Shape();sh.absarc(0,0,R+.24,0,2*PI);const ho=new THREE.Path();ho.absarc(0,0,R,0,2*PI,true);sh.holes.push(ho);
 add('trim',new THREE.ExtrudeGeometry(sh,{depth:.26,bevelEnabled:false,curveSegments:20}),F);
 for(let i=0;i<4;i++)add('trim',box(R*1.96,.07,.08),F,T(0,0,.1,0,0,i*PI/4));
 add('trim',new THREE.TorusGeometry(R*.34,.05,5,16),F,T(0,0,.12));
 if(R>.6)for(let i=0;i<8;i++){const a=i*PI/4+PI/8;add('trim',new THREE.TorusGeometry(R*.2,.035,4,10),F,T(Math.cos(a)*R*.66,Math.sin(a)*R*.66,.12))}
}
function finial(F,s=1,cross=false){
 add('iron',new THREE.CylinderGeometry(.03*s,.05*s,.9*s,6),F,T(0,.45*s,0));
 add('iron',new THREE.SphereGeometry(.075*s,7,5),F,T(0,.5*s,0));
 if(cross){add('iron',box(.07*s,.75*s,.07*s),F,T(0,1.15*s,0));add('iron',box(.42*s,.07*s,.07*s),F,T(0,1.28*s,0))}
 else add('iron',new THREE.ConeGeometry(.06*s,.32*s,6),F,T(0,1.05*s,0));
}
function pinnacle(F,s=1){
 if(HOOKS.pinnacle)return HOOKS.pinnacle({add,F,s});
 add('trim',box(.32*s,.7*s,.32*s),F,T(0,.35*s,0));
 add('trim',new THREE.ConeGeometry(.27*s,1.15*s,4),F,T(0,.7*s+.575*s,0,PI/4));
 add('iron',new THREE.ConeGeometry(.035*s,.3*s,5),F,T(0,1.95*s,0));
}
function gargoyle(F){
 add('trim',box(.36,.12,.5),F,T(0,.06,0));
 add('trim',new THREE.SphereGeometry(.22,7,5),F,T(0,.3,-.02,0,0,0,[1,.9,1.25]));
 add('trim',new THREE.SphereGeometry(.13,7,5),F,T(0,.52,.22));
 for(const s of [-1,1]){add('trim',new THREE.ConeGeometry(.035,.16,4),F,T(s*.07,.66,.2,0,-.3,s*.4));
  const ws=new THREE.Shape([new V2(0,0),new V2(.42,.32),new V2(.3,.06),new V2(.44,-.08),new V2(.12,-.04)]);
  add('trim',new THREE.ExtrudeGeometry(ws,{depth:.03,bevelEnabled:false}),F,T(s*.12,.32,-.1,s>0?-.35:PI+.35))}
}
function wallLantern(F,main){
 add('iron',box(.06,.06,.42),F,T(0,.26,.21));add('iron',box(.05,.3,.05),F,T(0,.12,.03));
 add('lamp',box(.22,.32,.22),F,T(0,.05,.42));add('iron',new THREE.ConeGeometry(.2,.2,4),F,T(0,.31,.42,PI/4));add('iron',box(.26,.04,.26),F,T(0,-.13,.42));
 const p=new V3(0,.05,.42).applyMatrix4(F);S.lights.push({x:p.x,y:p.y,z:p.z,main});
}
function cresting(R,y,z0,z1){
 const L=z1-z0;add('iron',box(.04,.04,L),R,T(0,y,(z0+z1)/2));add('iron',box(.03,.03,L),R,T(0,y+.22,(z0+z1)/2));
 const sp=.32;for(let i=0,z=z0;z<=z1+1e-3;z+=sp,i++){add('iron',box(.025,.3,.025),R,T(0,y+.13,z));
  if(i%4===0){add('iron',new THREE.ConeGeometry(.07,.42,4),R,T(0,y+.48,z));add('iron',new THREE.SphereGeometry(.05,6,4),R,T(0,y+.26,z))}
  else add('iron',new THREE.ConeGeometry(.04,.14,4),R,T(0,y+.34,z))}
}
function gableRoof(R,span,len,rise,o={}){
 const oe=o.oe??.45,og=o.og??.35,t=.18;
 const tri=new THREE.Shape([new V2(-span/2,0),new V2(span/2,0),new V2(0,rise)]);
 const at=new THREE.ExtrudeGeometry(tri,{depth:len,bevelEnabled:false});at.translate(0,0,-len/2);add(o.wallMat||'stone',at,R);
 const th=Math.atan2(rise,span/2),hyp=Math.hypot(rise,span/2),sl=hyp+oe,dx=Math.cos(th),dy=-Math.sin(th),nx=Math.sin(th),ny=Math.cos(th);
 for(const sd of [1,-1])add('roof',box(sl,t,len+2*og),R,T(sd*(dx*sl/2+nx*t/2),rise+dy*sl/2+ny*t/2,0,sd>0?0:PI,0,-th));
 add('roof',box(.22,.14,len+2*og),R,T(0,rise+t*.9,0));
 if(o.crest)cresting(R,rise+t+.07,-(len/2+og)+.2,len/2+og-.2);
 for(const e of [1,-1]){if(o.ends&&!o.ends(e))continue;const zE=e*(len/2+og-.03);
  if(o.barge){for(const sd of [1,-1])add('wood',box(sl*.97,.26,.07),R,T(sd*(dx*sl/2-nx*.1),rise+dy*sl/2-ny*.1,zE,sd>0?0:PI,0,-th));
   add('wood',new THREE.CylinderGeometry(.05,.02,.8,6),R,T(0,rise-.4,zE))}
  if(o.finial)finial(mul(R,T(0,rise+t,zE)),o.fs||1,o.cross)}
}

// ---- plan ----
function newPlan(){S={blocks:[],towers:[],bays:[],doors:[],dormers:[],chimneys:[],lights:[],markers:[]}}
function block(o){const b=Object.assign({ridge:'x',pitch:P.pitch,floors:P.floors,fh:P.floorH,winMode:'floors'},o);
 b.span=b.ridge==='x'?b.d:b.w;b.len=b.ridge==='x'?b.w:b.d;b.rise=b.span/2*Math.tan(b.pitch*PI/180);b.top=b.h+b.rise;S.blocks.push(b);return b}
function tower(o){const t=Object.assign({y0:0,floors:2,fh:P.floorH,spire:3,sides:8},o);t.rot=t.sides===4?PI/4:t.sides===8?PI/8:0;
 t.bodyTop=t.y0+(t.turret?0:.6)+t.floors*t.fh;t.top=t.bodyTop+.35+t.r*t.spire;S.towers.push(t);return t}
function bay(o){const q=Object.assign({},o);q.H=.6+q.floors*q.fh;q.dp=Math.min(q.dp,q.w/2-.4);q.top=q.H+1.5;
 const fw=q.w-2*q.dp,c=Math.cos(q.yaw),s=Math.sin(q.yaw);q.minx=q.minz=1e9;q.maxx=q.maxz=-1e9;
 for(const [px,pz] of [[-q.w/2,0],[-fw/2,q.dp],[fw/2,q.dp],[q.w/2,0]]){const x=q.x+c*px+s*pz,z=q.z-s*px+c*pz;q.minx=Math.min(q.minx,x);q.maxx=Math.max(q.maxx,x);q.minz=Math.min(q.minz,z);q.maxz=Math.max(q.maxz,z)}
 if(Math.abs(s)<.5){q.minz-=.05;q.maxz+=.05}else{q.minx-=.05;q.maxx+=.05}
 S.bays.push(q);return q}
function roofY(b,x,z){const off=b.ridge==='x'?Math.abs(z-b.z):Math.abs(x-b.x);return b.h+b.rise*Math.max(0,1-off/(b.span/2))}
function occluded(x,y,z,self){
 for(const b of S.blocks){if(b===self)continue;if(Math.abs(x-b.x)<b.w/2+.05&&Math.abs(z-b.z)<b.d/2+.05&&y<roofY(b,x,z)+.1)return true}
 for(const t of S.towers){if(t===self)continue;if(Math.hypot(x-t.x,z-t.z)<t.r+.05&&y>t.y0-(t.turret?1.3:0)&&y<t.bodyTop+t.r*t.spire*.5)return true}
 for(const q of S.bays){if(q===self)continue;if(x>q.minx&&x<q.maxx&&z>q.minz&&z<q.maxz&&y<q.top)return true}
 return false}
function faces(b){return [{yaw:0,cx:b.x,cz:b.z+b.d/2,w:b.w},{yaw:PI,cx:b.x,cz:b.z-b.d/2,w:b.w},{yaw:PI/2,cx:b.x+b.w/2,cz:b.z,w:b.d},{yaw:-PI/2,cx:b.x-b.w/2,cz:b.z,w:b.d}]}
function pdims(d){const ord=d.style==='simple'?2:d.style==='church'?4:3,st=d.style==='simple'?.14:.2,oW=d.w+2*st*ord,oH=d.h+.18*ord,Wg=oW+.5,hg=Wg*.45;return {ord,st,oW,oH,Wg,hg,apex:oH-.1+hg,dep:.18+.16*(ord-1)}}

// ---- türler ----
function genKonak(){
 const fh=P.floorH,F=P.floors,H=.6+F*fh,W=rr(11.5,14)*P.width,D=rr(8.5,10.5)*P.depth;
 const main=block({x:0,z:0,w:W,d:D,h:H,ridge:'x'});
 const sides=P.wings===2?[-1,1]:P.wings===1?[pick([-1,1])]:[];
 const ww0=rr(4.8,6)*P.width,ext0=rr(1.8,3),tallSide=(!P.symmetric&&sides.length&&chance(.45))?sides[0]:0;
 const wings=sides.map(s=>{const ww=P.symmetric?ww0:rr(4.6,6)*P.width,ext=P.symmetric?ext0:rr(1.6,3),fl=F+(s===tallSide?1:0);
  return block({x:s*(W/2+ww/2-1),z:ext/2,w:ww,d:D+ext,h:.6+fl*fh,floors:fl,ridge:'z',front:true,side:s})});
 const pw=Math.min(rr(4.4,5.6),W*.45),pd=rr(1.6,2.4),px=(P.symmetric||sides.length!==1)?0:-sides[0]*rr(.5,W*.14);
 block({x:px,z:D/2+pd/2-.75,w:pw,d:pd+1.5,h:H+(chance(.5)?fh*.45:0),ridge:'z',front:true,pinnacles:true,oneWin:true});
 const balc=P.balcony&&F>=2;
 S.doors.push({x:px,z:D/2+pd,yaw:0,w:rr(1.9,2.2),h:balc?Math.min(3,fh-.55):rr(3,3.4),style:'portal',balcony:balc,main:true});
 if(P.tower){const r=rr(1.7,2.15)*Math.min(1.15,P.width),tf=F+P.towerExtra,base={sides:P.towerSides,floors:tf,fh,spire:P.spire};
  if(P.symmetric){for(const s of [-1,1])tower({...base,x:px+s*(pw/2+r*.62),z:D/2+r*.3,r:r*.82})}
  else if(wings.length){const wg=wings[0],s=wg.side;
   if(chance(.5))tower({...base,x:wg.x+s*wg.w/2,z:wg.z+wg.d/2,r});else tower({...base,x:wg.x-s*(wg.w/2-r*.15),z:D/2+r*.45,r:r*.9})}
  else{const s=pick([-1,1]);tower({...base,x:s*(W/2-r*.4),z:D/2-r*.2,r})}}
 if(P.turrets){for(const b of (wings.length?wings:[main])){const z=b.z+b.d/2;
  for(const cx of [b.x-b.w/2,b.x+b.w/2]){if(S.towers.some(t=>Math.hypot(t.x-cx,t.z-z)<t.r+1.4))continue;
   tower({x:cx,z,r:.62,sides:8,floors:1,fh:Math.min(2.6,fh*.8),y0:b.h-fh*.9,spire:3.6,turret:true})}}}
 const cands=wings.map(wg=>({x:wg.x,z:wg.z+wg.d/2,yaw:0,w:Math.min(3.2,wg.w*.6)}));
 for(let [a,b2] of [[-W/2,px-pw/2],[px+pw/2,W/2]]){for(const wg of wings){const l=wg.x-wg.w/2,r=wg.x+wg.w/2;if(r<=a||l>=b2)continue;if(l<=a)a=Math.max(a,r);else b2=Math.min(b2,l)}
  if(b2-a>3.8)cands.push({x:(a+b2)/2,z:D/2,yaw:0,w:Math.min(3,b2-a-.8)})}
 if(!sides.includes(1))cands.push({x:W/2,z:0,yaw:PI/2,w:3});if(!sides.includes(-1))cands.push({x:-W/2,z:0,yaw:-PI/2,w:3});
 const okC=cands.filter(c=>!S.towers.some(t=>Math.hypot(c.x-t.x,c.z-t.z)<t.r+c.w/2+.3));
 for(let i=0;i<P.bays&&okC.length;i++){const c=okC.splice(Math.floor(rnd()*okC.length),1)[0];bay({...c,dp:rr(.95,1.25),floors:Math.min(F,2),fh})}
 let dx=[];for(let x=-W/2+1.6;x<=W/2-1.6;x+=.4){if(Math.abs(x-px)<pw/2+1.1)continue;if(wings.some(wg=>Math.abs(x-wg.x)<wg.w/2+1.1))continue;if(S.towers.some(t=>Math.hypot(x-t.x,D/2-t.z)<t.r+1.2))continue;dx.push(x)}
 const chosen=[];while(chosen.length<P.dormers&&dx.length){const x=pick(dx);chosen.push(x);dx=dx.filter(v=>Math.abs(v-x)>2.8)}
 for(const x of chosen)S.dormers.push({x,z:D/2-.55,y:H-.05,w:1.5});
 const cc=[[-W*.33,0,main],[W*.33,0,main],[-W*.1,-D*.2,main],[W*.12,-D*.2,main]];for(const wg of wings)cc.push([wg.x,wg.z-wg.d*.3,wg]);
 for(let i=0;i<P.chimneys&&cc.length;i++){const [x,z,b]=cc.splice(Math.floor(rnd()*cc.length),1)[0];S.chimneys.push({x,z,y0:b.h,top:roofY(b,x,z)+1.6})}
}
function genKilise(){
 const W=rr(8,10)*P.width,L=rr(18,24)*P.depth,Hn=rr(7.6,9.4),pit=Math.max(P.pitch,52);
 const nave=block({x:0,z:0,w:W,d:L,h:Hn,ridge:'z',floors:1,fh:Hn-.6,winMode:'tall',buttress:true,front:true,pinnacles:true,pitch:pit});
 if(chance(.65))block({x:0,z:-L*.18,w:W+rr(6,9),d:rr(5.5,7),h:Hn,ridge:'x',floors:1,fh:Hn-.6,winMode:'tall',buttress:true,rose:true,pitch:pit});
 tower({x:0,z:-L/2,r:W/2*.95,sides:8,floors:1,fh:Hn*.82-.6,spire:.75,apse:true});
 const tr=W*.36,dw=rr(2.3,2.6),dh=rr(3.8,4.2),tf=2+P.towerExtra,tfh=Hn*.55;
 if(P.tower&&chance(.5)){const t=tower({x:0,z:L/2+tr*.45,r:tr,sides:4,floors:tf,fh:tfh,spire:P.spire,belfry:true,cross:true});
  S.doors.push({x:0,z:t.z+tr*Math.cos(PI/4),yaw:0,w:dw,h:dh,style:'church',main:true})}
 else{nave.roseFront=true;S.doors.push({x:0,z:L/2,yaw:0,w:dw,h:dh,style:'church',main:true});
  if(P.tower){const s=pick([-1,1]),ts=P.towerSides===16?8:P.towerSides;tower({x:s*(W/2+tr*.35),z:L/2-tr*.9,r:tr*.9,sides:ts,floors:tf,fh:tfh,spire:P.spire,belfry:true,cross:true})}}
}
function genSapel(){
 const W=rr(5,6.2)*P.width,L=rr(7.5,9.5)*P.depth,H=rr(4.8,5.6),pit=Math.max(P.pitch,56);
 block({x:0,z:0,w:W,d:L,h:H,ridge:'z',floors:1,fh:H-.6,winMode:'tall',buttress:true,front:true,pinnacles:true,roseFront:true,pitch:pit});
 S.doors.push({x:0,z:L/2,yaw:0,w:1.6,h:2.8,style:'church',main:true});
 const s=pick([-1,1]);
 if(chance(.5))block({x:-s*(W/2+1.5),z:-L*.12,w:3.6,d:rr(3.6,4.4),h:H*.8,ridge:'x',floors:1,fh:H*.8-.6,winMode:'tall',pitch:pit});
 if(chance(.6))tower({x:0,z:-L/2,r:W/2*.88,sides:8,floors:1,fh:H*.8-.6,spire:.85,apse:true});
 if(P.tower){if(chance(.55))tower({x:s*(W/2+.2),z:L/2-1.3,r:1.35,sides:P.towerSides,floors:1+P.towerExtra,fh:3.1,spire:P.spire,belfry:true,cross:true});
  else tower({x:0,z:L*.12,r:.75,sides:8,floors:1,fh:1.9,y0:H+(W/2*Math.tan(pit*PI/180))*.55,spire:P.spire*1.3,turret:true,fleche:true,belfry:true,cross:true})}
}
function genSiraev(){
 const n=P.units,fh=P.floorH,F=P.floors,uw=rr(5,5.8)*P.width,D=rr(8.5,10)*P.depth,tot=n*uw,tallI=chance(.5)?ri(0,n-1):-1;
 const every=P.bays>0?Math.max(1,Math.round(n/P.bays)):0;let chim=0;
 for(let i=0;i<n;i++){const x=-tot/2+uw/2+i*uw,fl=F+(i===tallI?1:0),h=.6+fl*fh,s=i%2?1:-1;
  const b=block({x,z:0,w:uw+.01,d:D,h,floors:fl,ridge:'z',front:true});
  S.doors.push({x:x+s*uw*.26,z:D/2,yaw:0,w:1.25,h:2.5,style:'simple',main:i===Math.floor(n/2)});
  if(every&&i%every===0)bay({x:x-s*uw*.18,z:D/2,yaw:0,w:2.4,dp:.85,floors:Math.min(2,fl),fh});
  if(chim<P.chimneys&&(i%2===0||P.chimneys>=n)){chim++;S.chimneys.push({x,z:-D*.28,y0:h,top:roofY(b,x,-D*.28)+1.3})}}
 if(P.tower){const s=pick([-1,1]);tower({x:s*tot/2,z:D/2-.3,r:1.6,sides:P.towerSides,floors:F+P.towerExtra,fh,spire:P.spire})}
 if(P.turrets)for(const s of [-1,1]){const cx=s*tot/2;if(S.towers.some(t=>Math.hypot(t.x-cx,t.z-D/2)<t.r+1.2))continue;tower({x:cx,z:D/2,r:.6,sides:8,floors:1,fh:Math.min(2.5,fh*.8),y0:.6+F*fh-fh*.9,spire:3.6,turret:true})}
}
function genKirevi(){
 const fh=P.floorH*.92,F=Math.min(P.floors,2),H=.6+F*fh,W=rr(7,8.6)*P.width,D=rr(5.8,6.8)*P.depth,pit=Math.max(P.pitch,52);
 const main=block({x:0,z:0,w:W,d:D,h:H,floors:F,fh,ridge:'x',pitch:pit});
 const s=pick([-1,1]),px=s*W*.2;
 block({x:px,z:D/2+.5,w:3.4,d:3,h:H,floors:F,fh,ridge:'z',front:true,pitch:Math.min(pit+4,68),oneWin:true});
 S.doors.push({x:px,z:D/2+2,yaw:0,w:1.3,h:2.4,style:'simple',main:true});
 if(P.bays)bay({x:-s*W*.24,z:D/2,yaw:0,w:2.6,dp:.9,floors:1,fh});
 let dx=[];for(let x=-W/2+1.3;x<=W/2-1.3;x+=.4){if(Math.abs(x-px)<2.6)continue;if(P.bays&&Math.abs(x+s*W*.24)<1.6)continue;dx.push(x)}
 for(let i=0;i<P.dormers&&dx.length;i++){const x=pick(dx);S.dormers.push({x,z:D/2-.55,y:H-.05,w:1.4});dx=dx.filter(v=>Math.abs(v-x)>2.6)}
 const cx=[[-(W/2-.6),0],[W/2-.6,0],[W*.1,-D*.15]];for(let i=0;i<Math.min(P.chimneys,3);i++){const [x,z]=cx[i];S.chimneys.push({x,z,y0:H,top:roofY(main,x,z)+1.1})}
 if(P.tower)tower({x:-s*(W/2-.3),z:D/2-.3,r:1.3,sides:P.towerSides,floors:F+P.towerExtra,fh,spire:P.spire});
}
const GEN={konak:genKonak,kilise:genKilise,sapel:genSapel,siraev:genSiraev,kirevi:genKirevi};

// ---- inşa ----
function buildBlock(b){
 if(HOOKS.part)HOOKS.part(b);
 add('trim',box(b.w+.3,.6,b.d+.3),null,T(b.x,.3,b.z));
 add('stone',box(b.w,b.h,b.d),null,T(b.x,b.h/2,b.z));
 if(b.winMode!=='tall')for(let i=1;i<b.floors;i++)add('trim',box(b.w+.14,.16,b.d+.14),null,T(b.x,.6+i*b.fh,b.z));
 add('trim',box(b.w+.26,.26,b.d+.26),null,T(b.x,b.h-.13,b.z));
 const R=T(b.x,b.h,b.z,b.ridge==='x'?PI/2:0);
 const exposed=e=>{const v=new V3(0,b.rise*.4,e*(b.len/2+.45)).applyMatrix4(R);return !occluded(v.x,v.y,v.z,b)};
 const holy=P.type==='kilise'||P.type==='sapel';
 gableRoof(R,b.span,b.len,b.rise,{crest:P.ornament>.35&&b.span>3.5&&!holy,barge:P.bargeboards&&!holy,finial:P.ornament>.15,cross:holy,ends:exposed});
 for(const e of [1,-1]){if(!exposed(e))continue;
  const yawE=b.ridge==='z'?(e>0?0:PI):(e>0?PI/2:-PI/2);
  for(const sd of [1,-1]){const p=new V3(sd*(b.span/2-.12),0,e*(b.len/2-.12)).applyMatrix4(R);
   if(S.towers.some(t=>Math.hypot(t.x-p.x,t.z-p.z)<t.r+.9))continue;
   if(occluded(p.x+Math.sin(yawE)*.5,p.y+.3,p.z+Math.cos(yawE)*.5,b))continue;
   if((b.pinnacles||holy)&&P.ornament>.4)pinnacle(T(p.x,p.y,p.z),.9);
   else if(b.front&&P.gargoyles&&yawE===0)gargoyle(T(p.x,p.y,p.z,sd*.45))}}
 for(const f of faces(b)){faceWindows(b,f);if(P.ivy>0)ivyFace(b,f)}
 if(HOOKS.block)HOOKS.block({add,b,P,S,R,T,FM,occluded,faces,exposed});
}
function faceWindows(b,f){
 const nx=Math.sin(f.yaw),nz=Math.cos(f.yaw),rx=Math.cos(f.yaw),rz=-Math.sin(f.yaw);
 const at=(u,y)=>[f.cx+rx*u,y,f.cz+rz*u];
 const vis=(u,y,w)=>{for(const du of [-w/2,0,w/2]){const p=at(u+du,y);if(occluded(p[0]+nx*.35,p[1],p[2]+nz*.35,b))return false}return true};
 const Fr=(u,y)=>{const p=at(u,y);return FM(p[0],p[1],p[2],f.yaw)};
 const isGable=b.ridge==='z'?Math.abs(nx)<.5:Math.abs(nz)<.5;
 const doors=S.doors.filter(d=>Math.abs(Math.sin(d.yaw)-nx)<.01&&Math.abs(Math.cos(d.yaw)-nz)<.01&&Math.abs((d.x-f.cx)*nx+(d.z-f.cz)*nz)<.3&&Math.abs((d.x-f.cx)*rx+(d.z-f.cz)*rz)<f.w/2).map(d=>({d,u:(d.x-f.cx)*rx+(d.z-f.cz)*rz}));
 if(b.winMode==='tall'){
  if(isGable){const front=nz>.9;
   if((front&&b.roseFront)||b.rose){const R0=Math.min(b.span*.17,2.1);let cy=b.h*.72;for(const {d} of doors)cy=Math.max(cy,.6+pdims(d).apex+R0+.25);
    if(vis(0,cy,R0))rose(Fr(0,cy),R0);
    if(front&&f.w>6.5)for(const s of [-1,1]){const u=s*f.w*.32;if(vis(u,2.4,.7))win(Fr(u,2),.7,2.4)}}
   else if(!doors.length&&vis(0,b.h*.5,1)){win(Fr(0,1.8),1,b.h*.62);if(f.w>5)for(const s of [-1,1])if(vis(s*1.5,1.8,.75))win(Fr(s*1.5,1.8),.75,b.h*.48)}
   return}
  const sp=P.winSpacing*1.3,n=Math.max(1,Math.floor((f.w-1.5)/sp));
  for(let i=0;i<n;i++){const u=(i-(n-1)/2)*sp;if(vis(u,2.4,1))win(Fr(u,1.9),Math.min(1.25,P.winW*1.05),b.h*.55)}
  if(b.buttress)for(let i=0;i<=n;i++){const u=(i-n/2)*sp;if(Math.abs(u)>f.w/2-.2)continue;const p=at(u,0);if(occluded(p[0]+nx*.6,1,p[2]+nz*.6,b))continue;buttress(FM(p[0],0,p[2],f.yaw),b.h)}
  return}
 let n=b.oneWin?1:Math.floor((f.w-.8)/P.winSpacing);if(f.w<1.8)n=0;
 const sp=n>1?Math.min(P.winSpacing,(f.w-1.4)/(n-1)):0;
 for(let fl=0;fl<b.floors;fl++){const base=.6+fl*b.fh;
  for(let i=0;i<n;i++){const u=(i-(n-1)/2)*sp;
   let w=b.oneWin?Math.min(1.9,f.w*.4):P.winW,h=b.fh*(fl===0?.6:.56),y=base+(fl===0?.85:.75),twin=b.oneWin;
   const dn=doors.find(o=>Math.abs(o.u-u)<pdims(o.d).oW/2+w/2+.5);
   if(dn&&fl===0)continue;
   if(dn&&fl===1&&dn.d.balcony){w=Math.min(1.9,f.w*.42);h=b.fh*.74;y=base+.2;twin=true}
   if(!vis(u,y+h*.5,w))continue;
   win(Fr(u,y),w,h,{twin})}}
 if(isGable){const ah=Math.min(b.rise*.55,2.2),y=b.h+.35;
  if(ah>.9&&vis(0,y+ah*.4,.8)){if(b.oneWin&&P.ornament>.5)rose(Fr(0,y+ah*.45),Math.min(ah*.42,b.span*.16));else win(Fr(0,y),Math.min(.85,b.span*.16),ah)}}
}
function buttress(F,h){const b1=h*.72,b2=h*.3;
 add('stone',box(.6,b1,.95),F,T(0,b1/2,.47));add('trim',box(.66,.14,1),F,T(0,b1,.5,0,.5));
 add('stone',box(.48,b2,.55),F,T(0,b1+b2/2,.27));add('trim',box(.54,.12,.62),F,T(0,b1+b2,.3,0,.4));
 if(P.ornament>.45)pinnacle(mul(F,T(0,b1+b2,.27)),.75)}
function ivyFace(b,f){
 if(rnd()>P.ivy*1.4)return;
 const nx=Math.sin(f.yaw),nz=Math.cos(f.yaw),rx=Math.cos(f.yaw),rz=-Math.sin(f.yaw),R=new V3(rx,0,rz),U=new V3(0,1,0);
 const isGable=b.ridge==='z'?Math.abs(nx)<.5:Math.abs(nz)<.5,patches=Math.max(1,Math.round(P.ivy*f.w/3.2*rr(.6,1.4)));
 for(let p=0;p<patches;p++){let u=rr(-f.w/2+.3,f.w/2-.3),y=.05,spread=.3;
  const maxY=Math.min(b.h+(isGable?b.rise*.6:0)-.1,rr(.35,1.1)*b.h*(.45+P.ivy));
  while(y<maxY){for(let k=0;k<3;k++){const uu=u+rr(-spread,spread),yy=y+rr(-.12,.12);if(Math.abs(uu)>f.w/2-.04)continue;
    if(occluded(f.cx+rx*uu+nx*.3,yy,f.cz+rz*uu+nz*.3,b))continue;
    const off=.03+rnd()*.06,c=new V3(f.cx+rx*uu+nx*off,yy,f.cz+rz*uu+nz*off),a=rnd()*PI,s=rr(.12,.19);
    (chance(P.autumn)?IVA:IVG).quad(c,R.clone().multiplyScalar(Math.cos(a)*s).addScaledVector(U,Math.sin(a)*s),R.clone().multiplyScalar(-Math.sin(a)*s*.7).addScaledVector(U,Math.cos(a)*s*.7))}
   y+=.16;u+=rr(-.15,.15);spread=Math.min(.95,spread+.016)}}
}
function buildTower(t){
 if(HOOKS.part)HOOKS.part(null);
 const N=t.sides,H=t.bodyTop-t.y0,rot=t.rot;
 const cyl=(r1,r2,h,y)=>{const g=new THREE.CylinderGeometry(r1,r2,h,N);g.rotateY(rot);g.translate(t.x,y,t.z);return g};
 add('stone',cyl(t.r,t.r,H,t.y0+H/2));
 if(!t.turret){add('trim',cyl(t.r+.14,t.r+.14,.6,t.y0+.3));for(let i=1;i<t.floors;i++)add('trim',cyl(t.r+.07,t.r+.07,.16,t.y0+.6+i*t.fh))}
 else if(!t.fleche){const c=new THREE.ConeGeometry(t.r,1.3,N);c.rotateX(PI);c.rotateY(rot);c.translate(t.x,t.y0-.65,t.z);add('trim',c)}
 add('trim',cyl(t.r+.2,t.r+.12,.32,t.bodyTop+.16));
 const sh=t.r*t.spire,cone=new THREE.ConeGeometry(t.r*1.08,sh,N);cone.rotateY(rot);cone.translate(t.x,t.bodyTop+.32+sh/2,t.z);add('roof',cone);
 finial(T(t.x,t.bodyTop+.32+sh,t.z),t.turret?.6:t.apse?.7:1.1,t.cross);
 if(N===4&&!t.turret&&P.ornament>.3)for(let j=0;j<4;j++){const a=j*PI/2+rot;pinnacle(T(t.x+Math.sin(a)*t.r*.95,t.bodyTop+.32,t.z+Math.cos(a)*t.r*.95),.9)}
 if(N===8&&!t.turret&&!t.apse&&P.ornament>.55)for(let j=0;j<8;j+=2){const a=(j+.5)*PI/4+rot,d=t.r*Math.cos(PI/8);
  gableRoof(T(t.x+Math.sin(a)*(d-.2),t.bodyTop+.3,t.z+Math.cos(a)*(d-.2),a),t.r*.55,.9,t.r*.5,{oe:.1,og:.05,finial:true,fs:.5,ends:e=>e>0,wallMat:'trim'})}
 const apo=t.r*Math.cos(PI/N),fw=2*t.r*Math.sin(PI/N);
 const yaws=N<=8?[...Array(N)].map((_,j)=>(j+.5)*2*PI/N+rot):[0,PI/2,PI,-PI/2],dist=N<=8?apo:t.r;
 for(let i=0;i<t.floors;i++){const fy=t.y0+(t.turret?0:.6)+i*t.fh,bel=t.belfry&&i===t.floors-1;
  for(const yaw of yaws){const nx=Math.sin(yaw),nz=Math.cos(yaw),px=t.x+nx*dist,pz=t.z+nz*dist;
   if(i===0&&S.doors.some(d=>Math.hypot(d.x-px,d.z-pz)<1.2))continue;
   let w=Math.min(fw*.5,t.turret?.42:P.winW*.85,N>8?t.r*.5:9),h,y;
   if(t.apse){h=t.fh*.62;y=fy+1.2}else if(bel){w=Math.min(fw*.55,1.3);h=t.fh*.62;y=fy+t.fh*.2}else{h=Math.min(t.fh*.55,w*2.6);y=fy+t.fh*.28}
   if(t.turret&&t.fleche){w=Math.min(fw*.6,.5);h=t.fh*.7;y=fy+.2}
   if(occluded(px+nx*.4,y+h*.5,pz+nz*.4,t))continue;
   win(FM(px,y,pz,yaw),w,h,{louver:bel,depth:.18})}}
}
function buildBay(q){
 const F=FM(q.x,0,q.z,q.yaw),fw=q.w-2*q.dp;
 const ext=(pts,d,y,mat)=>{const g=new THREE.ExtrudeGeometry(new THREE.Shape(pts.map(p=>new V2(p[0],p[1]))),{depth:d,bevelEnabled:false});g.rotateX(PI/2);g.translate(0,y+d,0);add(mat,g,F)};
 const P0=[[-q.w/2,0],[-fw/2,q.dp],[fw/2,q.dp],[q.w/2,0]],Pb=(o)=>[[-q.w/2-o,0],[-fw/2-o*.4,q.dp+o],[fw/2+o*.4,q.dp+o],[q.w/2+o,0]];
 ext(P0,q.H,0,'stone');ext(Pb(.1),.6,0,'trim');for(let i=1;i<q.floors;i++)ext(Pb(.06),.16,.6+i*q.fh-.08,'trim');ext(Pb(.14),.26,q.H-.26,'trim');
 const sx=(-q.w/2-fw/2)/2;
 for(let fl=0;fl<q.floors;fl++){const y=.6+fl*q.fh+(fl?.75:.85),h=q.fh*(fl?.56:.6);
  win(mul(F,FM(0,y,q.dp,0)),Math.min(fw*.62,1.2),h,{depth:.16});
  for(const s of [-1,1])win(mul(F,FM(-s*sx,y,q.dp/2,s*PI/4)),Math.min(q.dp*1.41*.55,.75),h,{depth:.16})}
 const Pr=Pb(.22),yb=q.H,ya=q.H+1.25,pos=[];
 for(let i=0;i<3;i++){const a=Pr[i],c=Pr[i+1];pos.push(a[0],yb,a[1],c[0],yb,c[1],0,ya,-.1)}
 const g=new THREE.BufferGeometry();g.setAttribute('position',new THREE.Float32BufferAttribute(pos,3));g.computeVertexNormals();add('roof',g,F);
 if(P.ornament>.3)finial(mul(F,T(0,ya-.05,-.1)),.6);
}
function buildDormer(dm){
 const F=FM(dm.x,dm.y,dm.z,0),w=dm.w,dd=2.6,h=1.8;
 add('stone',box(w,h,dd),F,T(0,h/2,-dd/2));
 gableRoof(mul(F,T(0,h,-dd/2)),w,dd,w/2*Math.tan(58*PI/180),{oe:.2,og:.2,barge:P.bargeboards,finial:P.ornament>.15,fs:.7,ends:e=>e>0});
 win(mul(F,T(0,.3,0)),Math.min(.7,w*.5),1.2,{depth:.18});
}
function buildChimney(c){
 const h=c.top-c.y0;add('stone',box(.95,h,.62),null,T(c.x,c.y0+h/2,c.z));
 add('trim',box(1.05,.12,.72),null,T(c.x,c.top-.5,c.z));add('trim',box(1.12,.16,.8),null,T(c.x,c.top,c.z));
 const n=chance(.5)?2:3;for(let i=0;i<n;i++)add('trim',new THREE.CylinderGeometry(.11,.14,.55,8),null,T(c.x+(i-(n-1)/2)*.3,c.top+.35,c.z));
}
function portal(d){
 const F=FM(d.x,.6,d.z,d.yaw),F0=FM(d.x,0,d.z,d.yaw),k=Math.min(P.arch,1.9),D=pdims(d),a=archShape(d.w,d.h,k);
 if(HOOKS.part)HOOKS.part(null);
 if(HOOKS.portal)HOOKS.portal({add,F,d,D,a,k,P});else{
 add('glassLit',new THREE.ShapeGeometry(a.shape),F,T(0,0,.03));
 add('wood',box(d.w,a.s,.1),F,T(0,a.s/2,.09));add('iron',box(.05,a.s,.13),F,T(0,a.s/2,.1));
 for(const s of [-1,1])add('iron',new THREE.TorusGeometry(.08,.016,4,10),F,T(s*.18,a.s*.5,.16));
 for(let i=0;i<D.ord;i++){const o=archShape(d.w+2*D.st*(i+1),d.h+.18*(i+1),k,-.03);o.shape.holes.push(new THREE.Path(archShape(d.w+2*D.st*i,d.h+.18*i,k).pts));
  add('trim',new THREE.ExtrudeGeometry(o.shape,{depth:.18+.16*i,bevelEnabled:false}),F)}}
 const by=Math.max(P.floorH-.05,D.oH+.12);
 if(d.style!=='simple')for(const s of [-1,1]){const x=s*(D.oW/2+.18),top=d.balcony?by-.2:D.oH-.1;
  add('trim',box(.36,top,D.dep+.1),F,T(x,top/2,(D.dep+.1)/2));if(!d.balcony&&P.ornament>.3)pinnacle(mul(F,T(x,top,(D.dep+.1)/2)),.8)}
 if(d.style==='church'||(d.style==='portal'&&!d.balcony)){
  const tri=new THREE.Shape([new V2(-D.Wg/2,0),new V2(D.Wg/2,0),new V2(0,D.hg)]);
  add('trim',new THREE.ExtrudeGeometry(tri,{depth:D.dep-.08,bevelEnabled:false}),F,T(0,D.oH-.1,0));
  finial(mul(F,T(0,D.apex,(D.dep-.08)/2)),.7,d.style==='church');
  if(P.ornament>.5)rose(mul(F,T(0,D.oH-.1+D.hg*.36,D.dep-.08)),D.hg*.2)}
 if(d.style==='simple'){gableRoof(mul(F,T(0,D.oH+.15,.6)),D.oW+.6,1.2,.6,{oe:.15,og:.05,wallMat:'wood',barge:P.bargeboards,finial:P.ornament>.3,fs:.5,ends:e=>e>0});
  for(const s of [-1,1])add('wood',box(.08,.6,.08),F,T(s*(D.oW/2+.15),D.oH-.1,.45,0,-.6))}
 if(d.balcony){const bw=D.oW+1.4,bd=1.3;add('trim',box(bw,.2,bd),F,T(0,by-.1,bd/2));
  for(const s of [-1,1]){add('iron',box(.06,.06,bd),F,T(s*bw/2,by+.95,bd/2));for(let z=.1;z<bd;z+=.2)add('iron',box(.025,.95,.025),F,T(s*bw/2,by+.47,z))}
  add('iron',box(bw,.06,.06),F,T(0,by+.95,bd-.03));for(let x=-bw/2;x<=bw/2+1e-3;x+=.2)add('iron',box(.025,.95,.025),F,T(x,by+.47,bd-.03));
  for(const s of [-1,1])add('iron',new THREE.SphereGeometry(.06,6,4),F,T(s*bw/2,by+1.02,bd-.03))}
 const lx=d.style==='simple'?D.oW/2+.45:D.oW/2+.75;
 for(const s of [-1,1])wallLantern(mul(F,T(s*lx,Math.min(a.s*.9+.3,2.3),0)),d.main);
 const sw=d.style==='simple'?D.oW+.5:D.oW+1.2;
 for(let j=0;j<3;j++){const top=.6-.2*j,dz=D.dep*.4+.9+.4*j;add('trim',box(sw,top,dz),F0,T(0,top/2,dz/2))}
 d.stepEnd=d.z+D.dep*.4+2.1;
}
function bounds(){const a={minX:1e9,maxX:-1e9,minZ:1e9,maxZ:-1e9,maxY:0};
 const ex=(x0,x1,z0,z1,y)=>{a.minX=Math.min(a.minX,x0);a.maxX=Math.max(a.maxX,x1);a.minZ=Math.min(a.minZ,z0);a.maxZ=Math.max(a.maxZ,z1);a.maxY=Math.max(a.maxY,y)};
 for(const b of S.blocks)ex(b.x-b.w/2,b.x+b.w/2,b.z-b.d/2,b.z+b.d/2,b.top);
 for(const t of S.towers)ex(t.x-t.r,t.x+t.r,t.z-t.r,t.z+t.r,t.top);
 for(const q of S.bays)ex(q.minx,q.maxx,q.minz,q.maxz,q.top);
 for(const d of S.doors)ex(d.x-1,d.x+1,d.z,d.stepEnd||d.z+2,0);
 for(const c of S.chimneys)a.maxY=Math.max(a.maxY,c.top+.6);return a}

// ---- uzak görünüm (LOD): kütleler, çatılar ve düz pencere camları ----
function buildLo(){
 for(const b of S.blocks){add('stone',box(b.w,b.h,b.d),null,T(b.x,b.h/2,b.z));
  const R=T(b.x,b.h,b.z,b.ridge==='x'?PI/2:0),tri=new THREE.Shape([new V2(-b.span/2-.3,-.05),new V2(b.span/2+.3,-.05),new V2(0,b.rise+.1)]);
  const g=new THREE.ExtrudeGeometry(tri,{depth:b.len+.5,bevelEnabled:false});g.translate(0,0,-(b.len+.5)/2);add('roof',g,R)}
 for(const t of S.towers){const H=t.bodyTop-t.y0,N=Math.min(t.sides,8);const c=new THREE.CylinderGeometry(t.r,t.r,H,N);c.rotateY(t.rot);add('stone',c,null,T(t.x,t.y0+H/2,t.z));
  const sh=t.r*t.spire,k=new THREE.ConeGeometry(t.r*1.08,sh,N);k.rotateY(t.rot);add('roof',k,null,T(t.x,t.bodyTop+.32+sh/2,t.z))}
 for(const q of S.bays)add('stone',box(q.maxx-q.minx,q.H,q.maxz-q.minz),null,T((q.minx+q.maxx)/2,q.H/2,(q.minz+q.maxz)/2));
 for(const c of S.chimneys){const h=c.top-c.y0;add('stone',box(.95,h,.62),null,T(c.x,c.y0+h/2,c.z))}
 if(HOOKS.lo)return HOOKS.lo({add,S,P,T,FM,occluded});
 for(const w of WINS){const g=new THREE.PlaneGeometry(w.w,w.h);add(w.lit?'glassLit':'glassDark',g,w.F,T(0,w.c?0:w.h/2,.08))}
}

// ---- tür başına rastgele parametreler (gezegen ölçeğine ayarlı) ----
function params(type){
 const p={type,pitch:rr(48,64),winSpacing:rr(2.4,3.2),winW:rr(.85,1.25),arch:rr(1.2,2.4),lit:rr(.25,.7),ornament:rr(.25,.9),
  gargoyles:chance(.25),bargeboards:chance(.6),ivy:chance(.55)?rr(.15,.7):0,autumn:rr(.55,1),towerSides:pick([4,8,8,16]),spire:rr(2.2,4),
  floors:2,floorH:3.2,width:1,depth:1,wings:0,units:1,symmetric:false,tower:false,towerExtra:1,turrets:false,bays:0,dormers:0,chimneys:1,balcony:false,
  pal:Math.floor(rnd()*PAL.length)};
 if(type==='siraev')Object.assign(p,{floors:ri(2,3),floorH:rr(3,3.4),units:pick([1,1,1,2,2,2,3]),tower:chance(.1),towerExtra:ri(0,1),turrets:chance(.3),bays:ri(0,2),chimneys:ri(1,3),width:rr(.85,1.05),depth:rr(.8,.95)});
 else if(type==='kirevi')Object.assign(p,{floors:ri(1,2),floorH:rr(2.9,3.3),bays:chance(.6)?1:0,dormers:ri(0,2),chimneys:ri(1,2),tower:chance(.15),towerExtra:1,width:rr(.85,1.1),depth:rr(.9,1.05)});
 else if(type==='konak')Object.assign(p,{floors:ri(2,3),floorH:rr(3.2,3.6),wings:pick([0,1,1,2]),symmetric:chance(.3),tower:chance(.75),towerExtra:ri(0,2),turrets:chance(.45),bays:ri(0,2),dormers:ri(0,3),chimneys:ri(2,4),balcony:chance(.5),width:rr(.8,.95),depth:rr(.85,1)});
 else if(type==='kilise')Object.assign(p,{pitch:rr(54,62),width:rr(.75,.9),depth:rr(.7,.85),tower:chance(.85),towerExtra:ri(0,1),towerSides:pick([4,8]),ornament:rr(.5,.95),pal:pick([0,1,2,5,6])});
 else if(type==='sapel')Object.assign(p,{pitch:rr(56,64),width:rr(.85,1),depth:rr(.85,1),tower:chance(.8),towerExtra:ri(0,1),ornament:rr(.45,.95),pal:pick([0,2,5,6])});
 return p}
function plan(type,r){rnd=r;P=params(type);newPlan();GEN[type]();for(const d of S.doors)d.stepEnd=d.z+pdims(d).dep*.4+2.1;
 const bb=bounds();return {bb,cx:(bb.minX+bb.maxX)/2,cz:(bb.minZ+bb.maxZ)/2}}
const FP=new Map();
function fp(type,r,key){let f=FP.get(key);if(!f){const {bb}=plan(type,r);f=[(bb.maxX-bb.minX)/2,(bb.maxZ-bb.minZ)/2];FP.set(key,f)}return f}
function build(type,r){
 const {cx,cz}=plan(type,r);const pi=P.pal,pal=PAL[pi];
 MAP={stone:'vSt'+pi,trim:'vTr'+pi,roof:'vRf'+pal.rf,iron:'iron',wood:'wood',glassLit:'glassLit',glassDark:'glassDark',lamp:'lampGlow'};
 if(HOOKS.map)HOOKS.map(MAP,type,pi,P,S);
 WINS=[];IVA=new Buf();IVG=new Buf();
 const off=M(-cx,0,-cz);
 kit=new Kit();kit.with(off,()=>{
  S.blocks.forEach(buildBlock);S.towers.forEach(buildTower);S.bays.forEach(buildBay);S.dormers.forEach(buildDormer);S.chimneys.forEach(buildChimney);S.doors.forEach(portal);
  if(IVA.p.length)kit.add(IVA.geom(),'vIvyA');if(IVG.p.length)kit.add(IVG.geom(),'vIvyG')});
 const hi=kit.build();
 kit=new Kit();kit.with(off,buildLo);const lo=kit.build();
 Object.defineProperty(hi,'_lo',{value:lo});hi.userData.vic=type;kit=null;return hi}
return {build,fp,plan,PAL};
})();

// gezegen varlıklarını kullanıcının üreticisine bağla (tür → Viktorya yapı türü)
let BSEED=0;const VIC_T=['row','lodge','manor','church','chapel'];
const vrng=(t,i)=>BSEED?mulberry32(hash2(i+1,BSEED,t.charCodeAt(0)*7+t.length*131)):tplRng(t,i);
function vicReseed(s){BSEED=s|0;for(const k of [...TPL.keys()])if(VIC_T.includes(k.split(':')[0])){const e=TPL.get(k);for(const g of [e.grp,e.grp._lo])if(g)g.traverse(o=>{if(o.geometry)o.geometry.dispose()});TPL.delete(k)}}
for(const [t,vt,v,n] of [['row','siraev',16,'Sıra ev (Viktorya)'],['lodge','kirevi',12,'Kır evi (Viktorya)'],['manor','konak',6,'Konak (Viktorya)'],['church','kilise',3,'Kilise (Viktorya)'],['chapel','sapel',4,'Mezarlık şapeli (Viktorya)']])
  Object.assign(ASSETS[t],{n,v,b:(r,i)=>VIC.build(vt,vrng(t,i)),fpv:i=>VIC.fp(vt,vrng(t,i),t+':'+i+':'+BSEED),vic:vt});

export {THREE, MATS, ASSETS, TEX, tpl, tplRng, mulberry32, hash2, vnoise, pick, Kit, B, CY, M, arch, win, blob, limb, branch, HOOKS};
