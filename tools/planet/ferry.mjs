// Kayıkçı ve kayığı (Act II'nin deniz geçişi): Meshy topluluğundan "The Ferryman" (tjcraft41, CC0; 3,1 milyon üçgen, 124 MB; Git dışında).
// Oyunun ölçüsüne getirir (pruva +z, su çizgisi y = 0, kayıkçı SCALE ile 2,1 m), üçgenlerini azaltır, dokularını ayrı yazar.
// Çalıştırma (proje kökünden, ~10 sn):  node --max-old-space-size=6000 tools/planet/ferry.mjs    sonra --import
// → godot/assets/npc/kayikci.glb, kayikci_renk.jpg, _puruz.jpg, _normal.jpg   (malzemesi planet_ferry.gdshader, planet_boat.gd kurar)
import {readFileSync, writeFileSync, existsSync} from 'node:fs';
import {MeshoptSimplifier} from 'meshoptimizer';

const IN = 'public/models/Kayak/Kayak-glb.glb', OUT = 'godot/assets/npc/kayikci';
const SCALE = 2.95;      // modelin bir birimi kaç metre
const WATERLINE = -0.36; // su çizgisi (modelin biriminde): gövdenin altı 0,35 m suda kalır
const TRIANGLES = 45000;

await MeshoptSimplifier.ready;
const file = readFileSync(IN), length = file.readUInt32LE(12), gltf = JSON.parse(file.subarray(20, 20 + length)), start = 28 + length;
const view = i => { const v = gltf.bufferViews[i]; return file.subarray(start + (v.byteOffset ?? 0), start + (v.byteOffset ?? 0) + v.byteLength); };
const read = (index, size) => {
	const a = gltf.accessors[index], b = view(a.bufferView).subarray(a.byteOffset ?? 0);
	return Float32Array.from({length: a.count * size}, (_, i) => b.readFloatLE(i * 4));
};
const part = gltf.meshes[0].primitives[0], count = gltf.accessors[part.attributes.POSITION].count;
const pos = read(part.attributes.POSITION, 3), nor = read(part.attributes.NORMAL, 3), uv = read(part.attributes.TEXCOORD_0, 2);
const faces = view(gltf.accessors[part.indices].bufferView), whole = Uint32Array.from({length: gltf.accessors[part.indices].count}, (_, i) => faces.readUInt32LE(i * 4));
for (let i = 0; i < count; i++) { // pruva -x'ten +z'ye: y ekseninde çeyrek dönüş
	const [x, y, z] = pos.subarray(i * 3, i * 3 + 3), [a, b, c] = nor.subarray(i * 3, i * 3 + 3);
	pos.set([z * SCALE, (y - WATERLINE) * SCALE, -x * SCALE], i * 3);
	nor.set([c, b, -a], i * 3);
}
const [index, error] = MeshoptSimplifier.simplifyWithAttributes(whole, pos, 3, uv, 2, [0.4, 0.4], null, TRIANGLES * 3, 0.2, ['Permissive', 'Prune']);

// Yalnızca kullanılan köşeler
const slot = new Map(), kept = [];
const list = Uint32Array.from(index, v => { if (!slot.has(v)) { slot.set(v, kept.length); kept.push(v); } return slot.get(v); });
const pick = (from, size) => Float32Array.from({length: kept.length * size}, (_, i) => from[kept[Math.floor(i / size)] * size + i % size]);
const P = pick(pos, 3), blocks = [P, pick(nor, 3), pick(uv, 2), list].map(a => Buffer.from(a.buffer, a.byteOffset, a.byteLength));
const low = [0, 1, 2].map(k => P.reduce((m, v, i) => i % 3 === k ? Math.min(m, v) : m, Infinity)), high = [0, 1, 2].map(k => P.reduce((m, v, i) => i % 3 === k ? Math.max(m, v) : m, -Infinity));
let at = 0;
const views = blocks.map((b, i) => { const v = {buffer: 0, byteOffset: at, byteLength: b.length, target: i < 3 ? 34962 : 34963}; at += b.length; return v; });
const out = {asset: {version: '2.0'}, scene: 0, scenes: [{nodes: [0]}], nodes: [{mesh: 0, name: 'Kayikci'}], materials: [{name: 'kayikci', doubleSided: true}],
	meshes: [{name: 'Kayikci', primitives: [{attributes: {POSITION: 0, NORMAL: 1, TEXCOORD_0: 2}, indices: 3, material: 0}]}],
	accessors: [{bufferView: 0, componentType: 5126, count: kept.length, type: 'VEC3', min: low, max: high}, {bufferView: 1, componentType: 5126, count: kept.length, type: 'VEC3'},
		{bufferView: 2, componentType: 5126, count: kept.length, type: 'VEC2'}, {bufferView: 3, componentType: 5125, count: list.length, type: 'SCALAR'}],
	bufferViews: views, buffers: [{byteLength: at}]};
let text = Buffer.from(JSON.stringify(out)); text = Buffer.concat([text, Buffer.alloc((4 - text.length % 4) % 4, 32)]);
const head = (n, kind) => { const b = Buffer.alloc(8); b.writeUInt32LE(n, 0); b.writeUInt32LE(kind, 4); return b; };
const top = Buffer.alloc(12); top.writeUInt32LE(0x46546c67, 0); top.writeUInt32LE(2, 4); top.writeUInt32LE(28 + text.length + at, 8);
writeFileSync(`${OUT}.glb`, Buffer.concat([top, head(text.length, 0x4e4f534a), text, head(at, 0x004e4942), ...blocks]));

['renk', 'puruz', 'normal'].forEach((name, i) => {
	const path = `${OUT}_${name}.jpg`;
	writeFileSync(path, view(gltf.images[i].bufferView));
	// Ekran kartında sıkıştırılmış ve küçültülmüş kopyalı: yoksa Godot sıkıştırmadan alır
	if (!existsSync(path + '.import')) writeFileSync(path + '.import', '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=2\nmipmaps/generate=true\n' + (name === 'normal' ? 'compress/normal_map=1\n' : ''));
});
console.log(`${whole.length / 3} → ${list.length / 3} üçgen, ${kept.length} köşe (sapma ${(error * 100).toFixed(2)}%); boyutu ${high.map((v, k) => (v - low[k]).toFixed(2)).join(' x ')} m, altı ${low[1].toFixed(2)}, üstü ${high[1].toFixed(2)}`);
