// Çalılar ve budanmış kayın çiti (editörünkiler: birkaç yaprak kareli turuncu top, yapraklı düz kutu). Yerleri ve çeşit sayısı
// editördekiyle aynı; çalıları build_decor.mjs, çiti (OWN.hedge) build_buildings.mjs yazar. Parçaları trees.mjs'nin: dipten çıkan ince
// dallar ve uçlarında sürgün kartları (tools/textures/make_leaves.mjs dl*).
//   0 kuşburnu (yay gibi eğilen dallar)   1 alıç (sık, yuvarlak)   2 kayın sürgünü   3 böğürtlen (alçak, yayılan)   4 kuru diken   5 ardıç
//   bush(çeşit): ~800 üçgen; bush(çeşit, 1): uzak (~140); bush(çeşit, 2): ufuk (~70)
import {THREE, MATS, mulberry32} from './planet_assets.mjs';
import {Mesh, V, between, whole, across, grow, along, thin, tube, card, KEEP} from './trees.mjs';
import {OWN} from './facades.mjs';

// Açık çalılar yalnızca dallardan; sık çalılar üst üste binen öbeklerden (lobes): her öbeğin yüzeyi dışa bakan sürgünlerle kaplı, içi koyu.
// n: dal sayısı, len: dalın boyu (m), tilt: düşeyle açısı [ortadaki, dıştaki], rise: < 0 ucu sarkar, sprays: daldaki sürgün, size: sürgünün boyu (m)
// lobes: öbek sayısı, wide / tall: öbeğin yarı eni ve yarı boyu (m), apart: öbeklerin ortadan uzaklığı, up: sürgünler ne kadar yukarı baksın
const KINDS = [
	{n: [14, 16], len: [1.35, 1.9], tilt: [0.15, 0.95], rise: -0.62, wander: 0.2, sprays: 9, size: [0.38, 0.58], leaves: ['dlBush'], bare: 0.06},
	{n: [5, 6], len: [1.1, 1.45], tilt: [0.1, 0.9], rise: 0.1, wander: 0.35, sprays: 4, size: [0.42, 0.6], leaves: ['dlBush', 'dlBush', 'dlBush', 'dlBeech'], bare: 0.05, lobes: 4, wide: [0.42, 0.58], tall: [0.4, 0.55], apart: 0.46, up: 0.7, core: 'bushCore'},
	{n: [6, 7], len: [1.4, 1.9], tilt: [0.05, 0.5], rise: 0.15, wander: 0.2, sprays: 5, size: [0.42, 0.62], leaves: ['dlBeech'], bare: 0.04, lobes: 3, wide: [0.4, 0.5], tall: [0.5, 0.75], apart: 0.36, up: 1.0, core: 'bushCore'},
	{n: [8, 9], len: [1.1, 1.6], tilt: [0.6, 1.2], rise: -0.95, wander: 0.24, sprays: 5, size: [0.4, 0.55], leaves: ['dlBush'], bare: 0.08, lobes: 5, wide: [0.4, 0.56], tall: [0.26, 0.4], apart: 0.66, up: 0.7, core: 'bushCore'},
	{n: [12, 14], len: [0.9, 1.5], tilt: [0.1, 1.15], rise: 0.1, wander: 0.6, sprays: 5, size: [0.6, 0.9], leaves: ['dlBare', 'dlBare', 'dlBare', 'dlBare', 'dlBeech'], bare: 0},
	{n: [4, 5], len: [0.9, 1.3], tilt: [0.1, 1.0], rise: 0.3, wander: 0.12, sprays: 4, size: [0.4, 0.58], leaves: ['dlYew'], bare: 0, lobes: 4, wide: [0.34, 0.46], tall: [0.42, 0.66], apart: 0.4, up: 0.8, core: 'yewCore'},
];

export function bush(v, far = 0) {
	const o = KINDS[v], r = mulberry32(v * 457 + 21), m = new Mesh(), stems = [], sprays = [], n = whole(r, o.n), az0 = r() * 6.283, pick = () => r() < o.bare ? 'dlBare' : o.leaves[Math.floor(r() * o.leaves.length)];
	for (let i = 0; i < n; i++) {
		const t = (i + 0.5) / n, az = az0 + i * 2.39996 + (r() - 0.5) * 0.5, tilt = o.tilt[0] + (o.tilt[1] - o.tilt[0]) * Math.sqrt(t) + (r() - 0.5) * 0.2, len = between(r, o.len) * (1 - 0.18 * t);
		const out = V(Math.cos(az), 0, Math.sin(az)), pts = grow(r, out.clone().multiplyScalar(0.05 + 0.14 * t).add(V(0, -0.12, 0)), out.clone().multiplyScalar(Math.sin(tilt)).add(V(0, Math.cos(tilt), 0)), len, 5, o.wander, o.rise);
		stems.push({pts, r0: 0.012 + len * 0.008});
		for (let q = 0; q < o.sprays; q++) {
			const from = o.lobes ? 0.5 : 0.14, [p, d] = along(pts, from + (1 - from) * (q + 0.3 + r() * 0.6) / o.sprays), last = q === o.sprays - 1;
			const way = V(r() - 0.5, (r() - 0.35) * 0.9, r() - 0.5).multiplyScalar(last ? 0.6 : 1.9).add(d).addScaledVector(out, 0.35).normalize();
			if (p.y < 0.1) p.y = 0.1;
			sprays.push({p, d: way, s: between(r, o.size), mk: pick(), roll: r() - 0.5, id: r(), droop: r()});
		}
	}
	const lobes = Array.from({length: o.lobes ?? 0}, (_, i) => { const a = az0 + i * 6.283 / o.lobes + (r() - 0.5) * 0.7, q = o.apart * (0.8 + 0.4 * r()), h = between(r, o.tall); return {c: V(Math.cos(a) * q, h * 0.82, Math.sin(a) * q), w: between(r, o.wide), h}; });
	for (const L of lobes) for (let i = 0, k = 26; i < k; i++) { // yüzeye dengeli dağılan noktalar (altın açı); toprağın altına ve komşu öbeğin içine düşen atlanır
		const y = 1 - 1.75 * (i + 0.5) / k, a = i * 2.39996 + az0, q = Math.sqrt(1 - y * y), n = V(Math.cos(a) * q, y, Math.sin(a) * q), p = V(n.x * L.w, n.y * L.h, n.z * L.w).multiplyScalar(0.8).add(L.c), size = between(r, o.size);
		if (p.y < 0.02 || lobes.some(M => M !== L && V((p.x - M.c.x) / M.w, (p.y - M.c.y) / M.h, (p.z - M.c.z) / M.w).length() < 0.72)) continue;
		const d = n.clone().multiplyScalar(0.28).add(V((r() - 0.5) * 0.6, o.up * (0.65 + 0.5 * r()), (r() - 0.5) * 0.6)).normalize();
		sprays.push({p: p.addScaledVector(d, -size * 0.42), d, s: size, mk: pick(), roll: (r() - 0.5) * 0.35, id: r(), droop: r() * 0.6});
	}
	const box = new THREE.Box3().setFromPoints(sprays.map(q => q.p.clone().addScaledVector(q.d, q.s * 0.6))), c = box.getCenter(V(0, 0, 0)), e = box.getSize(V(0, 0, 0)).multiplyScalar(0.5);
	c.y *= 0.7; // ışık: alttaki yapraklar da biraz yukarı baksın
	stems.forEach((q, i) => { if (far === 2 || (far && i % 3)) return; tube(m, 'bark', far ? thin(q.pts, 1) : q.pts, (t) => q.r0 * (1 - 0.75 * t), 3); });
	sprays.forEach((q, i) => { if (!far || i * 0.4142 % 1 < KEEP[far]) card(m, q, c, e, 0.4, far); });
	for (const L of lobes) dark(m, L, o.core, far);
	return m.group();
}
// Öbeğin koyu içi: yaprakların arasından arkası görünmesin
function dark(m, L, mk, far) {
	const seg = far ? 4 : 6, rows = far ? 2 : 3, big = far === 2 ? 0.8 : 0.56;
	const at = (i, k) => { const b = Math.PI * (0.06 + 0.72 * i / rows), a = k % seg / seg * 6.283, n = V(Math.sin(b) * Math.cos(a), Math.cos(b), Math.sin(b) * Math.sin(a)); return [V(n.x * L.w, n.y * L.h, n.z * L.w).multiplyScalar(big).add(L.c), n, [k / seg * 3, i / rows * 2]]; };
	for (let i = 0; i < rows; i++) for (let k = 0; k < seg; k++) m.quad(mk, at(i, k), at(i, k + 1), at(i + 1, k + 1), at(i + 1, k));
}

// Budanmış kayın çiti, 2 m'lik parça (uçları komşusuna değer): dalgalı yüzlü koyu gövde, üstünde yüzeye yatık yaprak kümeleri
const LONG = 1.0, HIGH = 1.12, DEEP = 0.33;
export function hedge(v) {
	const r = mulberry32(v * 211 + 5), m = new Mesh();
	const wave = (x, y, s) => 0.035 * Math.sin(x * 5.1 + v * 2 + s) * Math.sin(y * 4.3 + v) * (1 - x * x) - 0.05; // uçlarda 0: parçalar birleşir
	const ring = [[-1, -0.15], [-1, 0.45], [-1, 0.95], [-0.72, 1.06], [0.72, 1.06], [1, 0.95], [1, 0.45], [1, -0.15]]; // kesit: z (yarı derinlik oranı), y
	const at = (x, k) => { const [z, y] = ring[k], q = wave(x, y, z); return V(x * LONG, y + (Math.abs(z) < 0.9 ? q * 0.6 : 0), z * (DEEP + q)); }, cols = [-1, -0.5, 0, 0.5, 1];
	for (let i = 0; i + 1 < cols.length; i++) for (let k = 0; k + 1 < ring.length; k++) {
		const p = [at(cols[i], k), at(cols[i + 1], k), at(cols[i + 1], k + 1), at(cols[i], k + 1)], n = p[1].clone().sub(p[0]).cross(p[3].clone().sub(p[0])).normalize(), mid = p[0].clone().add(p[2]).multiplyScalar(0.5);
		if (n.dot(V(0, mid.y - 0.5, mid.z * 3)) < 0) n.negate();
		m.quad('beechCore', ...[p[3], p[2], p[1], p[0]].map(q => [q, n, [q.x, q.y]]));
	}
	for (const s of [-1, 1]) for (let k = 1; k + 2 < ring.length; k++) { const n = V(s, 0, 0), f = [at(s, 0), at(s, k), at(s, k + 1)]; for (const q of s > 0 ? [f[0], f[2], f[1]] : f) m.vertex('beechCore', [q, n, [q.z, q.y]]); }
	const leaf = (p, n, size) => { // yüzeye yatık küme (yaprakları ortadan dışa saçılan çizim)
		const f = n.clone().add(V(r() - 0.5, r() - 0.5, r() - 0.5).multiplyScalar(0.7)).normalize(), a = across(f), b = new THREE.Vector3().crossVectors(f, a), turn = r() * 6.283, u = a.clone().multiplyScalar(Math.cos(turn)).addScaledVector(b, Math.sin(turn)).multiplyScalar(size / 2), w = b.clone().multiplyScalar(Math.cos(turn)).addScaledVector(a, -Math.sin(turn)).multiplyScalar(size / 2);
		const at4 = [[-1, -1], [1, -1], [1, 1], [-1, 1]].map(([x, y]) => { const q = p.clone().addScaledVector(u, x).addScaledVector(w, y); return [q, n.clone().multiplyScalar(0.8).add(V(0, 0.25, 0)).addScaledVector(q.clone().sub(p), 0.6).normalize(), [(x + 1) / 2, (y + 1) / 2]]; });
		m.quad('lfBeech', ...at4);
	};
	for (const s of [-1, 1]) for (let i = 0; i < 6; i++) for (let j = 0; j < 3; j++) leaf(V(-0.86 + (i + r() * 0.8) * 0.315, 0.12 + (j + r() * 0.7) * 0.34, s * (DEEP - 0.01 + r() * 0.05)), V(0, 0, s), 0.55 + r() * 0.22);
	for (let i = 0; i < 9; i++) leaf(V(-0.92 + (i + r() * 0.6) * 0.215, HIGH - 0.09 + r() * 0.06, (r() - 0.5) * 0.42), V(0, 1, 0), 0.5 + r() * 0.2);
	for (const s of [-1, 1]) for (let i = 0; i < 2; i++) leaf(V(s * (LONG - 0.02), 0.35 + i * 0.45, (r() - 0.5) * 0.2), V(s, 0, 0), 0.5);
	return m.group();
}
OWN.hedge = hedge;
