// Gezegenin doğal dekoru: ağaçlar, çalılar, kayalar, yaprak yığınları, balkabakları.
// Çalıştırma (proje kökünden):  node tools/planet/build_decor.mjs [tohum]   (varsayılan 1837, build_planet ile aynı olmalı)
// 1) Editörün üreticileriyle (planet_assets.mjs) her türün her çeşidini .glb olarak yazar: godot/planet/decor/<tür>_<çeşit>.glb
//    (editör yakındaki dekor için hafif "LITE" sürümü kullanır; burada da o). Her .glb'de tek mesh, malzeme başına bir yüzey.
// 2) Editörün buildDecor kuralıyla (DECOR tablosu, köşe başına aynı rastgele sayılar) her köşede ne duracağını hesaplar ve
//    godot/planet/planet_decor.bin'e yazar:
//    "NGD1" | int32 tür sayısı | her tür: uint8 ad uzunluğu, ad, uint8 çeşit sayısı | int32 parça boyu CH (köşe) |
//    6 x (G/CH) x (G/CH) parça (f, cj, ci sırasıyla; parça CH x CH köşe, ~80 m): int32 nesne sayısı |
//    her nesne: uint8 tür, uint8 çeşit, 12 float32 (x, y, z ekseni sütunları ölçekli, sonra konum).
//    Editör dekoru 8 x 8 büyük karo (~245 m) başına kurar; köşe başına kural aynı olduğu için küçük parçalara bölmek sonucu değiştirmez.
// Önce yerleşimler kurulur (genSettlements): yol ve sokaklarda dekor olmaz, yapının 1.4 m çevresine de konmaz (blockedNear).
import {writeFileSync, mkdirSync} from 'node:fs';
import {R, G, GV, GI, DIR, Ty, genTerrain, genSettlements, sampleH, sampleT, PAVED, frameEZ, vnorm, vadd, vsc, blockedNear} from './planet_core.mjs';
import {THREE, MATS, ASSETS, tpl, mulberry32, hash2} from './planet_assets.mjs';
import {toGLB} from './glb_writer.mjs';
import {placeLibrary} from './library.mjs';
import {placeVault} from './vault.mjs';
import {placeCitadel} from './citadel.mjs';
import {tree, FOREST_KINDS} from './trees.mjs';
import {rock} from './rocks.mjs';
import {bush} from './bushes.mjs';
import {placeForest, keepOpen, forestFloor} from './forest.mjs';
import {placeRoads, onRoad} from './roads.mjs';
import {loadTerrain} from './mountains.mjs';

const seed = Number(process.argv[2] ?? 1837);
const PL = {seed};
const t0 = Date.now();
genTerrain(seed);
genSettlements(seed); // editördeki gibi: yerleşimler araziyi değiştirir, yapıların dibine dekor konmaz
placeLibrary();
placeVault();
placeCitadel();
placeForest(); // Sisli Orman'ın zemini ve patikası
placeRoads();
loadTerrain(seed); // dağların erozyonu (mountains.mjs): build_planet'in yazdığı araziden

// --- editörden (DECOR, decorMatrix, buildDecor) kelimesi kelimesine; sahneye koymak yerine listeye yazar, karo boyu (TC) parametre
const DECOR=[];
DECOR[GI.g]=[[.022,['oak','maple','birch']],[.03,['bush']],[.04,['leaves']],[.008,['rock']]];
DECOR[GI.l]=[[.05,['oak','maple']],[.12,['leaves']],[.02,['bush']]];
DECOR[GI.o]=[[.5,['oak','oak','maple','maple','birch','bare']],[.08,['bush']],[.05,['leaves']]];
DECOR[GI.k]=[[.48,['bare','bare','yew','yew','birch','oak']],[.05,['rock']],[.04,['bush']]];
DECOR[GI.m]=[[.1,['bare']],[.14,['bush']],[.03,['rock']]];
DECOR[GI.h]=[[.07,['rock']],[.03,['bush']],[.015,['bare','yew']]];
DECOR[GI.t]=[[.07,['pumpkin']]];DECOR[GI.s]=[[.02,['rock']]];DECOR[GI.r]=[[.12,['rock']],[.01,['bare']]];
function decorMatrix(d,p,yaw,sc){const [E,Z]=frameEZ(d),c=Math.cos(yaw),s=Math.sin(yaw);
  return [...vsc([E[0]*c-Z[0]*s,E[1]*c-Z[1]*s,E[2]*c-Z[2]*s],sc),...vsc(d,sc),...vsc([E[0]*s+Z[0]*c,E[1]*s+Z[1]*c,E[2]*s+Z[2]*c],sc),...p]}
function tileDecor(f,ti,tj,TC){const D=DIR[f],Tf=Ty[f],out=[];
  for(let j=tj*TC;j<tj*TC+TC;j++)for(let i=ti*TC;i<ti*TC+TC;i++){const ix=j*GV+i,rule=DECOR[Tf[ix]];if(!rule)continue;
    const rr=mulberry32(hash2(f*4096+i,j,PL.seed));const roll=rr();let acc=0,pt=null;for(const [p,types] of rule){acc+=p;if(roll<acc){pt=types[(rr()*types.length)|0];break}}if(!pt)continue;
    const o=ix*3,d0=[D[o],D[o+1],D[o+2]],[E,Z]=frameEZ(d0),d=vnorm(vadd(vsc(d0,R),vadd(vsc(E,(rr()-.5)*4.6),vsc(Z,(rr()-.5)*4.6))));
    const hh=sampleH(...d);if(hh<.25||PAVED.has(sampleT(...d)))continue;const p=vsc(d,R+hh-.08);if(blockedNear(p,1.4))continue;
    const v=(rr()*ASSETS[pt].v)|0;out.push({t:pt,v,m:decorMatrix(d,p,rr()*6.283,.78+rr()*.45)})}
  return out}

// --- yerleşim
const OWN_TREES = ['oak', 'maple', 'birch', 'bare', 'yew']; // modelleri trees.mjs'den
const MODELS = {rock, bush, ...Object.fromEntries(OWN_TREES.map(k => [k, (v, far) => tree(k, v, far)]))}; // tür → (çeşit, uzaklık): yakın, uzak ("_lo"), ufuk ("_uz") halleri
const KINDS = ['oak', 'maple', 'birch', 'bare', 'yew', 'bush', 'rock', 'leaves', 'pumpkin', ...Object.keys(FOREST_KINDS)];
const head = [Buffer.from('NGD1', 'ascii'), int32(KINDS.length)];
for (const k of KINDS) head.push(Buffer.from([Buffer.byteLength(k)]), Buffer.from(k), Buffer.from([ASSETS[k]?.v ?? FOREST_KINDS[k]]));
const CH = 16, CN = G / CH;
head.push(int32(CH));
const body = [];
const count = Object.fromEntries(KINDS.map(k => [k, 0]));
let total = 0;
for (let f = 0; f < 6; f++) for (let cj = 0; cj < CN; cj++) for (let ci = 0; ci < CN; ci++) {
	const list = tileDecor(f, ci, cj, CH).filter(e => !(OWN_TREES.includes(e.t) && keepOpen(vnorm(e.m.slice(9)))) && !(e.t !== 'leaves' && onRoad(vnorm(e.m.slice(9))))).concat(forestFloor(f, ci, cj, CH, seed));
	body.push(int32(list.length));
	const buf = Buffer.alloc(list.length * 50);
	list.forEach((e, n) => {
		buf[n * 50] = KINDS.indexOf(e.t);
		buf[n * 50 + 1] = e.v;
		e.m.forEach((x, q) => buf.writeFloatLE(x, n * 50 + 2 + q * 4));
		count[e.t]++;
	});
	body.push(buf);
	total += list.length;
}
mkdirSync('godot/planet/decor', {recursive: true});
writeFileSync('godot/planet/planet_decor.bin', Buffer.concat([...head, ...body]));
console.log(`tohum ${seed}: ${total} nesne (${KINDS.map(k => `${k} ${count[k]}`).join(', ')}), ${Date.now() - t0} ms`);

// --- modeller: ağaçlar trees.mjs'den, kayalar rocks.mjs'den, çalılar bushes.mjs'den (yakın, uzak "_lo" ve ufuk "_uz" halleri); yaprak yığını ve balkabağı editörün üreticisinden
let files = 0;
const tris = {};
const write = (name, grp) => {
	writeFileSync(`godot/planet/decor/${name}.glb`, toGLB(grp, name));
	files++;
	const n = grp.children.reduce((sum, c) => sum + c.geometry.attributes.position.count / 3, 0), key = name.replace(/_\d+/, '');
	(tris[key] ??= []).push(n);
};
for (const k of KINDS) for (let v = 0; v < (ASSETS[k]?.v ?? FOREST_KINDS[k]); v++) {
	write(`${k}_${v}`, MODELS[k] ? MODELS[k](v, 0) : k in FOREST_KINDS ? tree(k, v) : tpl(k, v, true).grp);
	if (MODELS[k]) { write(`${k}_${v}_lo`, MODELS[k](v, 1)); write(`${k}_${v}_uz`, MODELS[k](v, 2)); }
}
console.log(Object.entries(tris).map(([k, list]) => `${k} ${Math.round(list.reduce((a, b) => a + b) / list.length)}`).join(', ') + ' üçgen (ortalama)');
console.log(`${files} model yazıldı, toplam ${Date.now() - t0} ms`);

function int32(n) { const b = Buffer.alloc(4); b.writeInt32LE(n); return b; }
