// Taş heykeller (Meshy): mezarlıktaki yas tutan melek, katedral ve saat kulesinin oluk canavarı, meydan çeşmesi. Asılları public/models/kit
// (Git dışında; yoksa landmarks.mjs editörün ya da kodun sade şekillerini kurar).
// Çalıştırma (proje kökünden; ffmpeg ister):  node tools/planet/statues.mjs    sonra build_buildings.mjs, sonra --import
// → godot/assets/kit/<ad>_renk.jpg, _normal.jpg, _puruz.jpg (malzemeleri: planet_materials.gd STATUES)
// Şekli build_buildings.mjs statue(ad, üçgen) ile buradan alır.
import {readFileSync, writeFileSync, existsSync, mkdtempSync, rmSync} from 'node:fs';
import {execFileSync} from 'node:child_process';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {pathToFileURL} from 'node:url';
import {MeshoptSimplifier} from 'meshoptimizer';
import {THREE} from './planet_assets.mjs';

const IN = 'public/models/kit/', OUT = 'godot/assets/kit/';
// ad → dokunun boyu, renginin ne kadarı kalsın (meleğin yüzü ve elleri maviydi: taş tek renk olsun, tonu oyun verir)
const NAMES = {'melek': [2048, 0.2], 'oluk-canavari': [1024, 0.45], 'cesme': [2048, 0.6]};
await MeshoptSimplifier.ready;

const cache = new Map();
function read(name) {
	if (cache.has(name)) return cache.get(name);
	const path = `${IN}${name}.glb`;
	if (!existsSync(path)) { cache.set(name, null); return null; }
	const file = readFileSync(path), length = file.readUInt32LE(12), gltf = JSON.parse(file.subarray(20, 20 + length)), start = 28 + length;
	const bytes = i => { const v = gltf.bufferViews[i]; return file.subarray(start + (v.byteOffset ?? 0), start + (v.byteOffset ?? 0) + v.byteLength); };
	const array = (index, size) => {
		const a = gltf.accessors[index], b = bytes(a.bufferView).subarray(a.byteOffset ?? 0), n = a.count * size;
		return Float32Array.from({length: n}, (_, i) => a.componentType === 5126 ? b.readFloatLE(i * 4) : b.readUInt32LE(i * 4));
	};
	const part = gltf.meshes[0].primitives[0];
	const model = {pos: array(part.attributes.POSITION, 3), nor: array(part.attributes.NORMAL, 3), uv: array(part.attributes.TEXCOORD_0, 2),
		index: Uint32Array.from(array(part.indices, 1)), pictures: gltf.images.map(p => bytes(p.bufferView))};
	cache.set(name, model);
	return model;
}

// Modelin kopyası: 1 birim boyunda, ortası (0, 0, 0)'da, önü +z. triangles: en çok kaç üçgen (0: hepsi)
export function statue(name, triangles = 0) {
	const m = read(name);
	if (!m) return null;
	let index = m.index;
	if (triangles && index.length > triangles * 3) [index] = MeshoptSimplifier.simplifyWithAttributes(index, m.pos, 3, m.uv, 2, [0.4, 0.4], null, triangles * 3, 0.2, ['Permissive', 'Prune']);
	const g = new THREE.BufferGeometry(), pick = (list, size) => new THREE.Float32BufferAttribute([...index].flatMap(v => [...list.subarray(v * size, v * size + size)]), size);
	g.setAttribute('position', pick(m.pos, 3)); g.setAttribute('normal', pick(m.nor, 3)); g.setAttribute('uv', pick(m.uv, 2));
	g.userData.own = true; // doku koordinatı kendisinin (facades.mjs)
	return g;
}

// Çeşmenin havuzu göğüs hizasındaydı: rim'in altı bastırılır, üstü olduğu gibi iner
export const FOUNTAIN = {size: 3.4 / 0.579, rim: 1.4, low: 0.72, water: 0.8, inside: 1.46, spout: [0.53, 1.885], fall: 0.98};
export function fountain() {
	const g = statue('cesme');
	if (!g) return null;
	const {size, rim, low} = FOUNTAIN, p = g.attributes.position, n = g.attributes.normal, v = new THREE.Vector3();
	for (let i = 0; i < p.count; i++) {
		const y = (p.getY(i) + 0.5) * size;
		p.setXYZ(i, p.getX(i) * size, y < rim ? y * low : y - rim * (1 - low), p.getZ(i) * size);
		if (y < rim) { v.fromBufferAttribute(n, i); v.y /= low; v.normalize(); n.setXYZ(i, v.x, v.y, v.z); }
	}
	return g;
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
	const dir = mkdtempSync(join(tmpdir(), 'heykel-'));
	for (const [name, [size, saturation]] of Object.entries(NAMES)) {
		const m = read(name);
		if (!m) { console.log(`${name}: ${IN}${name}.glb yok, atlandı`); continue; }
		const [color, rough, normal] = m.pictures.map((b, i) => { const f = join(dir, `${name}-${i}`); writeFileSync(f, b); return f; });
		for (const [from, to, filter] of [[color, 'renk', `hue=s=${saturation}`], [rough, 'puruz', 'extractplanes=g'], [normal, 'normal', 'format=rgb24']]) {
			const path = `${OUT}${name}_${to}.jpg`;
			execFileSync('ffmpeg', ['-v', 'error', '-y', '-i', from, '-vf', `${filter},scale=${size}:-1`, '-frames:v', '1', '-q:v', '3', path]);
			writeFileSync(`${path}.import`, ['[remap]', '', 'importer="texture"', 'type="CompressedTexture2D"', '', '[params]', '',
				'compress/mode=2', 'compress/high_quality=false', `compress/normal_map=${to === 'normal' ? 2 : 0}`, 'mipmaps/generate=true', 'detect_3d/compress_to=0', ''].join('\n'));
		}
		console.log(`${name}: ${m.index.length / 3} üçgen, dokular ${size} px`);
	}
	rmSync(dir, {recursive: true}); // yalnızca bu betiğin açtığı geçici klasör
}
