// Gezegen çekirdeği: kullanıcının "Neogotik Gezegen" editöründen (claude.ai artifact R8DgVTkJEU3h31GE9iVirQ)
// kelimesi kelimesine kopyalandı. Değiştirme: Godot'daki gezegen editördekiyle aynı çıksın diye kod aynı kalmalı.
// Editörde THREE'ye bağlı değil; burada Node'da çalışır. Arazinin (genTerrain) arkasından yerleşimler ve yollar
// (genSettlements, editörün P1 bölümünün devamı) da aynen kopyalandı; yapıların ayak izi için planet_assets.mjs'nin ASSETS'i gerekir.
import {ASSETS, pick} from './planet_assets.mjs';

export function mulberry32(a){return function(){a|=0;a=a+0x6D2B79F5|0;let t=Math.imul(a^a>>>15,1|a);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296}}
export function hash2(i,j,k=0){let h=(Math.imul(i|0,374761393)+Math.imul(j|0,668265263)+Math.imul(k|0,2246822519))|0;h=Math.imul(h^(h>>>13),1274126177);return (h^(h>>>16))>>>0}
export const clamp=(v,a,b)=>Math.max(a,Math.min(b,v));
export const lerp=(a,b,t)=>a+(b-a)*t;

const T=2;                                   // 1 kare = 2 m (varlık ayak izleri bu birimde)
const R=1250,G=384,GV=G+1,TN=8,TC=G/TN;      // yarıçap 1250 m (çap 2,5 km); yüz başına 384 hücre
const CELLMIN=R*Math.PI/2/G*.7;
const GT=[
  {k:'g',n:'Sonbahar çimeni',c:'#6b6834',lf:.25},
  {k:'l',n:'Yaprak örtüsü',c:'#8a461c',lf:.9},
  {k:'o',n:'Sonbahar ormanı',c:'#6e3c18',lf:.7},
  {k:'k',n:'Kara orman',c:'#3c3125',lf:.35},
  {k:'d',n:'Toprak yol',c:'#6a4f33'},
  {k:'c',n:'Arnavut kaldırımı',c:'#5c5852',pv:1},
  {k:'f',n:'Taş döşeme',c:'#888275',pv:2},
  {k:'m',n:'Bataklık',c:'#4a4430',lf:.15},
  {k:'h',n:'Funda bozkırı',c:'#604756',lf:.1},
  {k:'t',n:'Tarla',c:'#5c4028'},
  {k:'s',n:'Kum ve kıyı',c:'#a39070'},
  {k:'r',n:'Kaya',c:'#706c66'},
];
const GI={};GT.forEach((g,i)=>GI[g.k]=i);
const PAVED=new Set([GI.c,GI.f,GI.d]);

// --- vektör yardımcıları (dizi [x,y,z])
const vadd=(a,b)=>[a[0]+b[0],a[1]+b[1],a[2]+b[2]],vsub=(a,b)=>[a[0]-b[0],a[1]-b[1],a[2]-b[2]],vsc=(a,s)=>[a[0]*s,a[1]*s,a[2]*s];
const vdot=(a,b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2],vcross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
const vlen=a=>Math.hypot(a[0],a[1],a[2]),vnorm=a=>{const l=vlen(a)||1;return[a[0]/l,a[1]/l,a[2]/l]};
const sstep=t=>t*t*(3-2*t);
const REF=vnorm([.31,.92,.24]);
function frameEZ(u){const E=vnorm(vcross(REF,u));return[E,vcross(E,u)]}
function distSeg(px,py,ax,ay,bx,by){const dx=bx-ax,dy=by-ay,t=clamp(((px-ax)*dx+(py-ay)*dy)/((dx*dx+dy*dy)||1),0,1);return Math.hypot(px-ax-t*dx,py-ay-t*dy)}
function slerpDir(a,b,t){const d=clamp(vdot(a,b),-1,1),w=Math.acos(d);if(w<1e-6)return a.slice();const s=Math.sin(w),k1=Math.sin((1-t)*w)/s,k2=Math.sin(t*w)/s;return[a[0]*k1+b[0]*k2,a[1]*k1+b[1]*k2,a[2]*k1+b[2]*k2]}
const arcM=(a,b)=>Math.acos(clamp(vdot(a,b),-1,1))*R;

// --- 3B değer gürültüsü (permütasyon tablosu)
let PERM=new Uint16Array(1024),VAL=new Float32Array(256);
function initNoise(seed){const r=mulberry32(seed);const p=[...Array(256).keys()];for(let i=255;i>0;i--){const j=(r()*(i+1))|0;const t=p[i];p[i]=p[j];p[j]=t}for(let i=0;i<1024;i++)PERM[i]=p[i&255];for(let i=0;i<256;i++)VAL[i]=r()}
function vn3(x,y,z){const xi=Math.floor(x),yi=Math.floor(y),zi=Math.floor(z),xf=x-xi,yf=y-yi,zf=z-zi,u=xf*xf*(3-2*xf),v=yf*yf*(3-2*yf),w=zf*zf*(3-2*zf);
  const X=xi&255,Y=yi&255,Z=zi&255,A=PERM[X]+Y,AA=PERM[A]+Z,AB=PERM[A+1]+Z,B=PERM[X+1]+Y,BA=PERM[B]+Z,BB=PERM[B+1]+Z;
  const l1=VAL[PERM[AA]]+(VAL[PERM[BA]]-VAL[PERM[AA]])*u,l2=VAL[PERM[AB]]+(VAL[PERM[BB]]-VAL[PERM[AB]])*u,l3=VAL[PERM[AA+1]]+(VAL[PERM[BA+1]]-VAL[PERM[AA+1]])*u,l4=VAL[PERM[AB+1]]+(VAL[PERM[BB+1]]-VAL[PERM[AB+1]])*u;
  const m1=l1+(l2-l1)*v,m2=l3+(l4-l3)*v;return m1+(m2-m1)*w}
function fbm3(x,y,z,o){let s=0,a=.5,f=1,n=0;for(let i=0;i<o;i++){s+=a*vn3(x*f+i*17.3,y*f,z*f);n+=a;a*=.5;f*=2.03}return s/n}

// --- küp-küre eşlemesi (eş-açılı)
function cubeDir(f,a,b,out){const ta=Math.tan(a*Math.PI/4),tb=Math.tan(b*Math.PI/4);let x,y,z;
  switch(f){case 0:x=1;y=tb;z=-ta;break;case 1:x=-1;y=tb;z=ta;break;case 2:x=ta;y=1;z=-tb;break;case 3:x=ta;y=-1;z=tb;break;case 4:x=ta;y=tb;z=1;break;default:x=-ta;y=tb;z=-1}
  const l=Math.hypot(x,y,z);out[0]=x/l;out[1]=y/l;out[2]=z/l;return out}
function faceOf(x,y,z){const ax=Math.abs(x),ay=Math.abs(y),az=Math.abs(z);if(ax>=ay&&ax>=az)return x>0?0:1;if(ay>=az)return y>0?2:3;return z>0?4:5}
function faceCoords(f,x,y,z){let ax,ta,tb;
  switch(f){case 0:ax=x;if(ax<=1e-6)return null;ta=-z/ax;tb=y/ax;break;case 1:ax=-x;if(ax<=1e-6)return null;ta=z/ax;tb=y/ax;break;
    case 2:ax=y;if(ax<=1e-6)return null;ta=x/ax;tb=-z/ax;break;case 3:ax=-y;if(ax<=1e-6)return null;ta=x/ax;tb=z/ax;break;
    case 4:ax=z;if(ax<=1e-6)return null;ta=x/ax;tb=y/ax;break;default:ax=-z;if(ax<=1e-6)return null;ta=-x/ax;tb=y/ax}
  return[Math.atan(ta)*4/Math.PI,Math.atan(tb)*4/Math.PI]}
const DIR=[],H=[],Ty=[];let baseH=null,baseT=null;
function gridPos(x,y,z){const f=faceOf(x,y,z),fc=faceCoords(f,x,y,z);return{f,gi:clamp((fc[0]+1)*.5*G,0,G-1e-4),gj:clamp((fc[1]+1)*.5*G,0,G-1e-4)}}
function sampleH(x,y,z){const {f,gi,gj}=gridPos(x,y,z),i=gi|0,j=gj|0,u=gi-i,v=gj-j,h=H[f],o=j*GV+i;return(h[o]+(h[o+1]-h[o])*u)*(1-v)+(h[o+GV]+(h[o+GV+1]-h[o+GV])*u)*v}
function sampleT(x,y,z){const {f,gi,gj}=gridPos(x,y,z);return Ty[f][Math.round(gj)*GV+Math.round(gi)]}

// --- temel arazi: kıtalar, sıradağlar, nem, ormanlar
function baseAt(x,y,z){const c=fbm3(x*1.35+11,y*1.35,z*1.35,4),e=(c-.475)*3.2;let h;
  if(e<=0)return[Math.max(-60,e*90-1.2),GI.s];
  const rid=1-Math.abs(vn3(x*4.6+3,y*4.6,z*4.6)*2-1),det=vn3(x*19,y*19,z*19),m=sstep(clamp(e*2.4,0,1));
  h=e*30+rid*rid*rid*80*m+(det-.5)*5+1;
  const moist=fbm3(x*2.6-5,y*2.6+7,z*2.6,3),fo=fbm3(x*6.5+2,y*6.5,z*6.5-3,3);let t;
  if(h<2.2)t=GI.s;else if(h>62)t=GI.r;else if(h>38)t=fo>.55?GI.k:GI.h;else if(moist>.62&&h<12)t=GI.m;
  else if(fo>.54)t=moist>.52?GI.k:GI.o;else t=vn3(x*30,y*30,z*30)>.68?GI.l:GI.g;
  return[h,t]}
function genTerrain(seed){initNoise(seed);const tmp=[0,0,0];
  for(let f=0;f<6;f++){const D=DIR[f]||(DIR[f]=new Float32Array(GV*GV*3));H[f]=new Float32Array(GV*GV);Ty[f]=new Uint8Array(GV*GV);
    for(let j=0;j<GV;j++)for(let i=0;i<GV;i++){const ix=j*GV+i;cubeDir(f,-1+2*i/G,-1+2*j/G,tmp);D[ix*3]=tmp[0];D[ix*3+1]=tmp[1];D[ix*3+2]=tmp[2];const b=baseAt(tmp[0],tmp[1],tmp[2]);H[f][ix]=b[0];Ty[f][ix]=b[1]}}}
// bir noktanın çevresindeki tüm köşeler (yüz kenarlarını aşarak)
function forVerts(c,rad,fn){const rc=Math.ceil(rad/CELLMIN)+2;
  for(let f=0;f<6;f++){const fc=faceCoords(f,c[0],c[1],c[2]);if(!fc)continue;const ci=(fc[0]+1)*.5*G,cj=(fc[1]+1)*.5*G;
    const i0=Math.max(0,Math.floor(ci-rc)),i1=Math.min(G,Math.ceil(ci+rc)),j0=Math.max(0,Math.floor(cj-rc)),j1=Math.min(G,Math.ceil(cj+rc));if(i0>i1||j0>j1)continue;const D=DIR[f];
    for(let j=j0;j<=j1;j++)for(let i=i0;i<=i1;i++){const ix=j*GV+i,o=ix*3,dx=D[o]-c[0],dy=D[o+1]-c[1],dz=D[o+2]-c[2],dist=Math.sqrt(dx*dx+dy*dy+dz*dz)*R;if(dist<=rad)fn(f,ix,dist,D[o],D[o+1],D[o+2])}}}
const HOOK={add(){},remove(){},change(){},terrain(){}};
function setH(f,ix,v){v=clamp(v,-70,140);if(H[f][ix]!==v){HOOK.terrain(f,ix);H[f][ix]=v}}
function setT(f,ix,t){if(Ty[f][ix]!==t){HOOK.terrain(f,ix);Ty[f][ix]=t}}

// --- nesne kayıtları: {id,t,d:[birim yön],y:yön açısı,s:tohum,sx?}
let recs=[],recById=new Map(),nextId=1;const SH=new Map(),SHC=32;
const shKey=p=>Math.floor(p[0]/SHC)+','+Math.floor(p[1]/SHC)+','+Math.floor(p[2]/SHC);
function shAdd(r){r._k=shKey(r._p);let s=SH.get(r._k);if(!s)SH.set(r._k,s=new Set());s.add(r)}
function shDel(r){const s=SH.get(r._k);if(s){s.delete(r);if(!s.size)SH.delete(r._k)}}
function near(p,fn){const cx=Math.floor(p[0]/SHC),cy=Math.floor(p[1]/SHC),cz=Math.floor(p[2]/SHC);
  for(let a=-1;a<=1;a++)for(let b=-1;b<=1;b++)for(let c=-1;c<=1;c++){const s=SH.get((cx+a)+','+(cy+b)+','+(cz+c));if(s)for(const r of s)if(fn(r)===false)return}}
function seatH(rec,a){const d=rec.d;
  if(a.deck||(!a.line&&!a.nat&&a.fp[0]*a.fp[1]>1)){const P=d.map(v=>v*R);let mx=-99,s=0;
    for(const [sx,sz] of[[1,1],[1,-1],[-1,1],[-1,-1],[0,0]]){const q=vnorm(vadd(P,vadd(vsc(rec._x,sx*rec._hx),vsc(rec._z,sz*rec._hz))));const h=sampleH(q[0],q[1],q[2]);mx=Math.max(mx,h);s+=h}
    return a.deck?mx:s/5}
  return sampleH(d[0],d[1],d[2])-(a.nat?.08:0)}
function derive(rec){const a=ASSETS[rec.t],d=rec.d,[E,Z]=frameEZ(d),c=Math.cos(rec.y),s=Math.sin(rec.y);
  rec._E=E;rec._Z=Z;rec._x=[E[0]*c-Z[0]*s,E[1]*c-Z[1]*s,E[2]*c-Z[2]*s];rec._z=[E[0]*s+Z[0]*c,E[1]*s+Z[1]*c,E[2]*s+Z[2]*c];
  const fp=a.fpv?a.fpv(rec.s%a.v):a.fp;rec._hx=(a.nat?.8:fp[0]*T/2*(rec.sx||1))*.94;rec._hz=(a.nat?.8:a.line?.3:fp[1]*T/2)*.94;
  rec._h=seatH(rec,a);rec._p=vsc(d,R+rec._h)}
function overlap(a,b){const rel=vsub(b._p,a._p),rr=Math.hypot(a._hx,a._hz)+Math.hypot(b._hx,b._hz);if(vdot(rel,rel)>rr*rr)return false;
  const E=a._E,Z=a._Z,c=[vdot(rel,E),vdot(rel,Z)],A=[[vdot(a._x,E),vdot(a._x,Z)],[vdot(a._z,E),vdot(a._z,Z)]],Bx=[[vdot(b._x,E),vdot(b._x,Z)],[vdot(b._z,E),vdot(b._z,Z)]];
  for(const ax of[A[0],A[1],Bx[0],Bx[1]]){const l=Math.hypot(ax[0],ax[1])||1,u0=ax[0]/l,u1=ax[1]/l;
    const ra=a._hx*Math.abs(A[0][0]*u0+A[0][1]*u1)+a._hz*Math.abs(A[1][0]*u0+A[1][1]*u1),rb=b._hx*Math.abs(Bx[0][0]*u0+Bx[0][1]*u1)+b._hz*Math.abs(Bx[1][0]*u0+Bx[1][1]*u1);
    if(Math.abs(c[0]*u0+c[1]*u1)>ra+rb)return false}return true}
function canPlace(rec,ignore=0){const a=ASSETS[rec.t];if(!rec._p)derive(rec);
  if(a.decor)return rec._h>-.4;if(!a.deck&&rec._h<.15)return false;let ok=true;
  near(rec._p,o=>{if(o===rec||o.id===ignore||ASSETS[o.t].decor)return;if(overlap(rec,o)){ok=false;return false}});return ok}
function addRec(rec,check=true,force=false){const a=ASSETS[rec.t];if(!a||!a.b)return false;rec.d=vnorm(rec.d);derive(rec);
  if(check&&!force&&!canPlace(rec,rec.id))return false;if(!rec.id)rec.id=nextId++;else nextId=Math.max(nextId,rec.id+1);
  shAdd(rec);recs.push(rec);recById.set(rec.id,rec);HOOK.add(rec);return true}
function removeRec(rec){shDel(rec);const i=recs.indexOf(rec);if(i>=0)recs.splice(i,1);recById.delete(rec.id);HOOK.remove(rec)}
function updateRec(rec){shDel(rec);derive(rec);shAdd(rec);HOOK.change(rec)}
function clearRecs(){for(const r of recs.slice())removeRec(r);SH.clear();recs=[];recById.clear();nextId=1}
function blockedNear(p,rad){let b=false;near(p,r=>{if(ASSETS[r.t].decor)return;const rel=vsub(p,r._p);if(Math.abs(vdot(rel,r._x))<r._hx+rad&&Math.abs(vdot(rel,r._z))<r._hz+rad&&Math.abs(vdot(rel,r.d))<30){b=true;return false}});return b}
const cleanRec=r=>{const o={id:r.id,t:r.t,d:r.d.map(v=>+v.toFixed(6)),y:+r.y.toFixed(4),s:r.s};if(r.sx&&Math.abs(r.sx-1)>1e-3)o.sx=+r.sx.toFixed(3);return o};

// --- yerel damga: bir merkez etrafında düz (x,z) metre koordinatı ile çalışma
function stamp(c,r){const U=c,[E,Z]=frameEZ(c);const S={c,U,E,Z,r,
  dir:(x,z)=>vnorm([U[0]*R+E[0]*x+Z[0]*z,U[1]*R+E[1]*x+Z[1]*z,U[2]*R+E[2]*x+Z[2]*z]),
  loc:d=>{const k=vdot(d,U);return[vdot(d,E)/k*R,vdot(d,Z)/k*R]},
  yaw:(d,psi)=>{const s=Math.sin(psi),co=Math.cos(psi),fw=[E[0]*s+Z[0]*co,E[1]*s+Z[1]*co,E[2]*s+Z[2]*co],[Eo,Zo]=frameEZ(d);return Math.atan2(vdot(fw,Eo),vdot(fw,Zo))},
  put:(t,x,z,psi=0,ex={})=>{const d=S.dir(x,z);return addRec({t,d,y:S.yaw(d,psi),s:(r()*1e6)|0,...ex})},
  line:(t,x0,z0,x1,z1,skip)=>{const L=Math.hypot(x1-x0,z1-z0),n=Math.max(1,Math.round(L/2)),psi=Math.atan2(-(z1-z0),x1-x0);
    for(let k=0;k<n;k++){const q=(k+.5)/n,x=x0+(x1-x0)*q,z=z0+(z1-z0)*q;if(skip&&skip(x,z))continue;S.put(t,x,z,psi,{sx:L/n/2})}},
  paint:(rad,fn)=>forVerts(c,rad,(f,ix,dist,x,y,z)=>{const l=S.loc([x,y,z]);fn(l[0],l[1],dist,f,ix)}),
  flatten:(rIn,rOut,h0,w0=1)=>S.paint(rOut,(x,z,dist,f,ix)=>{const w=w0*(1-sstep(clamp((dist-rIn)/(rOut-rIn),0,1)));setH(f,ix,lerp(H[f][ix],h0,w))})};
  return S}
const WILD=new Set([GI.o,GI.k,GI.m,GI.h,GI.r,GI.s]);
function cemetery(S,x0,z0,x1,z1){const r=S.r,mx=(x0+x1)/2;
  S.paint(Math.hypot(Math.max(Math.abs(x0),Math.abs(x1)),Math.max(Math.abs(z0),Math.abs(z1)))+4,(x,z,d,f,ix)=>{if(x>x0&&x<x1&&z>z0&&z<z1)setT(f,ix,Math.abs(x-mx)<2.6&&z>z1-((z1-z0)*.75)?GI.d:(r()<.35?GI.l:GI.g))});
  S.put('maus',mx,z0+5,0);for(const [x,z] of[[x0+2.5,z0+2.5],[x1-2.5,z0+2.5],[x0+2.5,z1-2.5],[x1-2.5,z1-2.5]])S.put('yew',x,z);
  S.put('angel',mx+6,(z0+z1)/2);S.put('angel',mx-6,(z0+z1)/2+4);
  S.put('gate',mx,z1,0);S.line('wall',x0,z0,x1,z0);S.line('wall',x0,z1,x1,z1,x=>Math.abs(x-mx)<4.2);S.line('wall',x0,z0,x0,z1);S.line('wall',x1,z0,x1,z1);
  for(let z=z0+3.5;z<=z1-3;z+=2.6)for(let x=x0+2.4;x<=x1-2.4;x+=2.2){if(Math.abs(x-mx)<2.8)continue;if(r()<.72)S.put('grave',x,z,(r()-.5)*.25)}}
function lineSampler(pts){const S=[0];for(let i=1;i<pts.length;i++)S.push(S[i-1]+Math.hypot(pts[i][0]-pts[i-1][0],pts[i][1]-pts[i-1][1]));const len=S[S.length-1];
  return{pts,len,at(s){s=clamp(s,0,len);let i=1;while(i<S.length-1&&S[i]<s)i++;const a=pts[i-1],b=pts[i],t=(s-S[i-1])/((S[i]-S[i-1])||1),tx=b[0]-a[0],tz=b[1]-a[1],l=Math.hypot(tx,tz)||1;return{x:a[0]+tx*t,z:a[1]+tz*t,tx:tx/l,tz:tz/l}},
    dist(x,z){let m=1e9;for(let i=0;i<pts.length-1;i++){const d=distSeg(x,z,pts[i][0],pts[i][1],pts[i+1][0],pts[i+1][1]);if(d<m)m=d}return m}}}
function streetLine(r,x0,z0,x1,z1,amp,pin=true){const L=Math.hypot(x1-x0,z1-z0),n=Math.max(3,Math.round(L/7)),tx=(x1-x0)/L,tz=(z1-z0)/L,ph=r()*6.28,ph2=r()*6.28,f1=.7+r()*1.3,pts=[];
  const off=t=>(Math.sin(t*Math.PI*f1+ph)*.7+Math.sin(t*Math.PI*f1*2.7+ph2)*.3)*amp,oc=off(.5);
  for(let i=0;i<=n;i++){const t=i/n,o=off(t)-(pin?oc*Math.sin(Math.PI*t):0);pts.push([x0+(x1-x0)*t-tz*o,z0+(z1-z0)*t+tx*o])}return lineSampler(pts)}
// kıvrımlı sokaklı, düzensiz meydanlı kasaba
function town(c,L,cap,r){const S=stamp(c,r),h0=Math.max(3,sampleH(...c));S.flatten(L+8,L+50,h0);
  const PR=14+r()*6,pph=r()*6.28,plaza=(x,z)=>Math.hypot(x,z)<PR+1.8*Math.sin(Math.atan2(z,x)*3+pph)+1.2*Math.sin(Math.atan2(z,x)*5+pph*2);
  const st=[],a0=r()*Math.PI,a1=a0+Math.PI/2+(r()-.5)*.6,E=L+6;
  const line=(a,o,amp,hw,main)=>{const nx=-Math.sin(a),nz=Math.cos(a);st.push({ln:streetLine(r,-E*Math.cos(a)+nx*o,-E*Math.sin(a)+nz*o,E*Math.cos(a)+nx*o,E*Math.sin(a)+nz*o,amp,o===0),hw,main})};
  line(a0,0,cap?3:6,4.3,true);line(a1,0,cap?3:6,4.3,true);
  if(cap){for(const o of[-62,62]){line(a0,o+(r()-.5)*8,4,3.8,false);line(a1,o+(r()-.5)*8,4,3.8,false)}}
  else{const nl=1+(r()<.6?1:0);for(let q=0;q<nl;q++){const a=r()*6.283,len=L*(.55+r()*.35);st.push({ln:streetLine(r,Math.cos(a)*PR,Math.sin(a)*PR,Math.cos(a)*len,Math.sin(a)*len,4,false),hw:3,main:false})}}
  const clear=(x,z,rad)=>st.every(s=>s.ln.dist(x,z)>s.hw+2.8+rad)&&Math.hypot(x,z)>PR+rad+3;
  // kilise / katedral: meydana bakan, sokaklardan uzak bir yer
  const ht=cap?'cathedral':'church',hs=(r()*1e6)|0,hA=ASSETS[ht],hF=hA.fpv?hA.fpv(hs%hA.v):hA.fp,hw2=hF[0],hd2=hF[1],paths=[];let holy=null;
  for(let q=0;q<60&&!holy;q++){const a=r()*6.283,d=PR+hd2+4+r()*14,x=Math.cos(a)*d,z=Math.sin(a)*d;if(clear(x,z,Math.hypot(hw2,hd2)*.8))holy={x,z,psi:Math.atan2(-x,-z)}}
  if(holy){const fx=holy.x+Math.sin(holy.psi)*hd2,fz=holy.z+Math.cos(holy.psi)*hd2;paths.push([fx,fz,fx*PR/Math.hypot(fx,fz),fz*PR/Math.hypot(fx,fz)])}
  S.paint(L+16,(x,z,d,f,ix)=>{const t=Ty[f][ix];let nt=-1;if(plaza(x,z))nt=GI.f;else{for(const s of st){const dd=s.ln.dist(x,z);if(dd<s.hw){nt=GI.c;break}if(dd<s.hw+2.7)nt=GI.f}
      if(nt<0)for(const p of paths)if(distSeg(x,z,...p)<2.4)nt=GI.f}if(nt<0&&WILD.has(t))nt=r()<.4?GI.l:GI.g;if(nt>=0)setT(f,ix,nt)});
  S.put('fountain',(r()-.5)*3,(r()-.5)*3,r()*6.28);{const a=r()*6.283;S.put('clock',Math.cos(a)*(PR-4.5),Math.sin(a)*(PR-4.5),Math.atan2(-Math.cos(a),-Math.sin(a)))}
  for(let q=0;q<5;q++){const a=q*1.2566+r()*.6,d=PR-1.2;S.put('lamp',Math.cos(a)*d,Math.sin(a)*d)}
  for(let q=0;q<4;q++){const a=q*1.5708+r()*.8,d=7+r()*2;S.put('bench',Math.cos(a)*d,Math.sin(a)*d,Math.atan2(-Math.cos(a),-Math.sin(a)))}
  if(holy)S.put(ht,holy.x,holy.z,holy.psi,{s:hs});
  const holyNear=(x,z)=>holy&&Math.hypot(x-holy.x,z-holy.z)<Math.hypot(hw2,hd2)+5;
  // evler: sokak boyunca, değişken genişlik, girinti ve aralık
  for(const s of st){const ln=s.ln;for(const side of[-1,1]){let p=2+r()*3;while(p<ln.len-2){const seed=(r()*1e6)|0,a=ASSETS.row,fp=a.fpv?a.fpv(seed%a.v):a.fp,wM=fp[0]*2,dM=fp[1]*2,q=ln.at(p+wM/2),nx=-q.tz,nz=q.tx;
      const off=s.hw+2.75+dM/2+r()*(s.main?.7:1.6),x=q.x+nx*side*off,z=q.z+nz*side*off;
      if(!plaza(q.x,q.z)&&Math.hypot(q.x,q.z)>PR+3&&!holyNear(x,z))S.put('row',x,z,Math.atan2(-nx*side,-nz*side)+(r()-.5)*.07,{s:seed});
      p+=wM+(r()<.1?2.2+r()*3:r()*.45)}}
    let side=1;for(let p=6;p<ln.len-4;p+=13+r()*9){const q=ln.at(p);side=-side;if(plaza(q.x,q.z))continue;S.put('lamp',q.x-q.tz*side*(s.hw+1.3),q.z+q.tx*side*(s.hw+1.3))}}
  const spot=(rad,tries=80)=>{for(let q=0;q<tries;q++){const a=r()*6.283,d=PR+rad+6+r()*(L-PR-rad),x=Math.cos(a)*d,z=Math.sin(a)*d;if(clear(x,z,rad)&&!holyNear(x,z))return[x,z]}return null};
  const faceStreet=(x,z)=>{let best=null;for(const s of st){const dd=s.ln.dist(x,z);if(!best||dd<best.d)best={d:dd,s}}const pts=best.s.ln.pts;let bp=pts[0],bd=1e9;for(const p of pts){const dd=Math.hypot(p[0]-x,p[1]-z);if(dd<bd){bd=dd;bp=p}}return Math.atan2(bp[0]-x,bp[1]-z)};
  if(cap){const cs=spot(26);if(cs)cemetery(S,cs[0]-22,cs[1]-17,cs[0]+22,cs[1]+17);for(let q=0;q<8;q++){const a=r()*6.283,d=L+14+r()*8;S.put('manor',Math.cos(a)*d,Math.sin(a)*d,Math.atan2(-Math.cos(a),-Math.sin(a)))}}
  else{const cs=spot(20);if(cs){const w2=14+r()*6,d2=11+r()*5;cemetery(S,cs[0]-w2,cs[1]-d2,cs[0]+w2,cs[1]+d2)}
    const fpOf=(t,sd)=>{const A=ASSETS[t];return A.fpv?A.fpv(sd%A.v):A.fp};
    for(let q=0;q<2;q++){const sd=(r()*1e6)|0,f=fpOf('manor',sd),m=spot(Math.max(f[0],f[1])*.9);if(m){S.put('manor',m[0],m[1],faceStreet(m[0],m[1])+(r()-.5)*.2,{s:sd});S.put(pick(r,['maple','oak']),m[0]+f[0]+3,m[1]+(r()-.5)*6)}}
    for(let q=0;q<4+(r()*4|0);q++){const sd=(r()*1e6)|0,f=fpOf('lodge',sd),m=spot(Math.max(f[0],f[1])*.9);if(m)S.put('lodge',m[0],m[1],faceStreet(m[0],m[1])+(r()-.5)*.35,{s:sd})}
    for(let q=0;q<10;q++){const m=spot(1,20);if(m)S.put(pick(r,['well','crates','crates','pumpkin','leaves','oak','maple','bench']),m[0],m[1],r()*6.28)}}
  return S}
function village(c,r){const S=stamp(c,r),L=34+r()*16|0,h0=Math.max(2.5,sampleH(...c));S.flatten(L+8,L+40,h0);const a=r()*Math.PI,ln=streetLine(r,-(L+30)*Math.cos(a),-(L+30)*Math.sin(a),(L+30)*Math.cos(a),(L+30)*Math.sin(a),7,false);
  const fn=[-Math.sin(a),Math.cos(a)],fs=r()<.5?-1:1;
  S.paint(L+40,(x,z,d,f,ix)=>{const t=Ty[f][ix],dd=ln.dist(x,z),side=(x*fn[0]+z*fn[1])*fs,along=Math.abs(x*Math.cos(a)+z*Math.sin(a));if(dd<3.3)setT(f,ix,GI.d);else if(side>dd*.2&&dd>17&&dd<40&&along<L)setT(f,ix,GI.t);else if(Math.hypot(x,z)<L+14&&WILD.has(t))setT(f,ix,r()<.5?GI.l:GI.g)});
  let p=8+r()*6;while(p<ln.len-8){const q=ln.at(p),nx=-q.tz,nz=q.tx;for(const side of[-1,1]){if(r()<.25)continue;const seed=(r()*1e6)|0,A=ASSETS.lodge,fp=A.fpv?A.fpv(seed%A.v):A.fp,off=3.3+2.5+fp[1]*2/2+r()*4;
      S.put(r()<.2?'row':'lodge',q.x+nx*side*off,q.z+nz*side*off,Math.atan2(-nx*side,-nz*side)+(r()-.5)*.3,{s:seed});if(r()<.4)S.put(pick(r,['crates','pumpkin','leaves','oak','bush']),q.x+nx*side*(off+6),q.z+nz*side*(off+6))}p+=9+r()*9}
  {const q=ln.at(ln.len*(.35+r()*.3)),nx=-q.tz,nz=q.tx,sd=-fs;S.put('chapel',q.x+nx*sd*12,q.z+nz*sd*12,Math.atan2(-nx*sd,-nz*sd));S.put('well',q.x+nx*sd*5,q.z+nz*sd*5)}
  let side=1;for(let p2=10;p2<ln.len-10;p2+=22+r()*10){const q=ln.at(p2);side=-side;S.put('lamp',q.x-q.tz*side*4.3,q.z+q.tx*side*4.3)}
  for(let q=0;q<24;q++){const al=(r()-.5)*2*L,sd=20+r()*18,x=Math.cos(a)*al+fn[0]*fs*sd,z=Math.sin(a)*al+fn[1]*fs*sd;if(ln.dist(x,z)>16)S.put('pumpkin',x,z)}
  for(const sd of[16,42]){const ox=fn[0]*fs*sd,oz=fn[1]*fs*sd;S.line('hedge',-L*Math.cos(a)+ox,-L*Math.sin(a)+oz,L*Math.cos(a)+ox,L*Math.sin(a)+oz,()=>r()<.2)}
  S.put('bare',fn[0]*fs*44+Math.cos(a)*L,fn[1]*fs*44+Math.sin(a)*L);return S}
function estate(c,r){const S=stamp(c,r),h0=Math.max(3,sampleH(...c));S.flatten(56,88,h0);
  S.paint(60,(x,z,d,f,ix)=>{if(Math.abs(x)<48&&Math.abs(z)<40){let t=GI.g;if((Math.abs(x)<3.2&&z>4)||Math.hypot(x,z-15)<11)t=GI.f;else if(r()<.25)t=GI.l;setT(f,ix,t)}});
  S.put('manor',0,-4,0);S.put('fountain',0,15,0);S.put('gate',0,40,0);
  S.line('hedge',-48,-40,48,-40);S.line('hedge',-48,40,48,40,x=>Math.abs(x)<4.2);S.line('hedge',-48,-40,-48,40);S.line('hedge',48,-40,48,40);
  for(const [x,z] of[[-4,38],[4,38],[-4,24],[4,24]])S.put('lamp',x,z);
  for(const s of[-1,1]){const cx=s*30,cz=-20;S.line('hedge',cx-8,cz-8,cx+8,cz-8);S.line('hedge',cx-8,cz+8,cx+8,cz+8,x=>Math.abs(x-cx)<2.2);S.line('hedge',cx-8,cz-8,cx-8,cz+8);S.line('hedge',cx+8,cz-8,cx+8,cz+8);S.put('angel',cx,cz);S.put('bench',cx,cz+4,Math.PI)}
  for(let x=14;x<=42;x+=7)for(let z=20;z<=36;z+=7)for(const s of[-1,1])S.put(pick(r,['oak','maple']),s*x,z);
  S.put('maus',36,-32,0);S.put('yew',31,-34);S.put('yew',41,-34);return S}
function abbey(c,r){const S=stamp(c,r);S.flatten(12,34,sampleH(...c),.8);S.put('ruin',0,0,r()*6.28);
  for(let q=0;q<26;q++){const a=r()*6.28,d=10+r()*16;S.put('grave',Math.cos(a)*d,Math.sin(a)*d,r()*6.28)}
  for(let q=0;q<8;q++){const a=r()*6.28,d=12+r()*18;S.put(pick(r,['bare','bare','yew','rock','leaves']),Math.cos(a)*d,Math.sin(a)*d)}return S}
function lighthouse(c,r,psi){const S=stamp(c,r);S.flatten(6,18,Math.max(2.5,sampleH(...c)),.9);S.paint(16,(x,z,d,f,ix)=>setT(f,ix,r()<.5?GI.h:GI.s));
  S.put('lighthouse',0,0,psi);for(let q=0;q<5;q++){const a=r()*6.28;S.put('rock',Math.cos(a)*9,Math.sin(a)*9)}return S}
function forester(c,r){const S=stamp(c,r);S.flatten(8,20,sampleH(...c),.7);S.paint(16,(x,z,d,f,ix)=>setT(f,ix,GI.l));
  S.put('lodge',0,0,r()*6.28);S.put('crates',6,5);S.put('leaves',-6,4);S.put('pumpkin',4,-6);return S}
function shrine(c,r){const S=stamp(c,r);S.flatten(6,18,sampleH(...c),.8);S.put(r()<.5?'chapel':'maus',0,0,r()*6.28);S.put('angel',7,3);
  for(let q=0;q<3;q++){const a=r()*6.28;S.put('yew',Math.cos(a)*9,Math.sin(a)*9)}const a=r()*6.28;S.line('wall',Math.cos(a)*12,Math.sin(a)*12,Math.cos(a+.6)*12,Math.sin(a+.6)*12);return S}

const NAMES={
  cap:['Ravensgate'],
  town:['Ashford','Blackmoor','Whitby Cross','Eldergate','Thornbury','Greyhallow','Holloway'],
  village:['Wrenfield','Marrowby','Cinderhythe','Gallowsend','Fenwick','Mourne','Lark Hollow','Saltmarsh','Pennywick','Duskmoor','Briarwood','Coldharbour','Nettlecombe','Crowsby'],
  estate:['Thornfield Malikânesi','Ashcombe Konağı','Netherby Konağı','Ravensworth Malikânesi','Brackenridge Konağı','Hawthorne Malikânesi','Grey Wycombe Konağı','Wolverton Malikânesi'],
  abbey:['Blackwater Manastırı','St. Aldric Manastırı','Kül Tepesi Manastırı','St. Brigid Harabeleri','Sessizlik Manastırı','Kuzgun Manastırı'],
  light:['Kuzgun Burnu Feneri','Sisli Koy Feneri','Fırtına Burnu Feneri','Kemik Kayalığı Feneri','Son Işık Feneri','Ölü Liman Feneri'],
  forest:['Ormancı Kulübesi','Avcı Kulübesi','Odun Kesici Kulübesi','Kömürcü Kulübesi','Kızıl Koru Kulübesi','Baykuş Kulübesi','Yaşlı Meşe Kulübesi','Sis Kulübesi'],
  shrine:['Unutulmuş Türbe','Gece Şapeli','Bekçi Türbesi','Kayıp Ruhlar Şapeli','Bozkır Türbesi'],
};
let regions=[];
function genSettlements(seed){const r=mulberry32(seed*7+1);const N0=6000,cand=[];
  for(let k=0;k<N0;k++){const yy=1-2*(k+.5)/N0,rad=Math.sqrt(1-yy*yy),th=k*2.399963;const d=[Math.cos(th)*rad,yy,Math.sin(th)*rad];if(Math.abs(vdot(d,REF))>.97)continue;
    const h=sampleH(...d);if(h<1.5)continue;const S=stamp(d,r);let sl=0,minH=h,minPsi=0,coast60=false,coast120=false;
    for(let q=0;q<8;q++){const a=q*Math.PI/4,dd=S.dir(Math.cos(a)*22,Math.sin(a)*22),h2=sampleH(...dd);sl=Math.max(sl,Math.abs(h2-h));
      for(const m of[45,70,120]){const p=S.dir(Math.cos(a)*m,Math.sin(a)*m),hh=sampleH(...p);if(hh<.2){if(m<=70)coast60=true;coast120=true}if(m===45&&hh<minH){minH=hh;minPsi=Math.atan2(Math.cos(a),Math.sin(a))}}}
    cand.push({d,h,sl,coast60,coast120,t:sampleT(...d),psi:minPsi})}
  const chosen=[];const far=(d,m,kinds)=>chosen.every(c=>(kinds&&!kinds.includes(c.k))||arcM(c.d,d)>m);
  const take=(k,n,ok,sep,score)=>{let list=cand.filter(c=>ok(c));if(score)list.sort((a,b)=>score(b)-score(a));else list=list.sort(()=>r()-.5);let got=0;
    for(const c of list){if(got>=n)break;if(!far(c.d,sep.all,null))continue;if(sep.same&&!far(c.d,sep.same,[k]))continue;chosen.push({...c,k});got++}};
  take('cap',1,c=>!c.coast120&&c.h>3&&c.h<26&&c.sl<4,{all:0},c=>-c.sl*3-Math.abs(c.h-10)*.2+r()*.5);
  take('town',6,c=>!c.coast120&&c.h>3&&c.h<30&&c.sl<5,{all:300,same:480});
  take('village',13,c=>!c.coast60&&c.h>2.5&&c.h<34&&c.sl<6,{all:230});
  take('estate',7,c=>!c.coast60&&c.h>3&&c.h<34&&c.sl<5,{all:220});
  take('abbey',5,c=>c.h>16&&c.h<60&&c.sl<9,{all:240,same:500});
  take('light',6,c=>c.coast60&&c.h>2&&c.h<16&&c.sl<9,{all:180,same:380});
  take('forest',8,c=>(c.t===GI.o||c.t===GI.k)&&c.sl<7,{all:160});
  take('shrine',5,c=>(c.t===GI.h||c.t===GI.k||c.t===GI.r)&&c.sl<9,{all:200});
  const used={};const nm=k=>{const l=NAMES[k];used[k]=(used[k]||0)+1;return l[(used[k]-1)%l.length]};
  regions=[];
  for(const c of chosen){const rr=mulberry32((r()*1e9)|0);let S;
    if(c.k==='cap')S=town(c.d,150,true,rr);else if(c.k==='town')S=town(c.d,62+(rr()*34|0),false,rr);else if(c.k==='village')S=village(c.d,rr);else if(c.k==='estate')S=estate(c.d,rr);
    else if(c.k==='abbey')S=abbey(c.d,rr);else if(c.k==='light')S=lighthouse(c.d,rr,c.psi);else if(c.k==='forest')S=forester(c.d,rr);else S=shrine(c.d,rr);
    regions.push({n:nm(c.k),k:c.k,d:c.d.map(v=>+v.toFixed(5))})}
  // yollar: başkent, kasaba, köy ve malikâneleri en yakın iki komşuya bağla
  const nodes=chosen.filter(c=>['cap','town','village','estate'].includes(c.k)),edges=new Set();let roads=0;
  for(const a of nodes){const ns=nodes.filter(b=>b!==a).map(b=>({b,m:arcM(a.d,b.d)})).sort((x,y)=>x.m-y.m).slice(0,2);
    for(const {b,m} of ns){if(m>850)continue;const key=[nodes.indexOf(a),nodes.indexOf(b)].sort().join('-');if(edges.has(key))continue;edges.add(key);
      const n=Math.ceil(m/3),pts=[];let wet=0;for(let q=0;q<=n;q++){const p=vnorm(slerpDir(a.d,b.d,q/n));pts.push(p);if(sampleH(...p)<.5)wet++}
      if(wet>n*.06)continue;roads++;for(const p of pts)forVerts(p,3.6,(f,ix)=>{const t=Ty[f][ix];if(!PAVED.has(t)&&H[f][ix]>.3)setT(f,ix,GI.d)})}}
  return{chosen:chosen.length,roads}}

export {T,R,G,GV,TN,TC,GT,GI,DIR,H,Ty,genTerrain,sampleH,sampleT,cubeDir,faceOf,faceCoords,baseAt,PAVED,frameEZ,vnorm,vadd,vsc,vsub,vdot,
  genSettlements,recs,regions,blockedNear,near,gridPos,stamp,addRec,removeRec,updateRec,setT,forVerts};
