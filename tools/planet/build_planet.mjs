// Gezegenin arazisini, yerleşimlerini ve yollarını üretir; Godot'nun okuyacağı dosyalara yazar.
// Çalıştırma (proje kökünden):  node tools/planet/build_planet.mjs [tohum]   (varsayılan tohum 1837: editörün açılış gezegeni)
// Editördeki buildWorld sırası: genTerrain(tohum), sonra genSettlements(tohum) (kasabalar araziyi düzler, sokak / yol
// zeminini boyar, yapıları kaydeder).
// Çıktılar:
// 1) godot/planet/planet_terrain.bin
//    "NGP1" | int32 tohum | int32 R | int32 G | int32 zemin türü sayısı | her yüz için (6): G+1 x G+1 float32 yükseklik,
//    sonra G+1 x G+1 uint8 zemin türü; en sonda her yüz için dağ türü (uint8, 0: dağ değil; mountains.mjs STYLE_NAMES) ve kar (uint8). Köşe (i, j) yüzün ix = j*(G+1)+i'inci elemanı; yönü cubeDir(f, -1+2i/G, -1+2j/G).
// 2) godot/planet/planet_objects.bin: yerleşimlerin yapıları ve eşyaları (editörün recs listesi)
//    "NGO1" | int32 tür sayısı | her tür: uint8 ad uzunluğu, ad, uint8 çeşit sayısı, uint8 bayrak (1: model decor/
//    klasöründe, 2: yürümeyi engeller, 4: uzak sürümü var) | int32 parça boyu CH | 6 x (G/CH)^2 parça (f, cj, ci):
//    int32 nesne sayısı | her nesne: uint8 tür, uint8 çeşit, 12 float32 (editörün recMatrix'i: x, y, z sütunları, konum),
//    8 float32 engel kutusu (x ekseni, z ekseni, yarı genişlik hx, yarı derinlik hz; editörün _x, _z, _hx, _hz'si).
// 4) godot/planet/planet_mountains.json: dağların yeri, türü, zirvesi (tools/planet/check_mountains.mjs okur).
// 3) godot/planet/planet_regions.json: yerleşimlerin adı, türü ve merkez yönü (editörün "Bölgeye git" listesi).
import {writeFileSync, mkdirSync} from 'node:fs';
import {R, G, GV, GT, H, Ty, genTerrain, genSettlements, recs, regions, gridPos, vsc} from './planet_core.mjs';
import {ASSETS, mulberry32} from './planet_assets.mjs';
import {placeLibrary} from './library.mjs';
import {placeVault} from './vault.mjs';
import {placeCitadel, citadelDetails} from './citadel.mjs';
import {placeForest} from './forest.mjs';
import {placeRoads} from './roads.mjs';
import {openStrait} from './strait.mjs';
import {raiseMountains, STYLE, SNOWY} from './mountains.mjs';

const seed = Number(process.argv[2] ?? 1837);
const t0 = Date.now();
genTerrain(seed);
const result = genSettlements(seed);
placeLibrary(); // editörde yok: St. Aldric'in harabesi yerine Yanık Kütüphane
placeVault(); // Hafıza Mahzeni'nin zemini
placeCitadel(); // Ebediyet Kulesi'nin meydanı ve yolu
placeForest(); // Sisli Orman: Coldharbour ile Sessizlik Manastırı arası
placeRoads(); // Son Işık Feneri'ne ve Sisli Koy'dan çıkan yol
const mountains = raiseMountains(seed); // dağların biçimi ve erozyon (en son: yolları ve yerleşimleri korur)
openStrait(); // iki fenerin arasındaki dar geçit: kayık geçsin
mkdirSync('godot/planet/buildings', {recursive: true});
writeFileSync('godot/planet/buildings/citadel.json', JSON.stringify(citadelDetails(), null, 1)); // yeri yerleşimlere bağlı: burada yazılır

// --- 1) arazi
const header = Buffer.alloc(20);
header.write('NGP1', 0, 'ascii');
header.writeInt32LE(seed, 4);
header.writeInt32LE(R, 8);
header.writeInt32LE(G, 12);
header.writeInt32LE(GT.length, 16);
const parts = [header];
for (let f = 0; f < 6; f++) {
	parts.push(Buffer.from(H[f].buffer, H[f].byteOffset, H[f].byteLength));
	parts.push(Buffer.from(Ty[f].buffer, Ty[f].byteOffset, Ty[f].byteLength));
}
for (const list of [STYLE, SNOWY]) for (let f = 0; f < 6; f++) parts.push(Buffer.from(list[f]));
writeFileSync('godot/planet/planet_terrain.bin', Buffer.concat(parts));

// --- 2) yapılar
// Editörden (P3 nesne çizimi) kelimesi kelimesine; THREE.Matrix4 yerine 12 sayı döndürür
function recMatrix(rec){const a=ASSETS[rec.t];let x=rec._x,z=rec._z,sc=1;
  if(a.nat){const q=mulberry32(rec.s*13+7),e=q()*6.283,c=Math.cos(e),s=Math.sin(e);sc=.8+q()*.42;x=[x[0]*c-z[0]*s,x[1]*c-z[1]*s,x[2]*c-z[2]*s];z=[rec._x[0]*s+z[0]*c,rec._x[1]*s+z[1]*c,rec._x[2]*s+z[2]*c]}
  return [...vsc(x,sc*(rec.sx||1)),...vsc(rec.d,sc),...vsc(z,sc),...rec._p]}
const DECOR_MODELS = new Set(['oak', 'maple', 'birch', 'bare', 'yew', 'bush', 'rock', 'leaves', 'pumpkin']); // build_decor yazar
const WALKTHRU = new Set(['gate', 'bridge', 'library']); // içinden geçilir (kütüphanenin duvarları library.json'da)
const types = [...new Set(recs.map(r => r.t))].sort();
const head = [Buffer.from('NGO1', 'ascii'), int32(types.length)];
for (const t of types) {
	const a = ASSETS[t];
	const flags = (DECOR_MODELS.has(t) ? 1 : 0) | (!a.decor && !WALKTHRU.has(t) ? 2 : 0) | (a.vic ? 4 : 0);
	head.push(Buffer.from([Buffer.byteLength(t)]), Buffer.from(t), Buffer.from([a.v, flags]));
}
const CH = 16, CN = G / CH, ITEM = 2 + 20 * 4;
head.push(int32(CH));
const chunks = Array.from({length: 6 * CN * CN}, () => []);
for (const r of recs) {
	const {f, gi, gj} = gridPos(...r.d);
	chunks[(f * CN + Math.floor(gj / CH)) * CN + Math.floor(gi / CH)].push(r);
}
const body = [];
for (const list of chunks) {
	body.push(int32(list.length));
	const buf = Buffer.alloc(list.length * ITEM);
	list.forEach((r, n) => {
		const o = n * ITEM;
		buf[o] = types.indexOf(r.t);
		buf[o + 1] = r.s % ASSETS[r.t].v;
		[...recMatrix(r), ...r._x, ...r._z, r._hx, r._hz].forEach((x, q) => buf.writeFloatLE(x, o + 2 + q * 4));
	});
	body.push(buf);
}
writeFileSync('godot/planet/planet_objects.bin', Buffer.concat([...head, ...body]));

// --- 3) bölgeler
writeFileSync('godot/planet/planet_regions.json', JSON.stringify(regions, null, 1));

writeFileSync('godot/planet/planet_mountains.json', JSON.stringify(mountains));

// Özet: zemin türlerinin payı, yükseklik aralığı, yerleşimler
const count = new Array(GT.length).fill(0);
let lo = 1e9, hi = -1e9;
for (let f = 0; f < 6; f++) for (let i = 0; i < GV * GV; i++) { count[Ty[f][i]]++; lo = Math.min(lo, H[f][i]); hi = Math.max(hi, H[f][i]); }
const total = 6 * GV * GV;
console.log(`tohum ${seed}, ${Date.now() - t0} ms, yükseklik ${lo.toFixed(1)} .. ${hi.toFixed(1)} m`);
GT.forEach((g, i) => console.log(`  ${g.k} ${g.n.padEnd(18)} %${(100 * count[i] / total).toFixed(1)}`));
console.log(`${mountains.length} dağ: ` + Object.entries(Object.groupBy(mountains, m => m.style)).map(([k, l]) => `${k} ${l.length} (${Math.min(...l.map(m => m.height))}-${Math.max(...l.map(m => m.height))} m)`).join(', '));
console.log(`${result.chosen} yerleşim, ${result.roads} yol, ${recs.length} nesne (${types.length} tür)`);

function int32(n) { const b = Buffer.alloc(4); b.writeInt32LE(n); return b; }
