// Ağaçlar (editörün boru gövdeli, birkaç yaprak kareli ağaçlarının yerine): meşe, akçaağaç, huş, çıplak ağaç, porsuk; bir de orman
// tabanı: devrik gövde, kütük, fidan, eğreltiotu (yerleri forest.mjs). build_decor.mjs yazar, tür ve çeşit sayıları editördekiyle aynı.
//   tree(tür, çeşit)       yakındaki hali: köklü, kıvrımlı gövde, iki kat dal, uçlarında sürgün kartları (~3-4 bin üçgen)
//   tree(tür, çeşit, 1)    uzaktaki hali: aynı iskeletin sade gövdesi, daha az ama daha büyük sürgün (~400 üçgen)
//   tree(tür, çeşit, 2)    ufuktaki hali (60 m'den uzak parçalar): gövde ve birkaç büyük sürgün (~110 üçgen)
// Hepsi aynı rastgele sayılardan çıkar: uzaklaşınca ağacın biçimi değişmez. Sürgün: bir dal ucunun yapraklarıyla çizimi
// (tools/textures/make_leaves.mjs, dl*); sapı kartın altından girer, yani kart gerçekten dalın ucundan uzar.
// İkinci UV (UV2): x: sürgün tacın neresinde (0 içi: koyu, 1 dış yüzü), y: sürgünün rastgele sayısı (ton, rüzgâr).
import {THREE, MATS, mulberry32} from './planet_assets.mjs';

const V = (x, y, z) => new THREE.Vector3(x, y, z), UP = V(0, 1, 0);
for (const [name, color] of Object.entries({dlOak: '#9a6428', dlOak2: '#7f6a2c', dlMaple: '#a03a1e', dlBirch: '#b8932f', dlYew: '#2b3a22', dlBare: '#4a3a2e', dlFern: '#75602a', dlBush: '#66492a', dlBeech: '#7a4d2c'}))
	MATS[name] = new THREE.MeshStandardMaterial({color, alphaTest: 0.45, side: THREE.DoubleSide, roughness: 0.85});
// Kabuğun UV'si: [yatay, dikey] kaç UV = dokunun bir tekrarı / 1 m (planet_materials.gd MAP: bark 2.2 m'lik birim, 1 x 2 m doku; huş 1 x 2 m)
const BARK = {bark: [1 / 2.2, 1 / 2.2], birch: [1, 0.5]};

// --- türler (m). h: boy, bole: ilk dalın yüksekliği (boyun oranı), rad: gövdenin yarıçapı, n: ana dal sayısı, reach: tacın yarıçapı,
// shape(t): dalın boyu (t: 0 ilk dal, 1 tepe), tilt: dalın düşeyle açısı [altta, tepede], rise: uca doğru kalkma (+) / sarkma (-),
// wander: kıvrım, twigs: ana daldaki yan dal sayısı, sprays: yan daldaki sürgün sayısı, size: sürgünün boyu, flat: kartlar yere ne kadar paralel
const KINDS = {
	oak: {h: [7.4, 9.2], bole: 0.27, rad: [0.31, 0.41], n: [9, 11], reach: [4.0, 4.9], shape: t => Math.sqrt(Math.max(0, 1 - Math.pow(Math.abs(t - 0.22) / 0.86, 2.4))), tilt: [1.35, 0.45], rise: 0.35, wander: 0.3,
		twigs: [5, 6], sprays: [4, 6], size: [1.15, 1.6], flat: 0.55, roots: 5, bark: 'bark', leaves: ['dlOak', 'dlOak', 'dlOak2'], bare: 0.06},
	maple: {h: [7.8, 9.6], bole: 0.26, rad: [0.23, 0.29], n: [11, 13], reach: [3.1, 3.8], shape: t => Math.pow(Math.sin(Math.PI * Math.min(1, 0.2 + t * 0.78)), 0.7), tilt: [1.05, 0.3], rise: 0.45, wander: 0.18,
		twigs: [5, 6], sprays: [4, 5], size: [1.05, 1.45], flat: 0.6, roots: 4, bark: 'bark', leaves: ['dlMaple', 'dlMaple', 'dlMaple', 'dlOak'], bare: 0.04},
	birch: {h: [9.8, 12.2], bole: 0.3, rad: [0.15, 0.2], n: [15, 19], reach: [1.7, 2.2], shape: t => Math.pow(Math.sin(Math.PI * Math.min(1, 0.24 + t * 0.72)), 0.8), tilt: [0.95, 0.35], rise: -0.5, wander: 0.14,
		twigs: [3, 4], sprays: [3, 4], size: [0.85, 1.25], flat: 0.1, hang: 0.75, roots: 0, bark: 'birch', leaves: ['dlBirch'], bare: 0.1},
	bare: {h: [5.6, 8.2], bole: 0.3, rad: [0.22, 0.31], n: [7, 9], reach: [2.9, 3.8], shape: t => 1 - 0.45 * t, tilt: [1.3, 0.4], rise: 0.4, wander: 0.62,
		twigs: [4, 6], sprays: [2, 3], size: [1.3, 1.9], flat: 0.2, roots: 5, bark: 'bark', leaves: ['dlBare'], bare: 0, broken: 0.22},
	yew: {h: [5.2, 7.6], bole: 0.1, rad: [0.26, 0.34], n: [30, 34], reach: [1.7, 2.2], shape: t => Math.pow(1 - t, 0.75) * 0.94 + 0.12, tilt: [1.5, 0.5], rise: -0.12, wander: 0.12,
		twigs: [0, 0], sprays: [7, 8], size: [0.95, 1.35], flat: 0.75, hang: 0.25, roots: 4, bark: 'bark', leaves: ['dlYew'], bare: 0, core: true},
	fidan: {h: [2.4, 3.6], bole: 0.3, rad: [0.045, 0.065], n: [6, 8], reach: [0.8, 1.1], shape: t => 1 - 0.6 * t, tilt: [1.0, 0.4], rise: 0.3, wander: 0.2,
		twigs: [0, 0], sprays: [3, 4], size: [0.6, 0.95], flat: 0.5, roots: 0, bark: 'bark', leaves: ['dlOak', 'dlMaple', 'dlBirch', 'dlBare'], bare: 0, oneLeaf: true},
};
export const FOREST_KINDS = {devrik: 4, kutuk: 4, fidan: 6, egrelti: 4}; // orman tabanı: tür → çeşit sayısı

// Malzeme başına üçgen toplayıcı
class Mesh {
	constructor() { this.parts = new Map(); }
	part(mk) { if (!this.parts.has(mk)) this.parts.set(mk, {p: [], n: [], uv: [], uv1: []}); return this.parts.get(mk); }
	quad(mk, a, b, c, d) { for (const q of [a, b, c, a, c, d]) this.vertex(mk, q); }
	vertex(mk, [p, n, uv, uv1]) { const o = this.part(mk); o.p.push(p.x, p.y, p.z); o.n.push(n.x, n.y, n.z); o.uv.push(...uv); o.uv1.push(...(uv1 ?? [1, 0])); }
	group() {
		const grp = new THREE.Group();
		for (const [mk, o] of this.parts) {
			const g = new THREE.BufferGeometry();
			g.setAttribute('position', new THREE.Float32BufferAttribute(o.p, 3));
			g.setAttribute('normal', new THREE.Float32BufferAttribute(o.n, 3));
			g.setAttribute('uv', new THREE.Float32BufferAttribute(o.uv, 2));
			g.setAttribute('uv1', new THREE.Float32BufferAttribute(o.uv1, 2));
			grp.add(new THREE.Mesh(g, MATS[mk]));
		}
		return grp;
	}
}

const between = (r, [a, b]) => a + r() * (b - a), whole = (r, [a, b]) => a + Math.floor(r() * (b - a + 1));
const across = (d) => new THREE.Vector3().crossVectors(d, Math.abs(d.y) < 0.95 ? UP : V(1, 0, 0)).normalize();

// Kıvrılarak ilerleyen dal: noktalar; rise > 0 uca doğru yukarı kalkar, < 0 sarkar
function grow(r, from, dir, length, steps, wander, rise) {
	const pts = [from.clone()], d = dir.clone().normalize(), sway = V(r() - 0.5, (r() - 0.5) * 0.5, r() - 0.5).multiplyScalar(wander);
	for (let i = 1; i <= steps; i++) {
		sway.add(V(r() - 0.5, (r() - 0.5) * 0.5, r() - 0.5).multiplyScalar(wander * 1.6)).multiplyScalar(0.72); // yavaş yön değiştirir: kırık değil kıvrım
		d.add(sway.clone().multiplyScalar(3 / steps)).add(V(0, rise * 2 * (i / steps) / steps, 0)).normalize();
		pts.push(pts[i - 1].clone().addScaledVector(d, length / steps));
	}
	return pts;
}
function along(pts, t) { // dalın t'sindeki nokta ve yön
	const f = Math.min(Math.max(t, 0), 0.9999) * (pts.length - 1), i = Math.floor(f), dir = pts[i + 1].clone().sub(pts[i]).normalize();
	return [pts[i].clone().lerp(pts[i + 1], f - i), dir];
}
const thin = (pts, n) => Array.from({length: n + 1}, (_, i) => along(pts, i / n)[0]); // daha az noktalı kopya

// Noktalar boyunca incelen gövde. radius(t, açı, y): yarıçap; closed: ucu kapalı (kırık dal)
function tube(m, mk, pts, radius, seg, jagged = null) {
	const n = pts.length - 1, rings = [], [su, sv] = BARK[mk], girth = 2 * Math.PI * radius(0.3, 0, 1), rep = Math.max(1, Math.round(girth));
	let side = across(pts[1].clone().sub(pts[0]).normalize()), length = 0;
	for (let i = 0; i <= n; i++) {
		const d = pts[Math.min(n, i + 1)].clone().sub(pts[Math.max(0, i - 1)]).normalize();
		side = side.addScaledVector(d, -side.dot(d)).normalize(); // dönmeden taşınan çerçeve: kabuk burulmasın
		const other = new THREE.Vector3().crossVectors(d, side), ring = [];
		if (i) length += pts[i].distanceTo(pts[i - 1]);
		for (let k = 0; k <= seg; k++) {
			const a = k / seg * Math.PI * 2, out = side.clone().multiplyScalar(Math.cos(a)).addScaledVector(other, Math.sin(a));
			const p = pts[i].clone().addScaledVector(out, radius(i / n, a % (Math.PI * 2 - 1e-6), pts[i].y));
			if (jagged && i === n) p.addScaledVector(d, jagged(k % seg));
			ring.push([p, out, [k / seg * rep * su, length * sv]]);
		}
		rings.push(ring);
	}
	for (let i = 0; i <= n; i++) for (let k = 0; k <= seg; k++) { // yüzün gerçek yönü: komşu noktalardan (kök kabartıları da ışık alsın)
		const du = rings[i][(k + 1) % seg][0].clone().sub(rings[i][(k + seg - 1) % seg][0]), dv = rings[Math.min(n, i + 1)][k][0].clone().sub(rings[Math.max(0, i - 1)][k][0]);
		const nn = du.cross(dv).normalize();
		rings[i][k].real = nn.lengthSq() > 0.5 ? (nn.dot(rings[i][k][1]) < 0 ? nn.negate() : nn) : rings[i][k][1];
	}
	const at = (i, k) => [rings[i][k][0], rings[i][k].real, rings[i][k][2]];
	for (let i = 0; i < n; i++) for (let k = 0; k < seg; k++) m.quad(mk, at(i, k), at(i, k + 1), at(i + 1, k + 1), at(i + 1, k));
	return rings;
}

// Bir ağacın iskeleti: gövde, dallar, sürgünlerin yeri. Bütün rastgele sayılar burada: yakın ve uzak hal aynı ağaç olsun
function skeleton(kind, variant) {
	const o = KINDS[kind], r = mulberry32(kind.length * 7919 + kind.charCodeAt(1) * 131 + variant * 977 + 5);
	const h = between(r, o.h), rad = between(r, o.rad), reach = between(r, o.reach), limbs = [], sprays = [];
	const lean = V((r() - 0.5) * 0.22, 1, (r() - 0.5) * 0.22);
	const trunk = grow(r, V(0, -0.35, 0), lean, h * 0.97, 12, o.wander * (kind === 'bare' ? 0.6 : 0.42), 0.12);
	const n = whole(r, o.n), az0 = r() * 6.283, broken = kind === 'bare' && r() < 0.4; // tepesi kırık kuru ağaç
	const leaf = o.oneLeaf ? o.leaves[variant % o.leaves.length] : null;
	const spray = (p, d, scale = 1) => {
		if (r() < o.bare) { sprays.push({p, d, s: between(r, o.size) * scale, mk: 'dlBare', roll: r() - 0.5, id: r(), droop: r()}); return; }
		sprays.push({p, d, s: between(r, o.size) * scale, mk: leaf ?? o.leaves[Math.floor(r() * o.leaves.length)], roll: r() - 0.5, id: r(), droop: r()});
	};
	const thick = (t) => rad * Math.pow(1 - t * 0.93, 0.85); // gövdenin kalınlığı
	for (let i = 0; i < n; i++) {
		const t = (i + 0.25 + r() * 0.5) / n, up = o.bole + (0.97 - o.bole) * Math.pow(t, 0.9), [p, d] = along(trunk, up);
		if (broken && up > 0.8) continue;
		const az = az0 + i * 2.39996 + (r() - 0.5) * 0.7, tilt = o.tilt[0] + (o.tilt[1] - o.tilt[0]) * t + (r() - 0.5) * 0.25;
		const dir = V(Math.cos(az) * Math.sin(tilt), Math.cos(tilt), Math.sin(az) * Math.sin(tilt)).addScaledVector(d, 0.15).normalize();
		const len = reach * o.shape(t) * (0.82 + r() * 0.36), snapped = o.broken && r() < o.broken, r0 = Math.min(thick(up) * 0.72, 0.03 + len * 0.036);
		const pts = grow(r, p, dir, snapped ? len * 0.4 : len, 6, o.wander, o.rise);
		limbs.push({pts, r0, r1: snapped ? r0 * 0.6 : 0.012, level: 1, snapped});
		if (snapped) continue;
		const twigs = whole(r, o.twigs), az1 = r() < 0.5 ? 1 : -1;
		for (let j = 0; j < twigs; j++) {
			const s = 0.28 + 0.66 * (j + r() * 0.6) / twigs, [q, e] = along(pts, s), side = across(e).multiplyScalar((j % 2 ? 1 : -1) * az1), over = new THREE.Vector3().crossVectors(e, side);
			const open = 0.75 + r() * 0.5, turn = (r() - 0.5) * 1.6;
			const way = e.clone().multiplyScalar(Math.cos(open)).addScaledVector(side, Math.sin(open) * Math.cos(turn)).addScaledVector(over, Math.sin(open) * Math.sin(turn)).normalize();
			const l2 = Math.max(0.5, len * (0.62 - 0.4 * s)) * (0.8 + r() * 0.4), sub = grow(r, q, way, l2, 3, o.wander * 1.2, o.rise * 0.8);
			limbs.push({pts: sub, r0: Math.max(0.014, r0 * (1 - s * 0.75) * 0.6), r1: 0.008, level: 2});
			const k = whole(r, o.sprays);
			for (let q2 = 0; q2 < k; q2++) {
				const s2 = 0.25 + 0.75 * (q2 + 0.6) / k, [a, b] = along(sub, s2);
				spray(a, turned(r, b, q2 === k - 1 ? 0.3 : 0.95, o));
			}
		}
		const k = twigs ? 2 : whole(r, o.sprays);
		for (let q2 = 0; q2 < k; q2++) { const s2 = twigs ? 0.8 + 0.2 * q2 : 0.18 + 0.82 * (q2 + 0.7) / k, [a, b] = along(pts, s2); spray(a, turned(r, b, q2 === k - 1 ? 0.2 : 0.8, o)); }
	}
	if (!broken) for (let q = 0; q < 4; q++) { const [a, b] = along(trunk, 0.86 + q * 0.045); spray(a, turned(r, b, q === 3 ? 0.15 : 0.9, o)); }
	const roots = [];
	for (let i = 0; i < o.roots; i++) roots.push({az: az0 + (i + (r() - 0.5) * 0.5) * 6.283 / o.roots, len: rad * (2.2 + r() * 1.4), w: 0.5 + r() * 0.5, bend: (r() - 0.5) * 0.9});
	return {o, h, rad, reach, trunk, thick, limbs, sprays, roots, broken, core: o.core, jag: Array.from({length: 16}, () => r())};
}
function turned(r, d, amount, o) { // dalın yönünden biraz sapmış sürgün; hang: aşağı sarkar
	const v = V(r() - 0.5, r() - 0.5, r() - 0.5).multiplyScalar(2 * amount).add(d);
	if (o.hang) v.add(V(0, -o.hang * (0.6 + r() * 0.8), 0));
	return v.normalize();
}

// far: 0 yakın, 1 uzak, 2 ufuk: sürgünlerin ne kadarı kalır, kalanlar kaç kat büyür (kapladıkları alan aynı kalsın)
const KEEP = [1, 0.4, 0.13], GROW = [1, 1.62, 2.7];
// Sürgün kartı: dalın ucundan d yönünde uzar, ortasından aşağı bükülür. Işık için yönü tacın dışına bakar (yumuşak hacim)
function card(m, S, c, e, flat, far) {
	const {p, d, s, roll, id, droop} = S, size = s * GROW[far], level = across(d);
	const lift = new THREE.Vector3().crossVectors(level, d).normalize(), a = roll * Math.PI * (1.25 - flat);
	const side = level.clone().multiplyScalar(Math.cos(a)).addScaledVector(lift, Math.sin(a)), face = new THREE.Vector3().crossVectors(side, d).normalize();
	const rows = far ? [0, 1] : [0, 0.5, 1], bend = 0.1 + droop * 0.22, half = size * 0.5;
	const mid = p.clone().addScaledVector(d, size * 0.55), rel = V((mid.x - c.x) / e.x, (mid.y - c.y) / e.y, (mid.z - c.z) / e.z), depth = Math.min(1, rel.length());
	const line = rows.map(t => {
		const q = p.clone().addScaledVector(d, size * t * 0.98).add(V(0, -bend * size * t * t, 0));
		return [-1, 1].map(w => {
			const x = q.clone().addScaledVector(side, w * half), n = V(x.x - c.x, (x.y - c.y) * 0.9 + e.y * 0.35, x.z - c.z).normalize().addScaledVector(face, face.y < 0 ? -0.35 : 0.35).normalize();
			return [x, n, [w < 0 ? 0 : 1, 1 - t], [depth, id]];
		});
	});
	for (let i = 0; i + 1 < line.length; i++) m.quad(S.mk, line[i][0], line[i][1], line[i + 1][1], line[i + 1][0]);
}

export function tree(kind, variant, far = 0) {
	if (kind === 'devrik') return log(variant);
	if (kind === 'kutuk') return stump(variant);
	if (kind === 'egrelti') return fern(variant);
	const S = skeleton(kind, variant), {o, rad, trunk, thick} = S, m = new Mesh();
	// Gövde: dibi köklere doğru açılır (kök yönlerinde daha çok)
	const flare = (a, y) => { const low = Math.exp(-Math.max(0, y + 0.1) / 0.32); let w = 0.35; for (const q of S.roots) w = Math.max(w, Math.pow(Math.max(0, -Math.sin(a + q.az)), 5) * 1.5 * q.w); return 1 + low * w * (S.roots.length ? 1 : 0.6); };
	const bumps = (t, a) => 1 + 0.07 * Math.sin(a * 3 + t * 9) + 0.05 * Math.sin(a * 5 - t * 14);
	const jagged = S.broken ? (k) => S.jag[k % 16] * 0.55 : null;
	if (far) {
		const rows = far === 2 ? 2 : 4, pts = thin(trunk, rows), end = S.broken ? 0.8 : 1;
		tube(m, o.bark, pts.map((_, i) => along(trunk, i / rows * end)[0]), (t, a, y) => thick(t * end) * (1 + 0.45 * Math.exp(-Math.max(0, y + 0.1) / 0.3)), far === 2 ? 3 : 5);
	} else {
		const end = S.broken ? 0.8 : 1, marks = [0, 0.035, 0.06, 0.09, 0.14, 0.2, 0.28, 0.37, 0.46, 0.56, 0.66, 0.76, 0.87, 1]; // dipte sık halka: kök kıvrımı
		tube(m, o.bark, marks.map(t => along(trunk, t * end)[0]), (t, a, y) => { const i = marks.reduce((b, x, q) => Math.abs(q / 13 - t) < Math.abs(b / 13 - t) ? q : b, 0); return thick(marks[i] * end) * flare(a, y) * bumps(marks[i], a); }, kind === 'fidan' ? 5 : 12, jagged);
		for (const q of S.roots) { // yere dalan kökler
			const dir = V(Math.cos(q.az), 0, Math.sin(q.az)), pts = [0, 0.3, 0.6, 1].map(t => { const a = q.az + q.bend * t * t; return V(Math.cos(a), 0, Math.sin(a)).multiplyScalar(rad * 0.55 + q.len * t).add(V(0, 0.2 * (1 - t) * (1 - t) - 0.2 * t * t - 0.02, 0)); });
			tube(m, o.bark, pts, (t) => rad * 0.42 * q.w * (1 - t * 0.75) + 0.015, 6);
		}
	}
	for (const b of S.limbs) {
		if (kind === 'yew' && (far || b.pts[0].y > 2)) continue; // porsuğun dalları iğnelerin içinde görünmez
		if (far && (b.level === 2 || b.r0 < (far === 2 ? 0.085 : 0.045))) continue;
		const bark = kind === 'birch' && b.r0 < 0.05 ? 'bark' : o.bark; // huşun ince dalları koyu
		const pts = far ? thin(b.pts, far === 2 ? 1 : 2) : b.level === 1 ? b.pts : thin(b.pts, 2), collar = (t) => 1 + 0.5 * Math.pow(1 - t, 12); // gövdeye bağlandığı yerde kalın
		tube(m, bark, pts, (t) => (b.r1 + (b.r0 - b.r1) * Math.pow(1 - t, 0.8)) * (far ? 1.15 : collar(t)), far ? 3 : b.level === 1 ? 6 : 3, b.snapped && !far ? (k) => S.jag[k] * 0.22 : null);
	}
	// Taç: kartların merkezi ve yarıçapları
	const box = new THREE.Box3().setFromPoints(S.sprays.map(q => q.p.clone().addScaledVector(q.d, q.s * 0.7))), c = box.getCenter(V(0, 0, 0)), e = box.getSize(V(0, 0, 0)).multiplyScalar(0.5).addScalar(0.25);
	S.sprays.forEach((q, i) => { if (!far || i * 0.4142 % 1 < KEEP[far]) card(m, q, c, e, o.flat, far); });
	if (S.core) core(m, S, c, far);
	return m.group();
}

// Porsuğun içi: arkası görünmesin diye koyu, düzensiz bir koni
function core(m, S, c, far) {
	const seg = [9, 6, 5][far], rows = [6, 3, 2][far], y0 = S.h * 0.12, at = (i, k) => {
		const t = i / rows, a = (k % seg) / seg * 6.283, w = S.reach * 0.6 * (Math.pow(1 - t, 0.75)) * (0.82 + 0.3 * S.jag[(i * 5 + (k % seg) * 3) % 16]) * (i === 0 ? 0.55 : 1), [p] = along(S.trunk, 0.12 + t * 0.84);
		return [V(p.x + Math.cos(a) * w, y0 + (S.h * 0.95 - y0) * t, p.z + Math.sin(a) * w), V(Math.cos(a), 0.35, Math.sin(a)).normalize(), [k / seg * 4, t * 4]];
	};
	for (let i = 0; i < rows; i++) for (let k = 0; k < seg; k++) m.quad('yewCore', at(i, k), at(i + 1, k), at(i + 1, k + 1), at(i, k + 1));
}

// --- orman tabanı
function log(variant) { // devrik gövde: x boyunca yatar, bir ucu kökünden kopuk, birkaç kırık dal
	const r = mulberry32(4100 + variant * 31), m = new Mesh(), rad = 0.27 + r() * 0.13, len = 4 + r() * 1.6;
	const pts = grow(r, V(-len / 2, rad * 0.62, 0), V(1, 0, (r() - 0.5) * 0.1), len, 8, 0.1, 0).map(p => V(p.x, rad * 0.62 + (p.y - rad * 0.62) * 0.3, p.z)), jag = Array.from({length: 12}, () => r());
	const width = (t, a) => rad * (1 - t * 0.35) * (1 + 0.06 * Math.sin(a * 3 + t * 8)) * (1 + 0.5 * Math.exp(-t * 14) * (0.6 + 0.4 * Math.cos(a * 4)));
	const rings = tube(m, 'bark', pts, width, 10, (k) => jag[k] * 0.45);
	for (const [ring, s] of [[rings[0], -1], [rings[rings.length - 1], 1]]) cap(m, ring, s < 0 ? V(-1, 0, 0) : V(1, 0, 0), s * -0.12);
	for (let i = 0; i < 4; i++) { const [p, d] = along(pts, 0.3 + 0.17 * i), a = (r() - 0.5) * 2.4; tube(m, 'bark', grow(r, p, V(d.x * 0.5, Math.cos(a), Math.sin(a)), 0.4 + r() * 0.9, 3, 0.4, 0.1), (t) => 0.075 * (1 - t * 0.6), 5, (k) => jag[k] * 0.12); }
	return m.group();
}
function cap(m, ring, n, inner) { // kırık uç: ortası içeri göçük
	const c = ring.reduce((a, q) => a.add(q[0]), V(0, 0, 0)).multiplyScalar(1 / ring.length).addScaledVector(n, inner * Math.sign(inner) * -1);
	for (let k = 0; k + 1 < ring.length; k++) { const a = [ring[k][0], n, [k * 0.05, 0]], b = [ring[k + 1][0], n, [k * 0.05 + 0.05, 0]], mid = [c, n, [k * 0.05, 0.12]]; m.vertex('bark', a); m.vertex('bark', n.x + n.y > 0 ? b : mid); m.vertex('bark', n.x + n.y > 0 ? mid : b); }
}
function stump(variant) {
	const r = mulberry32(5200 + variant * 37), m = new Mesh(), rad = 0.3 + r() * 0.16, h = 0.45 + r() * 0.8, jag = Array.from({length: 12}, () => r()), az = r() * 6.283, roots = 5;
	const pts = [-0.3, -0.05, 0.1, 0.25, h * 0.6, h].map(y => V(y * 0.06, y, 0));
	const rings = tube(m, 'bark', pts, (t, a, y) => rad * (1 + Math.exp(-Math.max(0, y + 0.1) / 0.25) * (0.35 + Math.pow(Math.max(0, Math.cos((a + az) * roots / 2)), 2) * 0.7)) * (1 + 0.06 * Math.sin(a * 3 + variant)), 12, (k) => jag[k] * (variant % 2 ? 0.5 : 0.12));
	cap(m, rings[rings.length - 1], V(0, 1, 0), 0.1);
	for (let i = 0; i < roots; i++) { const a = az + i * 6.283 / roots, pt = [0, 0.35, 0.7, 1].map(t => V(Math.cos(a + t * 0.4), 0, Math.sin(a + t * 0.4)).multiplyScalar(rad * 0.6 + t * rad * 2.4).add(V(0, 0.18 * (1 - t) - 0.2 * t * t, 0))); tube(m, 'bark', pt, (t) => rad * 0.36 * (1 - t * 0.8) + 0.015, 5); }
	return m.group();
}
function fern(variant) { // eğreltiotu: ortadan dışa kavislenen 7-10 yaprak
	const r = mulberry32(6300 + variant * 41), m = new Mesh(), n = 7 + Math.floor(r() * 4), az = r() * 6.283;
	for (let i = 0; i < n; i++) {
		const a = az + i * 6.283 / n + (r() - 0.5) * 0.5, L = 0.65 + r() * 0.45, out = V(Math.cos(a), 0, Math.sin(a)), side = V(-Math.sin(a), 0, Math.cos(a)), w = L * 0.4, steep = 0.75 + r() * 0.5, id = r();
		const line = [0, 0.33, 0.66, 1].map(t => { const q = out.clone().multiplyScalar(L * (0.25 * t + 0.55 * t * t)).add(V(0, L * steep * (t - 0.62 * t * t), 0)); return [-1, 1].map(s => [q.clone().addScaledVector(side, s * w), V(out.x * 0.3 + side.x * s * 0.3, 1, out.z * 0.3 + side.z * s * 0.3).normalize(), [s < 0 ? 0 : 1, 1 - t], [0.4 + 0.6 * t, id]]); });
		for (let q = 0; q < 3; q++) m.quad('dlFern', line[q][0], line[q][1], line[q + 1][1], line[q + 1][0]);
	}
	return m.group();
}

export {Mesh, V, between, whole, across, grow, along, thin, tube, card, KEEP}; // çalılar da bunlarla kurulur (bushes.mjs)
