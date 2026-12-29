// THREE.Group'tan .glb (ikili glTF) yazar: her çocuk Mesh tek malzemeli; hepsi tek mesh'in yüzeyleri olur (Godot'da tek
// MeshInstance3D / MultiMesh). Malzeme adları editörün MATS anahtarları; dokular PNG olarak gömülür.
import {THREE, MATS} from './planet_assets.mjs';
import {encodePNG} from './mini_canvas.mjs';

// Bir THREE.Group'u (her çocuk: tek malzemeli Mesh) tek mesh'li, çok yüzeyli .glb'ye çevirir
export function toGLB(group, name) {
	const matName = new Map(Object.entries(MATS).map(([k, m]) => [m, k]));
	const bin = [], views = [], accessors = [], materials = [], textures = [], images = [], samplers = [], primitives = [];
	let offset = 0;
	const imageOf = new Map();
	const addView = (buf, target) => {
		const pad = (4 - buf.length % 4) % 4;
		bin.push(buf, Buffer.alloc(pad));
		views.push({buffer: 0, byteOffset: offset, byteLength: buf.length, ...(target ? {target} : {})});
		offset += buf.length + pad;
		return views.length - 1;
	};
	const addAccessor = (arr, size, withBounds) => {
		const view = addView(Buffer.from(arr.buffer, arr.byteOffset, arr.byteLength), 34962);
		const acc = {bufferView: view, componentType: 5126, count: arr.length / size, type: {2: 'VEC2', 3: 'VEC3'}[size]};
		if (withBounds) {
			const min = [Infinity, Infinity, Infinity], max = [-Infinity, -Infinity, -Infinity];
			for (let i = 0; i < arr.length; i += 3) for (let c = 0; c < 3; c++) { min[c] = Math.min(min[c], arr[i + c]); max[c] = Math.max(max[c], arr[i + c]); }
			acc.min = min; acc.max = max;
		}
		accessors.push(acc);
		return accessors.length - 1;
	};
	const textureOf = (map) => {
		if (!imageOf.has(map)) {
			images.push({bufferView: addView(encodePNG(map.image)), mimeType: 'image/png'});
			const repeat = map.wrapS === THREE.RepeatWrapping;
			samplers.push({magFilter: 9729, minFilter: 9987, wrapS: repeat ? 10497 : 33071, wrapT: repeat ? 10497 : 33071});
			textures.push({source: images.length - 1, sampler: samplers.length - 1});
			imageOf.set(map, textures.length - 1);
		}
		return imageOf.get(map);
	};
	for (const mesh of group.children) {
		const m = mesh.material, g = mesh.geometry;
		const pos = new Float32Array(g.attributes.position.array);
		let nor = new Float32Array(g.attributes.normal.array);
		if (m.flatShading) nor = faceNormals(pos);
		const attributes = {POSITION: addAccessor(pos, 3, true), NORMAL: addAccessor(nor, 3)};
		if (g.attributes.uv) attributes.TEXCOORD_0 = addAccessor(new Float32Array(g.attributes.uv.array), 2);
		if (g.attributes.uv1) attributes.TEXCOORD_1 = addAccessor(new Float32Array(g.attributes.uv1.array), 2); // camlar (facades.mjs)
		const pbr = {baseColorFactor: [m.color.r, m.color.g, m.color.b, 1], metallicFactor: m.metalness, roughnessFactor: m.roughness};
		if (m.map) pbr.baseColorTexture = {index: textureOf(m.map)};
		const mat = {name: matName.get(m) ?? 'malzeme', pbrMetallicRoughness: pbr, doubleSided: m.side === THREE.DoubleSide};
		if (m.alphaTest > 0) { mat.alphaMode = 'MASK'; mat.alphaCutoff = m.alphaTest; }
		const e = m.emissive.clone().multiplyScalar(m.emissiveIntensity);
		if (e.r + e.g + e.b > 0) mat.emissiveFactor = [e.r, e.g, e.b].map(x => Math.min(1, x));
		materials.push(mat);
		primitives.push({attributes, material: materials.length - 1});
	}
	const json = {
		asset: {version: '2.0', generator: 'Necro build_decor.mjs'},
		scene: 0, scenes: [{nodes: [0]}], nodes: [{name, mesh: 0}], meshes: [{name, primitives}],
		materials, accessors, bufferViews: views, buffers: [{byteLength: offset}],
		...(images.length ? {images, samplers, textures} : {}),
	};
	let jsonBuf = Buffer.from(JSON.stringify(json));
	jsonBuf = Buffer.concat([jsonBuf, Buffer.alloc((4 - jsonBuf.length % 4) % 4, 0x20)]);
	const binBuf = Buffer.concat(bin);
	const chunkHead = (len, type) => { const b = Buffer.alloc(8); b.writeUInt32LE(len); b.writeUInt32LE(type, 4); return b; };
	const header = Buffer.alloc(12);
	header.writeUInt32LE(0x46546C67); header.writeUInt32LE(2, 4);
	header.writeUInt32LE(12 + 8 + jsonBuf.length + 8 + binBuf.length, 8);
	return Buffer.concat([header, chunkHead(jsonBuf.length, 0x4E4F534A), jsonBuf, chunkHead(binBuf.length, 0x004E4942), binBuf]);
}

// Düz gölgeli malzemeler (editörde flatShading) için her üçgene kendi yüz normali
function faceNormals(pos) {
	const out = new Float32Array(pos.length);
	for (let i = 0; i < pos.length; i += 9) {
		const ax = pos[i + 3] - pos[i], ay = pos[i + 4] - pos[i + 1], az = pos[i + 5] - pos[i + 2];
		const bx = pos[i + 6] - pos[i], by = pos[i + 7] - pos[i + 1], bz = pos[i + 8] - pos[i + 2];
		let nx = ay * bz - az * by, ny = az * bx - ax * bz, nz = ax * by - ay * bx;
		const l = Math.hypot(nx, ny, nz) || 1;
		nx /= l; ny /= l; nz /= l;
		for (let k = 0; k < 9; k += 3) { out[i + k] = nx; out[i + k + 1] = ny; out[i + k + 2] = nz; }
	}
	return out;
}
