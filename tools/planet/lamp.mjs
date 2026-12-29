// Gotik sokak lambası (katedral feneri): Meshy'nin modeli kısa ve kalın direkliydi. Burada kaidesi ve feneri ayrı ölçeklenir, aradaki
// yivli direk uzatılır, direğin ortasına bir bilezik eklenir; dokular 1024'e iner ve uzaktan çizilen hafif bir kopyası çıkarılır.
// Çalıştırma (proje kökünden; ffmpeg ister):  node tools/planet/lamp.mjs     sonra  godot --headless --path godot --import
// public/models/kit/fener.glb → godot/assets/kit/fener.glb, fener_lo.glb (planet_objects.gd OWN; malzemesi planet_lamp.gdshader)
// ve fener_duvar.json: evlerin duvar fenerleri (sonra node tools/planet/build_buildings.mjs)
import {readFileSync, writeFileSync, mkdtempSync, rmSync} from 'node:fs';
import {execFileSync} from 'node:child_process';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {MeshoptSimplifier} from 'meshoptimizer';

const IN = 'public/models/kit/fener.glb', OUT = 'godot/assets/kit/fener';
const FOOT = -0.4759, SHAFT0 = -0.3, SHAFT1 = -0.215; // modelde: taban, direğin altı ve üstü
const BASE = 3.7, HEAD = 2.25; // kaidenin ve fenerin büyütülmesi
const BASE_HIGH = 0.72, POST = 2.0; // kaidenin yüksekliği, direğin boyu (m)
const RING = [-0.215, -0.17], RING_AT = 1.75, RING_SCALE = 2.9; // bilezik: fenerin boynundaki halkanın kopyası
const PANE = [2.88, 3.62]; // camların alt ve üst kenarı (planet_lamp.gdshader pane)
const SIZE = 1024, LOW = 700; // doku, uzak kopyanın üçgen sayısı

const file = readFileSync(IN), jsonLength = file.readUInt32LE(12);
const gltf = JSON.parse(file.subarray(20, 20 + jsonLength)), start = 28 + jsonLength;
const part = gltf.meshes[0].primitives[0];
function read(index, size) {
	const a = gltf.accessors[index], v = gltf.bufferViews[a.bufferView];
	const at = start + (v.byteOffset ?? 0) + (a.byteOffset ?? 0), stride = v.byteStride ?? size * 4;
	const out = a.componentType === 5126 ? new Float32Array(a.count * size) : new Uint32Array(a.count * size);
	for (let i = 0; i < a.count; i++) for (let c = 0; c < size; c++) out[i * size + c] = a.componentType === 5126 ? file.readFloatLE(at + i * stride + c * 4) : file.readUInt32LE(at + i * stride + c * 4);
	return out;
}
let pos = [...read(part.attributes.POSITION, 3)], nor = [...read(part.attributes.NORMAL, 3)], uv = [...read(part.attributes.TEXCOORD_0, 2)];
let index = [...read(part.indices, 1)];
const mix = (a, b, t) => a + (b - a) * t;

// Bileziğin üçgenleri (uzatmadan önce kopyalanır)
const ring = [];
for (let i = 0; i < index.length; i += 3) {
	const tri = index.slice(i, i + 3);
	if (tri.every(v => pos[v * 3 + 1] >= RING[0] && pos[v * 3 + 1] <= RING[1])) ring.push(...tri);
}
const count = pos.length / 3, copies = new Map();
const extra = {pos: [], nor: [], uv: []};
for (const v of ring) if (!copies.has(v)) {
	copies.set(v, count + copies.size);
	extra.pos.push(pos[v * 3] * RING_SCALE, RING_AT + (pos[v * 3 + 1] - RING[0]) * RING_SCALE, pos[v * 3 + 2] * RING_SCALE);
	extra.nor.push(...nor.slice(v * 3, v * 3 + 3));
	extra.uv.push(uv[v * 2], uv[v * 2 + 1]);
}
for (let i = 0; i < count; i++) {
	const y = pos[i * 3 + 1];
	let wide = HEAD, high = HEAD, to = BASE_HIGH + POST + (y - SHAFT1) * HEAD;
	if (y < SHAFT0) { high = BASE_HIGH / (SHAFT0 - FOOT); wide = BASE; to = (y - FOOT) * high; }
	else if (y < SHAFT1) { const t = (y - SHAFT0) / (SHAFT1 - SHAFT0); wide = mix(BASE * 0.8, HEAD, t); high = POST / (SHAFT1 - SHAFT0); to = BASE_HIGH + t * POST; }
	pos[i * 3] *= wide; pos[i * 3 + 1] = to; pos[i * 3 + 2] *= wide;
	const n = [nor[i * 3] / wide, nor[i * 3 + 1] / high, nor[i * 3 + 2] / wide], l = Math.hypot(...n) || 1;
	for (let c = 0; c < 3; c++) nor[i * 3 + c] = n[c] / l;
}
pos = new Float32Array([...pos, ...extra.pos]); nor = new Float32Array([...nor, ...extra.nor]); uv = new Float32Array([...uv, ...extra.uv]);
index = new Uint32Array([...index, ...ring.map(v => copies.get(v))]);

// Dokular
const dir = mkdtempSync(join(tmpdir(), 'fener-'));
const images = [0, 1, 2].map(i => {
	const v = gltf.bufferViews[gltf.images[i].bufferView], from = join(dir, `${i}.bin`), to = join(dir, `${i}.jpg`);
	writeFileSync(from, file.subarray(start + (v.byteOffset ?? 0), start + (v.byteOffset ?? 0) + v.byteLength));
	execFileSync('ffmpeg', ['-v', 'error', '-y', '-i', from, '-vf', `scale=${SIZE}:-1`, '-frames:v', '1', '-q:v', '3', to]);
	return readFileSync(to);
});
rmSync(dir, {recursive: true}); // yalnızca bu betiğin açtığı geçici klasör

function write(path, triangles, pictures) {
	const used = [...new Set(triangles)], place = new Map(used.map((v, i) => [v, i]));
	const pick = (list, size) => Float32Array.from(used.flatMap(v => [...list.subarray(v * size, v * size + size)]));
	const p = pick(pos, 3), low = [9, 9, 9], top = [-9, -9, -9];
	p.forEach((x, i) => { low[i % 3] = Math.min(low[i % 3], x); top[i % 3] = Math.max(top[i % 3], x); });
	const chunks = [], views = [];
	let offset = 0;
	const add = (array, target) => {
		const b = Buffer.isBuffer(array) ? array : Buffer.from(array.buffer, array.byteOffset, array.byteLength), pad = (4 - b.length % 4) % 4;
		views.push({buffer: 0, byteOffset: offset, byteLength: b.length, ...(target ? {target} : {})});
		chunks.push(b, Buffer.alloc(pad)); offset += b.length + pad;
	};
	add(p, 34962); add(pick(nor, 3), 34962); add(pick(uv, 2), 34962); add(Uint32Array.from(triangles, v => place.get(v)), 34963);
	pictures.forEach(b => add(b));
	const n = used.length, material = {name: 'fener', doubleSided: true, pbrMetallicRoughness: {}};
	if (pictures.length) {
		material.pbrMetallicRoughness = {baseColorTexture: {index: 0}, metallicRoughnessTexture: {index: 1}};
		material.normalTexture = {index: 2};
	}
	const json = {asset: {version: '2.0', generator: 'Necro lamp.mjs'}, scene: 0, scenes: [{nodes: [0]}], nodes: [{name: 'fener', mesh: 0}],
		meshes: [{name: 'fener', primitives: [{attributes: {POSITION: 0, NORMAL: 1, TEXCOORD_0: 2}, indices: 3, material: 0}]}], materials: [material],
		accessors: [{bufferView: 0, componentType: 5126, count: n, type: 'VEC3', min: low, max: top}, {bufferView: 1, componentType: 5126, count: n, type: 'VEC3'},
			{bufferView: 2, componentType: 5126, count: n, type: 'VEC2'}, {bufferView: 3, componentType: 5125, count: triangles.length, type: 'SCALAR'}],
		bufferViews: views, buffers: [{byteLength: offset}],
		...(pictures.length ? {images: pictures.map((_, i) => ({bufferView: 4 + i, mimeType: 'image/jpeg'})), textures: pictures.map((_, i) => ({source: i}))} : {})};
	let head = Buffer.from(JSON.stringify(json));
	head = Buffer.concat([head, Buffer.alloc((4 - head.length % 4) % 4, 32)]);
	const header = Buffer.alloc(20), second = Buffer.alloc(8);
	header.write('glTF'); header.writeUInt32LE(2, 4); header.writeUInt32LE(28 + head.length + offset, 8); header.writeUInt32LE(head.length, 12); header.write('JSON', 16);
	second.writeUInt32LE(offset, 0); second.write('BIN\0', 4);
	const all = Buffer.concat([header, head, second, ...chunks]);
	writeFileSync(path, all);
	console.log(`${path}: ${triangles.length / 3} üçgen, ${(all.length / 1e6).toFixed(2)} MB, boy ${(top[1] - low[1]).toFixed(2)} m, en ${(top[0] - low[0]).toFixed(2)} m`);
}
write(`${OUT}.glb`, index, images);
await MeshoptSimplifier.ready;
const [light, error] = MeshoptSimplifier.simplifyWithAttributes(index, pos, 3, uv, 2, [0.5, 0.5], null, LOW * 3, 0.2, ['Permissive', 'Prune']);
write(`${OUT}_lo.glb`, light, []);
// Ev kapılarının yanındaki küçük fenerler: yalnızca fenerin başı (boynu 0'da); build_buildings evlere bununla ekler
const HEAD_FROM = BASE_HIGH + POST - 0.02;
const top = [];
for (let i = 0; i < index.length; i += 3) if ([0, 1, 2].every(c => pos[index[i + c] * 3 + 1] >= HEAD_FROM)) top.push(index[i], index[i + 1], index[i + 2]);
const [small] = MeshoptSimplifier.simplifyWithAttributes(Uint32Array.from(top), pos, 3, uv, 2, [0.5, 0.5], null, 420 * 3, 0.2, ['Permissive', 'Prune']);
const round = (x) => +x.toFixed(4);
// Camın dışındaki üçgenlerin u'su 2 kaydırılır (doku tekrar ettiği için görüntü aynı): gölgelendirici yalnızca camları yakar
const isPane = (v) => pos[v * 3 + 1] > PANE[0] - 0.02 && pos[v * 3 + 1] < PANE[1] + 0.02;
const shift = [...small].map((_, i) => { const t = i - i % 3; return [0, 1, 2].every(c => isPane(small[t + c])) ? 0 : 2; });
writeFileSync(`${OUT}_duvar.json`, JSON.stringify({
	pos: [...small].flatMap(v => [pos[v * 3], pos[v * 3 + 1] - HEAD_FROM, pos[v * 3 + 2]].map(round)),
	nor: [...small].flatMap(v => [...nor.subarray(v * 3, v * 3 + 3)].map(round)),
	uv: [...small].flatMap((v, i) => [uv[v * 2] + shift[i], uv[v * 2 + 1]].map(round)),
}));
console.log(`duvar feneri ${small.length / 3} üçgen`);
console.log(`uzak kopyanın hatası ${error.toFixed(4)}, bilezik ${ring.length / 3} üçgen`);
