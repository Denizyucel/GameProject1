// Mezar taşları (editörünkiler küçük taşlardan örülmüş kutulardı): her biri tek parça yontulmuş taş. Yerleri, çeşit sayısı ve engel kutusu
// editördekiyle aynı (OWN.grave; build_buildings.mjs yazar). Önü +z, tabanı y = 0 (toprağa 0.3 m girer: yamaçta altı açılmasın).
//   0 sivri kemerli taş   1 halkalı (Kelt) haç   2 dikilitaş   3 sandık mezar   4 yuvarlak omuzlu, öne eğik taş
//   5 yonca uçlu haç      6 kırık sütun (yarım kalan ömür)      7 ortasından kırılmış taş, üst yarısı önünde yatıyor
// Yüzeyi "mezar" malzemesi (planet_materials.gd): sıva dokusunun yağmur izleri + yosun. UV: metre. İkinci UV: yazıtlı yüzlerde oyma
// çiziminin bir gözü içindeki yer (0..1; tools/textures/make_graves.mjs), öteki yüzlerde -1. Hangi yazıt: gölgelendirici mezarın yerinden seçer.
import {THREE, MATS, mulberry32} from './planet_assets.mjs';
import {OWN} from './facades.mjs';

const V = (x, y, z) => new THREE.Vector3(x, y, z), PI = Math.PI;
MATS.mezar = new THREE.MeshStandardMaterial({color: '#8b877c', roughness: 0.95});
const SMOOTH = Math.cos(0.7); // komşu yüzlerin arası bundan (~40°) darsa kenar yumuşak gölgelenir
const DEEP = -0.3;

class Stone {
	constructor() { this.p = []; this.n = []; this.uv = []; this.uv1 = []; this.at = new THREE.Matrix4(); }
	with(m, f) { const old = this.at.clone(); this.at.multiply(m); f(); this.at = old; return this; }
	put(p, n, uv, uv1 = [-1, -1]) { const q = p.clone().applyMatrix4(this.at), k = n.clone().transformDirection(this.at); this.p.push(q.x, q.y, q.z); this.n.push(k.x, k.y, k.z); this.uv.push(...uv); this.uv1.push(...uv1); }
	// Düz yüzün metre cinsinden UV'si: u yatay, v aşağı
	static flat(p, n) {
		if (Math.abs(n.y) > 0.9) return [p.x, p.z];
		const t = V(n.z, 0, -n.x).normalize(), s = n.clone().cross(t);
		return [p.dot(t), -p.dot(s)];
	}
	// Halkaları birleştir: rings[i][k]; dışarısı, halka dolanırken sol eldeki yan olsun diye yön otomatik bulunur (flip ile ters)
	loft(rings, {flip = false, wrap = false, ends = [false, false]} = {}) {
		const N = rings.length, K = rings[0].length, face = [], quads = [];
		for (let i = 0; i + 1 < N; i++) for (let k = 0; k < K; k++) {
			const a = rings[i][k], b = rings[i][(k + 1) % K], c = rings[i + 1][(k + 1) % K], d = rings[i + 1][k];
			const n = c.clone().sub(a).cross(d.clone().sub(b)); // köşegenlerin çarpımı: dörtgenin ortalama yönü
			if (flip) n.negate();
			face[i * K + k] = n.lengthSq() > 1e-12 ? n.normalize() : null;
			quads.push([i, k, a, b, c, d]);
		}
		const corner = (i, k, own) => { // o köşeye değen, yönü yakın yüzlerin ortalaması
			const sum = own.clone();
			for (const [di, dk] of [[-1, -1], [-1, 0], [0, -1], [0, 0]]) { const f = i + di < 0 || i + di >= N - 1 ? null : face[(i + di) * K + (k + dk + K) % K]; if (f && f !== own && f.dot(own) > SMOOTH) sum.add(f); }
			return sum.normalize();
		};
		const around = [0]; for (let k = 0; k < K; k++) around.push(around[k] + rings[0][k].distanceTo(rings[0][(k + 1) % K]));
		const run = [0]; for (let i = 1; i < N; i++) run.push(run[i - 1] + rings[i][0].distanceTo(rings[i - 1][0]));
		for (const [i, k, a, b, c, d] of quads) {
			const n = face[i * K + k];
			if (!n) continue;
			const uv = (p, ii, kk) => wrap ? [run[ii], around[kk]] : Stone.flat(p, n); // wrap: eğri yan yüz: çevre boyunca ölç
			const A = [a, corner(i, k, n), uv(a, i, k)], B = [b, corner(i, (k + 1) % K, n), uv(b, i, k + 1)], C = [c, corner(i + 1, (k + 1) % K, n), uv(c, i + 1, k + 1)], D = [d, corner(i + 1, k, n), uv(d, i + 1, k)];
			for (const t of flip ? [[A, C, B], [A, D, C]] : [[A, B, C], [A, C, D]]) for (const q of t) this.put(...q);
		}
		if (ends[0]) this.cap(rings[0], face.find(Boolean), -1, rings);
		if (ends[1]) this.cap(rings[N - 1], null, 1, rings);
		return this;
	}
	cap(ring, _, side, rings) { // düz kapak: komşu halkadan uzağa bakar
		const mid = (r) => r.reduce((s, p) => s.add(p), V(0, 0, 0)).multiplyScalar(1 / r.length), other = side < 0 ? rings[1] : rings.at(-2);
		this.polygon(ring, mid(ring).sub(mid(other)));
	}
	// Çokgen yüz; towards: baktığı yan. text: [x0, y0, x1, y1, v0, v1]: yazıtın yerel x-y'deki yeri ve gözün hangi dilimi
	polygon(ring, towards, text = null) {
		let n = V(0, 0, 0); // Newell: çokgenin yönü
		ring.forEach((p, i) => { const q = ring[(i + 1) % ring.length]; n.add(V((p.y - q.y) * (p.z + q.z), (p.z - q.z) * (p.x + q.x), (p.x - q.x) * (p.y + q.y))); });
		n.normalize();
		if (n.dot(towards) < 0) n.negate();
		const t = Math.abs(n.y) > 0.9 ? V(1, 0, 0) : V(n.z, 0, -n.x).normalize(), s = n.clone().cross(t), flat = ring.map(p => new THREE.Vector2(p.dot(t), p.dot(s)));
		const turned = THREE.ShapeUtils.area(flat) < 0, order = turned ? [...ring].reverse() : ring;
		if (turned) flat.reverse();
		for (const f of THREE.ShapeUtils.triangulateShape(flat, [])) for (const q of f) {
			const p = order[q];
			this.put(p, n, Stone.flat(p, n), text ? [(p.x - text[0]) / (text[2] - text[0]), text[4] + (text[3] - p.y) / (text[3] - text[1]) * (text[5] - text[4])] : undefined);
		}
	}
	group() {
		const g = new THREE.BufferGeometry();
		for (const [k, a, s] of [['position', this.p, 3], ['normal', this.n, 3], ['uv', this.uv, 2], ['uv1', this.uv1, 2]]) g.setAttribute(k, new THREE.Float32BufferAttribute(a, s));
		return new THREE.Group().add(new THREE.Mesh(g, MATS.mezar));
	}
}

// --- düz çizgiler (x sağ, y yukarı; sol alttan başlar, saat yönünde döner: dışarısı solda)
const arc = (cx, cy, r, a, b, n) => Array.from({length: n + 1}, (_, i) => { const t = a + (b - a) * i / n; return [cx + r * Math.cos(t), cy + r * Math.sin(t)]; });
function inset(o, by) { // çizgiyi içeri al (köşelerde açıortay)
	const n = o.length;
	return o.map((p, i) => {
		const a = o[(i + n - 1) % n], b = o[(i + 1) % n], u = [p[0] - a[0], p[1] - a[1]], w = [b[0] - p[0], b[1] - p[1]], lu = Math.hypot(...u) || 1, lw = Math.hypot(...w) || 1;
		const n1 = [u[1] / lu, -u[0] / lu], n2 = [w[1] / lw, -w[0] / lw], m = [n1[0] + n2[0], n1[1] + n2[1]], l = Math.hypot(...m) || 1, f = by / Math.max(0.45, (m[0] * n1[0] + m[1] * n1[1]) / l);
		return [p[0] + m[0] / l * f, p[1] + m[1] / l * f];
	});
}
const ring = (o, z) => o.map(([x, y]) => V(x, y, z));

// Dik taş levha: kenarı pahlı; frame > 0: önünde kabartma çerçeve, içi çukur ve yazıtlı
function slab(s, o, T, {bevel = 0.014, frame = 0, deep = 0.018, text = null, back = true} = {}) {
	const h = T / 2, small = inset(o, bevel);
	s.loft([ring(small, -h), ring(o, -h + bevel), ring(o, h - bevel), ring(small, h)], {wrap: true, flip: true});
	if (back) s.polygon(ring(small, -h), V(0, 0, -1));
	if (!frame) { s.polygon(ring(small, h), V(0, 0, 1), text); return; }
	const a = inset(o, bevel + frame), b = inset(o, bevel + frame + deep * 0.8);
	s.loft([ring(small, h), ring(a, h), ring(b, h - deep)], {flip: true});
	s.polygon(ring(b, h - deep), V(0, 0, 1), text);
}
// Dikdörtgen kesitli taş: [yarı en, yarı derinlik, y] sıraları aşağıdan yukarı
const rect = ([x, z, y]) => [V(-x, y, z), V(x, y, z), V(x, y, -z), V(-x, y, -z)];
const post = (s, rows, top = true) => s.loft(rows.map(rect), {ends: [false, top]});
const step = (x, z, y0, y1, c = 0.018) => [[x, z, y0], [x, z, y1 - c], [x - c, z - c, y1]];
// Yuvarlak kesitli taş: [yarıçap, y]; fluted: yivli gövde; jag: kırık tepe
function round(s, rows, seg = 12, fluted = 0, jag = null) {
	s.loft(rows.map(([r, y], i) => Array.from({length: seg}, (_, k) => { const a = -k / seg * 2 * PI, q = r * (fluted && k % 2 ? 1 - fluted : 1); return V(Math.cos(a) * q, y + (jag && i === rows.length - 1 ? jag(k) : 0), Math.sin(a) * q); })), {ends: [false, true]});
}
const panel = (s, w, h, y, z, text) => s.polygon([V(-w, y, z), V(-w, y + h, z), V(w, y + h, z), V(w, y, z)], V(0, 0, 1), text);
function frameOn(s, o, w, z0, z1) { const i = inset(o, w); s.loft([ring(o, z0), ring(o, z1), ring(i, z1), ring(i, z0)], {flip: true}); } // yüzeyde kabartma çerçeve

const pointed = (w, h, k = 1.7) => { const a = w / 2, r = a * k, rise = Math.sqrt(r * r - (r - a) ** 2), y = h - rise, t = Math.acos((r - a) / r); return [[-a, DEEP], [-a, y], ...arc(-a + r, y, r, PI, PI - t, 6).slice(1), ...arc(a - r, y, r, t, 0, 6).slice(1), [a, DEEP]]; };
const shouldered = (w, h) => { const a = w / 2, q = 0.075, r = a - q, y = h - r * 0.9; return [[-a, DEEP], [-a, y - q], ...arc(-a + q * 0.55, y - q, q * 0.55, PI, PI / 2, 3).slice(1), [-r, y - q * 0.45], ...arc(0, y, r, PI, 0, 12).map(([x, yy]) => [x, y + (yy - y) * 0.9]), [r, y - q * 0.45], ...arc(a - q * 0.55, y - q, q * 0.55, PI / 2, 0, 3), [a, DEEP]]; };
// Haç: gövde yarı eni a, kollar L uzunlukta; end(kolun ucu): çizgiyi verir (yerelde yukarı bakan kol)
function cross(a, foot, arms, up, end) {
	const turn = (pts, q) => pts.map(([x, y]) => q === 0 ? [x, y] : q === 1 ? [y, -x] : [-y, x]);
	return [[-a * 1.25, foot], ...turn(end(a, arms), 2), ...turn(end(a, up), 0), ...turn(end(a, arms), 1), [a * 1.25, foot]];
}
const flared = (a, L) => [[-a, a], [-a * 1.55, L], [a * 1.55, L], [a, a]];
const budded = (a, L) => { const r = a * 0.95, c = L - r * 1.25; return [[-a, a], [-a, c - r], ...arc(-a * 1.05, c, r, -PI / 2 - 0.1, -PI / 2 - 2.6, 4), ...arc(0, c + r * 0.75, r * 1.1, PI - 0.35, 0.35, 5), ...arc(a * 1.05, c, r, -PI / 2 + 2.6, -PI / 2 + 0.1, 4), [a, c - r], [a, a]]; };
const tilt = (x, z, y = 0) => new THREE.Matrix4().makeRotationFromEuler(new THREE.Euler(x, y, z));
const move = (x, y, z) => new THREE.Matrix4().makeTranslation(x, y, z);

const WRITING = [0.44, 0.93]; // gözün yalnızca yazılı dilimi
const SHAPES = [
	(s) => { // sivri kemerli taş, basamağı üstünde
		post(s, step(0.41, 0.24, DEEP, 0.1));
		post(s, step(0.35, 0.15, 0.1, 0.2));
		s.with(move(0, 0.1, 0), () => slab(s, pointed(0.62, 1.14), 0.15, {frame: 0.045, deep: 0.022, text: [-0.29, 0.06, 0.29, 0.98, 0, 0.98]}));
	},
	(s) => { // halkalı haç
		post(s, step(0.42, 0.34, DEEP, 0.13)); post(s, step(0.33, 0.26, 0.13, 0.25));
		post(s, [[0.25, 0.19, 0.25], [0.2, 0.145, 0.56], [0.215, 0.16, 0.58], [0.215, 0.16, 0.62], [0.16, 0.11, 0.66]]);
		s.with(new THREE.Matrix4().makeRotationX(-Math.atan2(0.045, 0.31)), () => panel(s, 0.19, 0.22, 0.3, 0.2335, [-0.19, 0.3, 0.19, 0.52, 0.45, 0.8]));
		s.with(move(0, 1.32, 0), () => {
			slab(s, cross(0.085, -0.7, 0.31, 0.36, flared), 0.14, {frame: 0.018, deep: 0.012, bevel: 0.01});
			const seg = 20, at = (r, z) => Array.from({length: seg}, (_, k) => V(Math.cos(-k / seg * 2 * PI) * r, Math.sin(-k / seg * 2 * PI) * r, z)), r0 = 0.185, r1 = 0.255, z = 0.05;
			s.loft([at(r1, -z), at(r1, z), at(r0, z), at(r0, -z), at(r1, -z)], {flip: true});
			s.with(new THREE.Matrix4().makeRotationX(PI / 2), () => round(s, [[0.066, 0.05], [0.062, 0.085], [0.04, 0.105]], 10));
		});
	},
	(s) => { // dikilitaş
		post(s, step(0.42, 0.42, DEEP, 0.16)); post(s, step(0.34, 0.34, 0.16, 0.27));
		post(s, [[0.27, 0.27, 0.27], [0.27, 0.27, 0.74], [0.32, 0.32, 0.79], [0.32, 0.32, 0.84], [0.25, 0.25, 0.89], [0.22, 0.22, 0.9], [0.15, 0.15, 2.18], [0, 0, 2.42]], false);
		frameOn(s, [[-0.23, 0.31], [-0.23, 0.7], [0.23, 0.7], [0.23, 0.31]], 0.03, 0.27, 0.285);
		panel(s, 0.2, 0.33, 0.34, 0.274, [-0.2, 0.34, 0.2, 0.67, ...WRITING]);
		s.with(new THREE.Matrix4().makeRotationX(-0.0547).premultiply(move(0, 1.5, 0.19)), () => s.with(new THREE.Matrix4().makeRotationX(PI / 2), () => round(s, [[0.1, 0], [0.105, 0.02], [0.06, 0.03], [0.055, 0.012]], 12))); // çelenk
	},
	(s) => { // sandık mezar: kapağında kabartma haç
		post(s, step(0.5, 0.96, DEEP, 0.1)); post(s, [[0.38, 0.82, 0.1], [0.38, 0.82, 0.62]], false);
		for (const x of [-1, 1]) for (const z of [-1, 1]) s.with(move(x * 0.39, 0.1, z * 0.83), () => round(s, [[0.075, 0], [0.075, 0.05], [0.05, 0.08], [0.05, 0.42], [0.075, 0.46], [0.075, 0.52]], 8));
		for (const q of [-1, 1]) for (let i = -1; i <= 1; i++) s.with(move(q * 0.38, 0.13, i * 0.5).multiply(new THREE.Matrix4().makeRotationY(q * PI / 2)), () => { const o = pointed(0.4, 0.46, 1.6).map(([x, y]) => [x, Math.max(y, 0)]); frameOn(s, o, 0.04, 0, 0.035); });
		frameOn(s, [[-0.31, 0.13], [-0.31, 0.6], [0.31, 0.6], [0.31, 0.13]], 0.035, 0.82, 0.85);
		panel(s, 0.275, 0.4, 0.165, 0.825, [-0.275, 0.165, 0.275, 0.565, ...WRITING]);
		post(s, [[0.4, 0.84, 0.6], [0.5, 0.94, 0.66], [0.5, 0.94, 0.72], [0.47, 0.91, 0.75], [0.3, 0.74, 0.8]]);
		s.with(move(0, 0.8, -0.28).multiply(new THREE.Matrix4().makeRotationX(-PI / 2)), () => slab(s, cross(0.045, -0.9, 0.2, 0.3, flared), 0.07, {back: false, bevel: 0.012}));
	},
	(s) => s.with(tilt(0.13, -0.05), () => slab(s, shouldered(0.68, 1.0), 0.12, {frame: 0.035, deep: 0.014, text: [-0.33, 0.0, 0.33, 0.96, 0, 1]})), // öne devrilmeye başlamış
	(s) => { // yonca uçlu haç
		post(s, step(0.4, 0.33, DEEP, 0.15)); post(s, step(0.31, 0.24, 0.15, 0.3)); post(s, [[0.22, 0.16, 0.3], [0.2, 0.14, 0.44], [0.13, 0.08, 0.5]]);
		panel(s, 0.17, 0.115, 0.162, 0.2455, [-0.17, 0.162, 0.17, 0.277, 0.46, 0.64]);
		s.with(move(0, 1.16, 0), () => slab(s, cross(0.062, -0.68, 0.3, 0.38, budded), 0.12, {frame: 0.016, deep: 0.01, bevel: 0.01}));
	},
	(s, r) => { // kırık sütun
		post(s, step(0.4, 0.4, DEEP, 0.12)); post(s, [[0.31, 0.31, 0.12], [0.31, 0.31, 0.56], [0.36, 0.36, 0.61], [0.36, 0.36, 0.66], [0.3, 0.3, 0.69]]);
		frameOn(s, [[-0.27, 0.16], [-0.27, 0.53], [0.27, 0.53], [0.27, 0.16]], 0.03, 0.31, 0.327);
		panel(s, 0.24, 0.31, 0.19, 0.314, [-0.24, 0.19, 0.24, 0.5, ...WRITING]);
		const jag = Array.from({length: 24}, (_, k) => Math.sin(k / 24 * 2 * PI + 0.6) * 0.17 + (r() - 0.5) * 0.09);
		round(s, [[0.27, 0.69], [0.28, 0.73], [0.25, 0.78], [0.225, 0.8]], 16);
		round(s, [[0.215, 0.79], [0.205, 1.1], [0.195, 1.42]], 24, 0.1, (k) => jag[k]);
	},
	(s) => { // kırık taş: dibi ayakta, üstü önüne düşmüş
		const w = 0.66, o = shouldered(w, 1.06), a = w / 2, T = 0.12, crack = [[-a, 0.5], [-0.2, 0.42], [-0.08, 0.49], [0.03, 0.38], [0.17, 0.4], [a, 0.29]], text = [-0.32, 0.03, 0.32, 0.99, 0, 1];
		post(s, step(0.42, 0.2, DEEP, 0.08));
		s.with(tilt(-0.07, 0.03), () => slab(s, [[-a, DEEP], ...crack, [a, DEEP]], T, {bevel: 0.008, text}));
		s.with(move(0.05, 0.05, 0.68).multiply(tilt(-1.17, 0, 0.16)).multiply(move(0, -0.42, 0)), () => slab(s, [...o.slice(1, -1).filter(([, y]) => y > 0.52), ...[...crack].reverse()], T, {bevel: 0.008, text}));
	},
];

export function grave(v) {
	const r = mulberry32(v * 613 + 29), s = new Stone(), lean = [[0.05, -0.03], [-0.03, 0.045], [0.012, 0.02], [0, 0.012], [-0.05, 0.05], [0.04, -0.06], [-0.02, -0.025], [0, 0]][v];
	return s.with(tilt(...lean), () => SHAPES[v](s, r)).group();
}
OWN.grave = grave;
