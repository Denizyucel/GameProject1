// Gezegenin yapıları: editördeki bina, mezarlık ve sokak varlıklarının her çeşidini .glb olarak yazar.
// Çalıştırma (proje kökünden):  node tools/planet/build_buildings.mjs
// Çıktı: godot/planet/buildings/<tür>_<çeşit>.glb (tam ayrıntı) ve, editör uzak görünüm de üretiyorsa (Viktorya
// yapıları: konak, sıra ev, kır evi, kilise, şapel), <tür>_<çeşit>_lo.glb (kütleler, çatılar, düz camlar).
// Ayrıca godot/planet/buildings/list.json: tür, ad, çeşit sayısı, editördeki kategori, ayak izi (m), uzak sürüm var mı.
// Nereye konacakları yerleşimlerle (aşama 4, editörün genSettlements'ı) gelecek.
import {writeFileSync, mkdirSync} from 'node:fs';
import {THREE, ASSETS, tpl} from './planet_assets.mjs';
import {toGLB} from './glb_writer.mjs';

const OUT = 'godot/planet/buildings';
const t0 = Date.now();
mkdirSync(OUT, {recursive: true});
const list = [];
let files = 0;
for (const [type, a] of Object.entries(ASSETS)) {
	if (a.c === 'doga' || a.nat || !a.b) continue; // doğa (porsuk da) build_decor'da; "mix" yalnızca editörün fırça karışımı
	const entry = {type, name: a.n, category: a.c, variants: a.v, sizes: [], lo: false};
	for (let v = 0; v < a.v; v++) {
		const {grp, box} = tpl(type, v);
		writeFileSync(`${OUT}/${type}_${v}.glb`, toGLB(grp, `${type}_${v}`));
		files++;
		if (grp._lo) {
			writeFileSync(`${OUT}/${type}_${v}_lo.glb`, toGLB(grp._lo, `${type}_${v}_lo`));
			entry.lo = true;
			files++;
		}
		const size = box.getSize(new THREE.Vector3());
		entry.sizes.push([+size.x.toFixed(1), +size.y.toFixed(1), +size.z.toFixed(1)]);
	}
	list.push(entry);
	console.log(`${type.padEnd(11)} ${a.n.padEnd(28)} ${a.v} çeşit, ör. ${entry.sizes[0].join(' x ')} m${entry.lo ? ', uzak sürümlü' : ''}`);
}
writeFileSync(`${OUT}/list.json`, JSON.stringify(list, null, 1));
console.log(`${files} dosya, ${Date.now() - t0} ms`);
