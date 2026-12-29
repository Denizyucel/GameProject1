// Gezegenin yapıları: editördeki bina, mezarlık ve sokak varlıklarının her çeşidini .glb olarak yazar.
// Çalıştırma (proje kökünden):  node tools/planet/build_buildings.mjs
// Çıktı: godot/planet/buildings/<tür>_<çeşit>.glb (tam ayrıntı) ve, editör uzak görünüm de üretiyorsa (Viktorya
// yapıları: konak, sıra ev, kır evi, kilise, şapel), <tür>_<çeşit>_lo.glb (kütleler, çatılar, düz camlar).
// Ayrıca godot/planet/buildings/list.json: tür, ad, çeşit sayısı, editördeki kategori, ayak izi (m), uzak sürüm var mı.
// Nereye konacakları yerleşimlerle (aşama 4, editörün genSettlements'ı) gelecek.
import {writeFileSync, mkdirSync} from 'node:fs';
import {THREE, ASSETS} from './planet_assets.mjs';
import {detailed} from './facades.mjs'; // pencere, kapı, köşe taşı, ahşap karkas
import './landmarks.mjs'; // katedral, saat kulesi, manastır yıkıntısı
import './graves.mjs'; // mezar taşları
import './bushes.mjs'; // budanmış kayın çiti
import {toGLB} from './glb_writer.mjs';
import {vaultDetails, wallModel, lowModel} from './vault.mjs';
import {looseModels} from './books.mjs';
import {citadelModels} from './citadel.mjs';
import {climbModels, CLIMB} from './climb.mjs';
import {summitModels, SUMMIT} from './summit.mjs';
import {ruinModels, ruinDetails} from './ruins.mjs';
import {newLanterns} from './lanterns.mjs';
import {newRoses} from './roses.mjs';
import {wholeModels, wholeDetails} from './library_whole.mjs';
import {details} from './library.mjs'; // ASSETS'e Yanık Kütüphane'yi de ekler

const OUT = 'godot/planet/buildings';
const t0 = Date.now();
mkdirSync(OUT, {recursive: true});
const list = [];
let files = 0;
for (const [type, a] of Object.entries(ASSETS)) {
	if (a.c === 'doga' || a.nat || !a.b) continue; // doğa (porsuk da) build_decor'da; "mix" yalnızca editörün fırça karışımı
	const entry = {type, name: a.n, category: a.c, variants: a.v, sizes: [], lo: false};
	for (let v = 0; v < a.v; v++) {
		const {grp, box} = detailed(type, v);
		if (grp._lo) { // Viktorya evleri
			newLanterns(grp); // kapı fenerleri: Meshy'nin gotik feneri
			newRoses(grp, type.charCodeAt(0) * 1000 + type.length * 100 + v); // sarmaşık: tırmanan kırmızı gül
		}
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
writeFileSync(`${OUT}/library.json`, JSON.stringify(details(), null, 1)); // kütüphanenin engelleri, eşyaları, ateşleri
for (let q = 0; q < 8; q++) writeFileSync(`${OUT}/vault_${q}.glb`, toGLB(wallModel(q), `vault_${q}`)); // Hafıza Mahzeni: duvarlar
for (const q of [0, 2, 4, 6]) writeFileSync(`${OUT}/vault_kemer_${q}.glb`, toGLB(wallModel(q, true), `vault_kemer_${q}`));
for (const [name, model] of Object.entries(looseModels())) writeFileSync(`${OUT}/${name}.glb`, toGLB(model, name)); // havadaki kitaplar ve yapraklar
for (const [name, model] of Object.entries(citadelModels())) writeFileSync(`${OUT}/${name}.glb`, toGLB(model, name)); // Ebediyet Kulesi (yerleri citadel.json: build_planet)
for (const [name, model] of Object.entries(climbModels())) writeFileSync(`${OUT}/${name}.glb`, toGLB(model, name)); // kulenin içi: tırmanış
writeFileSync(`${OUT}/climb.json`, JSON.stringify(CLIMB, null, 1));
for (const [name, model] of Object.entries(summitModels())) writeFileSync(`${OUT}/${name}.glb`, toGLB(model, name)); // zirve: Işık Tiranı
writeFileSync(`${OUT}/summit.json`, JSON.stringify(SUMMIT, null, 1));
for (const [name, model] of Object.entries(ruinModels())) writeFileSync(`${OUT}/${name}.glb`, toGLB(model, name)); // kulenin yıkıntısı: epilog
writeFileSync(`${OUT}/ruins.json`, JSON.stringify(ruinDetails(), null, 1));
for (const [name, model] of Object.entries(wholeModels())) writeFileSync(`${OUT}/${name}.glb`, toGLB(model, name)); // kütüphanenin yanmadan önceki hali: açılış
writeFileSync(`${OUT}/saglam.json`, JSON.stringify(wholeDetails(), null, 1));
const low = lowModel();
writeFileSync(`${OUT}/vault_low.glb`, toGLB(low, 'vault_low'));
writeFileSync(`${OUT}/vault.json`, JSON.stringify(vaultDetails(), null, 1));
writeFileSync(`${OUT}/list.json`, JSON.stringify(list, null, 1));
console.log(`${files} dosya, ${Date.now() - t0} ms`);
