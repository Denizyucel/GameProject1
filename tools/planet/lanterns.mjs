// Viktorya evlerinin kapı fenerleri: editörün kutu fenerinin (planet_assets.mjs wallLantern) yerine gotik fenerin küçüğü.
// Şekli lamp.mjs'nin yazdığı godot/assets/kit/fener_duvar.json'dan; dosya yoksa editörünki kalır.
import {readFileSync, existsSync} from 'node:fs';
import {THREE, MATS} from './planet_assets.mjs';

const FILE = 'godot/assets/kit/fener_duvar.json';
const SCALE = 0.48, DOWN = 0.3; // boyu ~0.75 m; tabanı eski fenerin ortasından bu kadar aşağıda (kolu çatısının dibinden tutar)
const shape = existsSync(FILE) ? JSON.parse(readFileSync(FILE, 'utf8')) : null;
MATS.fenerDuvar = new THREE.MeshStandardMaterial({color: '#2a2a2c', roughness: 0.7});

export function newLanterns(group) {
	const old = group.children.find(m => m.material === MATS.lampGlow);
	if (!shape || !old) return;
	const p = old.geometry.attributes.position, places = [];
	for (let i = 0; i < p.count; i += 36) { // her fener bir kutu: 12 üçgen; ilk yüzü +x'e, beşincisi +z'ye bakar
		const n = old.geometry.attributes.normal, middle = new THREE.Vector3(), v = new THREE.Vector3();
		for (let k = 0; k < 36; k++) middle.add(v.fromBufferAttribute(p, i + k));
		const x = new THREE.Vector3().fromBufferAttribute(n, i), z = new THREE.Vector3().fromBufferAttribute(n, i + 24);
		places.push(new THREE.Matrix4().makeBasis(x, new THREE.Vector3().crossVectors(z, x), z).setPosition(middle.divideScalar(36)));
	}
	// Eski fenerin demir külahı ve tabanı: bütün köşeleri fenerin kutusunda kalan üçgenler
	const iron = group.children.find(m => m.material === MATS.iron);
	if (iron) {
		const back = places.map(m => m.clone().invert()), g = iron.geometry, keep = [], v = new THREE.Vector3(), q = g.attributes.position;
		for (let i = 0; i < q.count; i += 3) {
			const gone = back.some(m => [0, 1, 2].every(c => { v.fromBufferAttribute(q, i + c).applyMatrix4(m); return Math.abs(v.x) < 0.22 && Math.abs(v.z) < 0.22 && v.y > -0.22 && v.y < 0.38; }));
			if (!gone) keep.push(i, i + 1, i + 2);
		}
		const small = new THREE.BufferGeometry();
		for (const [name, a] of Object.entries(g.attributes)) small.setAttribute(name, new THREE.Float32BufferAttribute(keep.flatMap(k => [...a.array.subarray(k * a.itemSize, (k + 1) * a.itemSize)]), a.itemSize));
		iron.geometry = small;
	}
	const pos = [], nor = [], uv = [], v = new THREE.Vector3(), turn = new THREE.Matrix3();
	for (const m of places) {
		turn.setFromMatrix4(m);
		for (let i = 0; i < shape.pos.length; i += 3) {
			v.set(shape.pos[i] * SCALE, shape.pos[i + 1] * SCALE - DOWN, shape.pos[i + 2] * SCALE).applyMatrix4(m); pos.push(v.x, v.y, v.z);
			v.set(shape.nor[i], shape.nor[i + 1], shape.nor[i + 2]).applyMatrix3(turn); nor.push(v.x, v.y, v.z);
		}
		uv.push(...shape.uv);
	}
	const g = new THREE.BufferGeometry();
	g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
	g.setAttribute('normal', new THREE.Float32BufferAttribute(nor, 3));
	g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
	group.remove(old);
	group.add(new THREE.Mesh(g, MATS.fenerDuvar));
}
