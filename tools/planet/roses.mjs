// Viktorya evlerinin sarmaşığı: editörün düz renkli kareleri (planet_assets.mjs ivyFace) yerine tırmanan gül. Karelerin yerleri korunur:
// her nokta altındaki en yakın noktaya bağlanıp dal olur; noktalara yaprak demeti, bir kısmına kabarık kırmızı gül konur.
// Çizimler tools/textures/make_roses.mjs'den (gul.png, dört kare); dosya yoksa editörünki kalır.
import {existsSync} from 'node:fs';
import {THREE, MATS, mulberry32} from './planet_assets.mjs';

const READY = existsSync('godot/textures/yaprak/gul.png');
const CARD = [0.17, 0.25]; // yaprak demetinin yarı boyu (m)
const ROSE = [0.085, 0.125], BUD = [0.04, 0.06]; // gülün ve küçüklerinin yarıçapı (m)
const APART = 0.36, SHARE = 0.4; // güllerin arası (m), gül olmayı deneyen noktaların oranı
const LINK = 0.75; // dal en çok bu kadar uzağa bağlanır (m)
MATS.gul = new THREE.MeshStandardMaterial({color: '#4a6b31', roughness: 0.75, side: THREE.DoubleSide});
const V = (x = 0, y = 0, z = 0) => new THREE.Vector3(x, y, z);

export function newRoses(group, seed) {
	const old = group.children.filter(m => m.material === MATS.vIvyA || m.material === MATS.vIvyG);
	if (!READY || !old.length) return;
	const rnd = mulberry32(seed), rr = (a, b) => a + (b - a) * rnd(), pos = [], nor = [], uv = [];
	const corner = (p, n, u, v) => { pos.push(p.x, p.y, p.z); nor.push(n.x, n.y, n.z); uv.push(u, v); };
	// Kareler → noktalar, duvar duvar (aynı yöne bakan, aynı düzlemdekiler)
	const walls = new Map();
	for (const mesh of old) {
		const p = mesh.geometry.attributes.position, q = [V(), V(), V()];
		for (let i = 0; i < p.count; i += 6) {
			q.forEach((v, k) => v.fromBufferAttribute(p, i + k));
			const at = q[0].clone().add(q[2]).multiplyScalar(0.5), n = q[1].clone().sub(q[0]).cross(q[2].clone().sub(q[0])).normalize();
			if (n.dot(at) < 0) n.negate(); // dışa (evin ortasından uzağa)
			const key = [Math.round(n.x * 20), Math.round(n.z * 20), Math.round(n.dot(at) * 4)].join();
			if (!walls.has(key)) walls.set(key, {n, points: []});
			walls.get(key).points.push(at);
		}
	}
	for (const {n, points} of walls.values()) {
		const up = V(0, 1, 0), right = up.clone().cross(n).normalize();
		points.sort((a, b) => a.y - b.y);
		// Dallar: her noktanın altındaki en yakını; kalınlık üstünde taşıdığı nokta sayısından
		const parent = points.map((p, i) => {
			let best = -1, score = LINK;
			for (let k = i - 1; k >= 0 && p.y - points[k].y < LINK; k--) {
				const dy = p.y - points[k].y, d = p.distanceTo(points[k]) + (dy < 0.1 ? 0.35 : 0);
				if (d < score) { score = d; best = k; }
			}
			return best;
		});
		const load = points.map(() => 1);
		for (let i = points.length - 1; i > 0; i--) if (parent[i] >= 0) load[parent[i]] += load[i];
		const thick = (i) => Math.min(0.026, 0.006 + 0.0028 * Math.sqrt(load[i]));
		const joint = points.map(p => p.clone().addScaledVector(n, 0.01));
		points.forEach((p, i) => {
			const from = parent[i] >= 0 ? joint[parent[i]] : p.y < 0.5 ? V(p.x, -0.1, p.z).addScaledVector(n, 0.02) : null;
			if (!from || load[i] < 3) return;
			const mid = from.clone().add(joint[i]).multiplyScalar(0.5).addScaledVector(right, rr(-0.06, 0.06)).addScaledVector(n, rr(0, 0.03));
			const path = [from, mid, joint[i]], wide = [thick(parent[i] >= 0 ? parent[i] : i), thick(i), thick(i)];
			const ring = path.map((c, k) => [0, 1, 2].map(s => {
				const a = s / 3 * 6.283 + 0.5, side = right.clone().multiplyScalar(Math.cos(a)).addScaledVector(n, Math.sin(a));
				return {p: c.clone().addScaledVector(side, wide[k]), n: side, u: 0.012 + s * 0.02, v: 0.92 + k * 0.03};
			}));
			for (let k = 0; k < 2; k++) for (let s = 0; s < 3; s++) {
				const a = ring[k][s], b = ring[k][(s + 1) % 3], c = ring[k + 1][(s + 1) % 3], d = ring[k + 1][s];
				for (const x of [a, b, c, a, c, d]) corner(x.p, x.n, x.u, x.v);
			}
		});
		// Yaprak demetleri: ortası duvardan kalkık, kenarları hafif düşen dört üçgen
		for (const p of points) {
			const h = rr(...CARD), turn = rr(0, 6.283), cell = rnd() < 0.5 ? 0 : 0.5;
			const x = right.clone().multiplyScalar(Math.cos(turn)).addScaledVector(up, Math.sin(turn)), y = right.clone().multiplyScalar(-Math.sin(turn)).addScaledVector(up, Math.cos(turn));
			const middle = p.clone().addScaledVector(n, rr(0.04, 0.09));
			const tips = [[-1, -1], [1, -1], [1, 1], [-1, 1]].map(([a, b]) => {
				const out = x.clone().multiplyScalar(a * h).addScaledVector(y, b * h);
				return {p: middle.clone().add(out).addScaledVector(n, rr(-0.05, 0.05) + (out.y < 0 ? 0.03 : -0.02)), n: n.clone().addScaledVector(out, 1.6).normalize(), u: cell + (a + 1) / 4, v: (1 - b) / 4};
			});
			for (let k = 0; k < 4; k++) { const a = tips[k], b = tips[(k + 1) % 4]; corner(middle, n, cell + 0.25, 0.25); corner(a.p, a.n, a.u, a.v); corner(b.p, b.n, b.u, b.v); }
		}
		// Güller: sekiz üçgenlik kubbe; duvardan dışa ve biraz yukarı bakar
		const placed = [];
		const bloom = (p, radius) => {
			const face = n.clone().addScaledVector(right, rr(-0.55, 0.55)).addScaledVector(up, rr(-0.1, 0.55)).normalize();
			const x = up.clone().cross(face).normalize(), y = face.clone().cross(x), turn = rr(0, 6.283), cell = rnd() < 0.5 ? 0 : 0.5;
			const middle = p.clone().addScaledVector(face, radius * 0.45);
			const rim = [...Array(8)].map((_, k) => {
				const a = k / 8 * 6.283, c = Math.cos(a), s = Math.sin(a), out = x.clone().multiplyScalar(c).addScaledVector(y, s);
				return {p: p.clone().addScaledVector(out, radius * 1.08), n: face.clone().addScaledVector(out, 0.6).normalize(), u: cell + 0.25 + Math.cos(a + turn) * 0.23, v: 0.75 - Math.sin(a + turn) * 0.23};
			});
			for (let k = 0; k < 8; k++) { const a = rim[k], b = rim[(k + 1) % 8]; corner(middle, face, cell + 0.25, 0.75); corner(a.p, a.n, a.u, a.v); corner(b.p, b.n, b.u, b.v); }
		};
		for (const p of points) {
			if (p.y < 0.35 || rnd() > SHARE || placed.some(q => q.distanceTo(p) < APART)) continue;
			placed.push(p);
			bloom(p.clone().addScaledVector(n, 0.12), rr(...ROSE));
			if (rnd() < 0.5) bloom(p.clone().addScaledVector(n, 0.11).addScaledVector(right, (rnd() < 0.5 ? -1 : 1) * rr(0.13, 0.2)).addScaledVector(up, rr(-0.14, 0.14)), rr(...BUD));
		}
	}
	const g = new THREE.BufferGeometry();
	for (const [name, list, size] of [['position', pos, 3], ['normal', nor, 3], ['uv', uv, 2]]) g.setAttribute(name, new THREE.Float32BufferAttribute(list, size));
	group.remove(...old);
	group.add(new THREE.Mesh(g, MATS.gul));
}
