// Yapıların ayrıntıları: editörün üreticisi (planet_assets.mjs) evlerin kütlesini kurar; pencere, kapı, köşe taşı, ahşap karkas ve
// saçak burada çizilir. Üretici yalnızca kancaları (HOOKS) çağırır; ölçüler, yerler ve ayak izi değişmez (yerleşim ve engeller aynı).
// build_buildings.mjs, detailed(tür, çeşit) ile modeli buradan alır. Neler farklı:
//   - doku koordinatı (metricUV): her üçgen kendi düzleminde, metre olarak. Editörünki köşe normaline bakıyordu: dört köşeli kulelerde ve
//     çapraz yüzlerde doku çizgi çizgi uzuyordu. Çatıda sıralar eğim boyunca ölçülür.
//   - pencere: silmeli söve, taş kafes (iki dilim + göz), kilisede damlalık; cam kendi ölçüsünü taşır (uv: metre, uv1: -1..1 / 0..1 +
//     pencerenin numarası), deseni planet_glass.gdshader çizer
//   - kapı: dikey tahta kanat, demir menteşe, kemerin içinde kafesli cam
//   - evlerin bir kısmında (timber) üst kat sıva + ahşap karkas; ötekilerde köşe taşları; konak ve kilisede saçak altı taş dizisi; yağmur borusu
//   - uzak görünümde (_lo) kemerli, söveli pencereler ve sıvalı üst katlar
import {THREE, MATS, ASSETS, HOOKS, Kit, M, tpl, mulberry32, hash2} from './planet_assets.mjs';

const V2 = THREE.Vector2, V3 = THREE.Vector3, PI = Math.PI;
const copy = (from, o = {}) => { const m = MATS[from].clone(); m.userData = {...MATS[from].userData}; Object.assign(m, o); return m; };
MATS.stainDark = copy('glassDark'); // ışıksız vitray
MATS.plaster = copy('trim', {map: null}); // sıva (ahşap karkasın arası)
MATS.timber = copy('wood', {map: null}); // karkas, söve
MATS.doorW = copy('door', {map: null}); // boyasız kapı
for (let i = 0; i < 7; i++) { MATS['vAs' + i] = copy('vSt' + i, {map: null}); MATS['vPl' + i] = copy('trim', {map: null}); } // kesme taş duvar, sıvalı duvar
const GLASS = ['glassLit', 'glassDark', 'stain', 'stainDark'];
const ROW = 1.89 / 6; // kesme taş dokusunda bir sıranın boyu (m; planet_materials.gd SIZE / BREAK "heykel")

const OWN = {}; // kendi üreticileri: tür → (çeşit) => grup (landmarks.mjs doldurur)
const MINE = {}; // kancalarım: yalnızca detailed() çalışırken takılı (mahzen, kule gibi öteki üreticiler etkilenmesin)
let active = false, part = null, wins = [], look = {}, glassNo = 0;

// ---------------------------------------------------------------- doku koordinatı

// Üçgen üçgen: duvarda (yatay, yükseklik), eğimde (yatay, eğim boyunca), yatay yüzde (x, z). Dokunun üstü yukarıya gelsin diye v ters.
function metricUV(g, ts, round) {
	const p = g.attributes.position, uv = new Float32Array(p.count * 2), old = g.attributes.uv;
	const a = new V3(), b = new V3(), c = new V3(), n = new V3(), t = new V3(), s = new V3(), up = new V3(0, 1, 0);
	for (let i = 0; i < p.count; i += 3) {
		a.fromBufferAttribute(p, i); b.fromBufferAttribute(p, i + 1); c.fromBufferAttribute(p, i + 2);
		n.copy(b).sub(a).cross(t.copy(c).sub(a)).normalize();
		const flat = Math.abs(n.y) > 0.97 || n.lengthSq() < 0.5;
		if (!flat) { t.copy(up).cross(n).normalize(); s.copy(n).cross(t); }
		for (const [k, q] of [a, b, c].entries()) {
			uv[(i + k) * 2] = (flat ? q.x : round && old ? old.getX(i + k) * round : q.dot(t)) / ts;
			uv[(i + k) * 2 + 1] = -(flat ? q.z : q.dot(s)) / ts;
		}
	}
	g.setAttribute('uv', new THREE.BufferAttribute(uv, 2));
}

const plainAdd = Kit.prototype.add;
// Eski parçalı yapılarda duvar kesme taş, silmeler açık taş olsun
const REMAP = {
	maus: {stone: 'vAs0', graveS: 'vAs2', stoneD: 'vTr1'}, gate: {stone: 'vAs0', stoneD: 'vTr1'}, fountain: {stone: 'statue', stoneD: 'statue', glassDark: 'vAs6'},
	grave: {}, bridge: {stoneD: 'vTr2'},
};
Kit.prototype.add = function (geo, mk, m) {
	if (!active) return plainAdd.call(this, geo, mk, m);
	mk = REMAP[look.type]?.[mk] ?? mk;
	const {type, parameters: size = {}} = geo, own = geo.userData.own;
	const g = geo.index ? geo.toNonIndexed() : geo, u = MATS[mk].userData;
	const at = this.T.clone();
	if (m) at.multiply(m);
	g.applyMatrix4(at);
	const reach = Math.max(size.radiusTop ?? 0, size.radiusBottom ?? size.radius ?? 0);
	const tube = type === 'CylinderGeometry' || type === 'ConeGeometry';
	// Köşeli kule ve külahlar yuvarlak gölgeleniyordu: az kenarlıda her yüz kendi yönüne baksın
	if (!g.attributes.normal || (tube && size.radialSegments <= 8 && reach > 0.12)) { g.deleteAttribute('normal'); g.computeVertexNormals(); }
	const glass = GLASS.includes(mk);
	if (own) for (let i = 0; i < g.attributes.uv.array.length; i++) g.attributes.uv.array[i] /= glass ? 1 : u.ts;
	else metricUV(g, u.ts, type === 'CylinderGeometry' && size.radialSegments > 8 && reach > 0.5 ? 2 * PI * reach : 0);
	if (glass && !g.attributes.uv1) g.setAttribute('uv1', new THREE.BufferAttribute(new Float32Array(g.attributes.uv.array.length), 2));
	for (const a of Object.keys(g.attributes)) if (!['position', 'normal', 'uv'].includes(a) && !(glass && a === 'uv1')) g.deleteAttribute(a);
	g.clearGroups();
	if (!this.parts.has(mk)) this.parts.set(mk, []);
	this.parts.get(mk).push(g);
};

// ---------------------------------------------------------------- küçük çizim kutusu (yerel düzlem: x sağ, y yukarı, z dışarı)

class Draw {
	constructor() { this.p = []; this.n = []; this.u = []; this.w = []; }
	tri(a, b, c, n, ua, ub, uc) {
		const x = (b[1] - a[1]) * (c[2] - a[2]) - (b[2] - a[2]) * (c[1] - a[1]), y = (b[2] - a[2]) * (c[0] - a[0]) - (b[0] - a[0]) * (c[2] - a[2]), z = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]);
		if (x * n[0] + y * n[1] + z * n[2] < 0) { [b, c] = [c, b]; [ub, uc] = [uc, ub]; }
		this.p.push(...a, ...b, ...c); this.n.push(...n, ...n, ...n); this.u.push(...ua, ...ub, ...uc);
	}
	quad(a, b, c, d, n, ua, ub, uc, ud) { this.tri(a, b, c, n, ua, ub, uc); this.tri(a, c, d, n, ua, uc, ud); }
	get geo() {
		const g = new THREE.BufferGeometry();
		g.setAttribute('position', new THREE.Float32BufferAttribute(this.p, 3));
		g.setAttribute('normal', new THREE.Float32BufferAttribute(this.n, 3));
		g.setAttribute('uv', new THREE.Float32BufferAttribute(this.u, 2));
		if (this.w.length) g.setAttribute('uv1', new THREE.Float32BufferAttribute(this.w, 2));
		g.userData.own = true;
		return g;
	}
}

// Sivri kemer: sol alttan tepeye, oradan sağ alta (k: kemerin yayı, 2 = eşkenar; k = 0: düz lento)
function archPath(w, h, k, n = 5) {
	const a = w / 2;
	if (!k) return {pts: [[-a, 0], [-a, h], [a, h], [a, 0]], s: h, rise: 0};
	const r = Math.max(a * k, a + 1e-3), rise = Math.sqrt(r * r - (r - a) ** 2), s = Math.max(0.05, h - rise), t1 = Math.acos((r - a) / r);
	const pts = [[-a, 0], [-a, s]];
	for (let i = 1; i <= n; i++) { const t = PI - t1 * i / n; pts.push([r - a + r * Math.cos(t), s + r * Math.sin(t)]); }
	for (let i = 1; i <= n; i++) { const t = t1 - t1 * i / n; pts.push([a - r + r * Math.cos(t), s + r * Math.sin(t)]); }
	pts.push([a, 0]);
	return {pts, s, rise};
}
const circle = (x, y, r, n) => [...Array(n)].map((_, i) => [x + r * Math.sin(i / n * 2 * PI), y + r * Math.cos(i / n * 2 * PI)]);

// Kesiti yol boyunca taşı. profile: [[dışa uzaklık, öne çıkış], ...] içten dışa. Doku sıraları yolu keser: söve taş taş görünür.
// grain: ahşap söve, damar yol boyunca
function sweep(d, path, profile, closed = false, start = 0, grain = false) {
	const n = path.length, count = closed ? n : n - 1, out = [], miter = [];
	for (let i = 0; i < count; i++) {
		const [x0, y0] = path[i], [x1, y1] = path[(i + 1) % n], l = Math.hypot(x1 - x0, y1 - y0) || 1;
		out.push([-(y1 - y0) / l, (x1 - x0) / l, l]);
	}
	for (let i = 0; i < n; i++) {
		const a = out[closed ? (i + n - 1) % n : Math.max(0, i - 1)], b = out[closed ? i : Math.min(count - 1, i)];
		const x = a[0] + b[0], y = a[1] + b[1], l = Math.hypot(x, y) || 1, f = Math.min(1.7, 1 / Math.max(0.3, (x * b[0] + y * b[1]) / l));
		miter.push([x / l * f, y / l * f]);
	}
	const whole = profile.reduce((s, p, i) => s + (i ? Math.hypot(p[0] - profile[i - 1][0], p[1] - profile[i - 1][1]) : 0), 0), board = (blockNo++ * 5 % 97 + 0.5) * 1.8 / 13 + 0.01;
	const uv = (u, s) => grain ? [s, board + u / whole * 0.115] : [u, s];
	const at = (i, [a, z]) => [path[i % n][0] + miter[i % n][0] * a, path[i % n][1] + miter[i % n][1] * a, z];
	let s = start;
	for (let i = 0; i < count; i++) {
		let u = 0;
		for (let j = 0; j + 1 < profile.length; j++) {
			const da = profile[j + 1][0] - profile[j][0], dz = profile[j + 1][1] - profile[j][1], l = Math.hypot(da, dz) || 1;
			const nn = [out[i][0] * -dz / l, out[i][1] * -dz / l, da / l];
			d.quad(at(i, profile[j]), at(i + 1, profile[j]), at(i + 1, profile[j + 1]), at(i, profile[j + 1]), nn, uv(u, s), uv(u, s + out[i][2]), uv(u + l, s + out[i][2]), uv(u + l, s));
			u += l;
		}
		s += out[i][2];
	}
}

// Delikli levha: önü z'de, deliklerin yanları back'e kadar iner
function plate(d, contour, holes, z, back) {
	const all = [contour, ...holes].flat();
	for (const f of THREE.ShapeUtils.triangulateShape(contour.map(p => new V2(...p)), holes.map(h => h.map(p => new V2(...p)))))
		d.tri(...f.map(i => [...all[i], z]), [0, 0, 1], ...f.map(i => [all[i][0], -all[i][1]]));
	for (const h of holes) {
		const cx = h.reduce((s, p) => s + p[0], 0) / h.length, cy = h.reduce((s, p) => s + p[1], 0) / h.length;
		h.forEach((a, i) => {
			const b = h[(i + 1) % h.length], l = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1;
			let nn = [(b[1] - a[1]) / l, -(b[0] - a[0]) / l, 0];
			if (nn[0] * (cx - a[0]) + nn[1] * (cy - a[1]) < 0) nn = [-nn[0], -nn[1], 0];
			d.quad([...a, z], [...b, z], [...b, back], [...a, back], nn, [0, 0], [0, l], [z - back, l], [z - back, 0]);
		});
	}
}

// Kutu (arkası yok); her taşa dokudan ayrı bir sıra: içinden derz geçmez
let blockNo = 0;
function block(d, x0, x1, y0, y1, z0, z1, stone = true) {
	const r = blockNo++ * 7 % 97, v = t => stone ? (r + 0.92 * t) * ROW : -(y0 + (y1 - y0) * (1 - t)), u0 = stone ? blockNo * 0.37 : 0;
	const X = x1 - x0, Z = z1 - z0, q = (a, b, c, e, n, w) => d.quad(a, b, c, e, n, [u0, v(1)], [u0 + w, v(1)], [u0 + w, v(0)], [u0, v(0)]);
	q([x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1], [0, 0, 1], X);
	q([x1, y0, z1], [x1, y0, z0], [x1, y1, z0], [x1, y1, z1], [1, 0, 0], Z);
	q([x0, y0, z0], [x0, y0, z1], [x0, y1, z1], [x0, y1, z0], [-1, 0, 0], Z);
	q([x0, y1, z1], [x1, y1, z1], [x1, y1, z0], [x0, y1, z0], [0, 1, 0], X);
	q([x0, y0, z0], [x1, y0, z0], [x1, y0, z1], [x0, y0, z1], [0, -1, 0], X);
}

// İki nokta arasında ahşap kiriş (önü ve iki yanı); damar boyunca
function beam(d, x0, y0, x1, y1, thick, z0, z1) {
	const l = Math.hypot(x1 - x0, y1 - y0) || 1, tx = (x1 - x0) / l, ty = (y1 - y0) / l, nx = -ty * thick / 2, ny = tx * thick / 2, u = (x0 * 3.1 + y0 * 1.7) % 5, r = (blockNo++ * 5 % 97 + 0.5) * 1.8 / 13;
	const at = (e, s, z) => [(e ? x1 : x0) + nx * s, (e ? y1 : y0) + ny * s, z];
	d.quad(at(0, -1, z1), at(1, -1, z1), at(1, 1, z1), at(0, 1, z1), [0, 0, 1], [u, r + 0.01], [u + l, r + 0.01], [u + l, r + 0.125], [u, r + 0.125]);
	for (const s of [-1, 1]) d.quad(at(0, s, z0), at(1, s, z0), at(1, s, z1), at(0, s, z1), [-ty * s, tx * s, 0], [u, r + 0.02], [u + l, r + 0.02], [u + l, r + 0.09], [u, r + 0.09]);
}

// ---------------------------------------------------------------- pencere

// Cam: uv metre (y yukarı), uv1 = (-1..1, 0..1 + pencerenin numarası)
function glass(put, mat, pts, h, z) {
	const d = new Draw(), no = glassNo++ % 200, half = Math.max(...pts.map(p => Math.abs(p[0]))), low = Math.min(...pts.map(p => p[1]));
	for (let i = 1; i + 1 < pts.length; i++) {
		const f = [pts[0], pts[i], pts[i + 1]];
		d.tri(...f.map(p => [...p, z]), [0, 0, 1], ...f);
		const q = d.p.slice(-9);
		for (let k = 0; k < 9; k += 3) { d.u.splice(d.u.length - 6 + k / 3 * 2, 2, q[k], q[k + 1] - low); d.w.push(q[k] / half, no + 0.002 + 0.996 * (q[k + 1] - low) / h); }
	}
	put(mat, d.geo);
}

// Kemerin içindeki en büyük göz (yuvarlak): iki dilimin üstünde, kenarlara m kadar uzak
function eye(outer, lights, s, rise, m) {
	const near = (y) => Math.min(...[outer, ...lights].flatMap(c => c.map((a, i) => {
		const b = c[(i + 1) % c.length], l2 = (b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2 || 1, t = Math.max(0, Math.min(1, (-a[0] * (b[0] - a[0]) + (y - a[1]) * (b[1] - a[1])) / l2));
		return Math.hypot(a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1]) - y);
	})));
	let best = [0, 0];
	for (let i = 1; i < 30; i++) { const y = s + rise * i / 30, r = near(y) - m; if (r > best[1]) best = [y, r]; }
	return best;
}

// Taş kafes: iki sivri dilim ve üstlerinde göz. m: kayıtların kalınlığı
function tracery(put, mat, w, h, k, z, back, m) {
	const o = archPath(w + 0.04, h + 0.03, k, 5), lw = (w - m) / 2 - 0.03, inner = archPath(lw, 1, k || 1.6, 3), s = k ? o.s : h - inner.rise - 0.08;
	const lights = [-1, 1].map(sd => archPath(lw, Math.max(s, inner.rise + 0.06) + inner.rise - m * 0.6, k || 1.6, 3).pts.map(([x, y]) => [x + sd * (lw + m) / 2, y + 0.03]));
	const holes = [...lights], d = new Draw();
	if (k) { const [y, r] = eye(o.pts, lights, s, o.rise, m * 0.7); if (r > 0.07) holes.push(circle(0, y, r, r > 0.25 ? 12 : 8)); }
	plate(d, o.pts, holes, z, back);
	if (h > 2.5) block(d, -w / 2, w / 2, s * 0.52, s * 0.52 + m, back, z - 0.01);
	put(mat, d.geo);
}

// o: b söve eni, depth öne çıkışı, glass, frame, bars (kafesin malzemesi), sill, hood, louver, z camın yeri
function window(put, w, h, k, o) {
	const b = o.b ?? 0.15, D = o.depth ?? 0.24, z = o.z ?? 0.05, path = archPath(w, h, k, w > 1.5 ? 7 : w > 0.75 ? 5 : 4);
	if (!o.open) glass(put, o.louver ? 'glassDark' : o.glass, path.pts, h, z);
	const f = new Draw();
	sweep(f, path.pts, [[0, 0.02], [0, D * 0.5], [b * 0.3, D * 0.58], [b * 0.42, D], [b, D], [b, -0.02]], false, 0, o.frame === 'timber');
	if (o.sill !== false) block(f, -w / 2 - b - 0.1, w / 2 + b + 0.1, -b - 0.02, 0.005, 0, D + 0.09, o.frame !== 'timber');
	if (o.hood && k) { // damlalık: kemerin üstünden dolanan silme, uçlarında birer taş
		const a = path.pts.slice(1, -1), low = 0.16, from = b + 0.03;
		sweep(f, [[a[0][0], a[0][1] - low], ...a, [a.at(-1)[0], a.at(-1)[1] - low]], [[from, D * 0.6], [from, D + 0.09], [from + 0.08, D + 0.06], [from + 0.08, 0]]);
		for (const s of [-1, 1]) block(f, s * (w / 2 + from + 0.04) - 0.08, s * (w / 2 + from + 0.04) + 0.08, path.s - low - 0.14, path.s - low + 0.01, 0, D + 0.1);
	}
	put(o.frame, f.geo);
	if (o.louver) {
		const l = new Draw();
		for (let y = 0.2; y < path.s + path.rise * 0.45; y += 0.28) {
			const c = w / 2 * (y > path.s ? 0.75 : 1);
			l.quad([-c, y - 0.1, 0.18], [c, y - 0.1, 0.18], [c, y + 0.08, 0.06], [-c, y + 0.08, 0.06], [0, 0.55, 0.83], [0, y], [2 * c, y], [2 * c, y + 0.12], [0, y + 0.12]);
		}
		put('timber', l.geo);
	} else if (o.bars && w > 0.7 && h > 1.1) tracery(put, o.bars, w, h, k, D * 0.46, z, w > 1.4 ? 0.1 : 0.07);
	else if (o.bars && !k) { const d = new Draw(); beam(d, 0, 0, 0, h, 0.06, z, D * 0.46); put(o.bars, d.geo); }
}

// Gül pencere: silmeli çember, taç yaprakları ve aralarında küçük gözler
function roseWindow(put, R, mat, stone, D = 0.26) {
	const n = R > 1.6 ? 12 : 8, f = new Draw(), t = new Draw(), rim = circle(0, 0, R, R > 1 ? 28 : 20), m = Math.max(0.035, R * 0.05);
	glass(put, mat, rim, 2 * R, 0.05);
	sweep(f, rim, [[0, 0.02], [0, D * 0.55], [0.07, D * 0.62], [0.09, D], [0.24, D], [0.24, -0.02]], true);
	put(stone, f.geo);
	const holes = [circle(0, 0, R * 0.17, 8)], step = 2 * PI / n;
	for (let i = 0; i < n; i++) {
		const a = i * step, r0 = R * 0.26, r1 = R * 0.62, half = r1 * Math.tan(step / 2) - m;
		const local = [[0, r0], [half * 0.55, R * 0.42], [half, r1], [half * 0.72, r1 + half * 0.75], [0, r1 + half], [-half * 0.72, r1 + half * 0.75], [-half, r1], [-half * 0.55, R * 0.42]];
		holes.push(local.map(([x, y]) => [x * Math.cos(a) + y * Math.sin(a), -x * Math.sin(a) + y * Math.cos(a)]));
		const b = a + step / 2, rr = Math.min(R * 0.1, R * 0.86 * Math.sin(step / 2) * 0.55);
		holes.push(circle(Math.sin(b) * (R - rr - m), Math.cos(b) * (R - rr - m), rr, 6));
	}
	plate(t, circle(0, 0, R + 0.02, 28), holes, D * 0.45, 0.05);
	put(stone, t.geo);
}

// Kapı kanatları (düz tahta), demir menteşe ve halka; kemerin içi camlı kafes. leaf: kapı rengi
function leaves(put, w, s, rise, k, leaf, lit) {
	const d = new Draw(), iron = new Draw(), two = w > 1.45, z = 0.1;
	const board = (x0, x1, turn) => { // dokuda 1.9 m'lik iki kanatlı kapı: tahtalar dikey, ortasında kuşak
		const u = x => (0.05 + (turn ? x1 - x : x - x0) / 1.7) * 1.9, v = y => (0.98 - 0.94 * y / s) * 1.9;
		d.quad([x0, 0, z], [x1, 0, z], [x1, s, z], [x0, s, z], [0, 0, 1], [u(x0), v(0)], [u(x1), v(0)], [u(x1), v(s)], [u(x0), v(s)]);
	};
	const strap = (x, y, dir, l) => { // menteşe: ucu sivri demir şerit
		const e = x + dir * l;
		iron.quad([x, y - 0.045, z + 0.02], [e, y - 0.03, z + 0.02], [e, y + 0.03, z + 0.02], [x, y + 0.045, z + 0.02], [0, 0, 1], [0, 0], [l, 0], [l, 0.09], [0, 0.09]);
		iron.quad([x, y + 0.045, z], [e, y + 0.03, z], [e, y + 0.03, z + 0.02], [x, y + 0.045, z + 0.02], [0, 1, 0], [0, 0], [l, 0], [l, 0.02], [0, 0.02]);
		iron.quad([e - dir * 0.02, y, z + 0.022], [e + dir * 0.05, y - 0.07, z + 0.022], [e + dir * 0.13, y, z + 0.022], [e + dir * 0.05, y + 0.07, z + 0.022], [0, 0, 1], [0, 0], [0.1, 0], [0.1, 0.1], [0, 0.1]);
	};
	if (two) {
		board(-w / 2, -0.008, false); board(0.008, w / 2, true);
		block(d, -0.035, 0.035, 0, s, z - 0.02, z + 0.035, false);
	} else board(-w / 2, w / 2, false);
	const l = (two ? w / 2 : w) * 0.7;
	for (const y of s > 2.4 ? [0.16, 0.5, 0.84] : [0.2, 0.8]) { strap(-w / 2, y * s, 1, l); if (two) strap(w / 2, y * s, -1, l); }
	put(leaf, d.geo);
	put('iron', iron.geo);
	for (const x of two ? [-0.17, 0.17] : [w * 0.34]) put('iron', new THREE.TorusGeometry(0.075, 0.014, 4, 10).applyMatrix4(M(x, s * 0.47, z + 0.035)));
	// Üst: kemer boşluğu, camlı
	const o = archPath(w, rise + 0.05, k, 6), top = o.pts.slice(1, -1).map(([x, y]) => [x, y - o.s + s]), t = new Draw(), m = 0.05;
	glass((mat, g) => put(mat, g), lit, top, rise, 0.05);
	if (rise > 0.4) { // ortada halka, ondan kemere uzanan kollar
		const c = s + rise * 0.46, r = Math.min(rise * 0.27, w * 0.2), bar = Math.min(0.06, w * 0.045), hw = y => { for (let i = 1; i < top.length; i++) if (top[i][1] >= y) { const [a, b] = [top[i - 1], top[i]]; return Math.abs(a[0] + (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1] || 1)); } return 0; };
		sweep(t, circle(0, c, r, 14), [[-bar * 0.5, 0.05], [-bar * 0.5, 0.12], [bar * 0.7, 0.12], [bar * 0.7, 0.05]], true);
		block(t, -bar / 2, bar / 2, c + r, s + rise, 0.05, 0.12);
		for (const sd of [-1, 1]) { const x = Math.max(r, hw(c)); block(t, Math.min(sd * r, sd * x), Math.max(sd * r, sd * x), c - bar / 2, c + bar / 2, 0.05, 0.12); block(t, sd * w * 0.2 - bar / 2, sd * w * 0.2 + bar / 2, s, c - Math.sqrt(Math.max(0, r * r - w * w * 0.04)), 0.05, 0.12); }
	}
	block(t, -w / 2, w / 2, s - m, s + m, 0.03, 0.17);
	put('trim', t.geo);
}

// ---------------------------------------------------------------- Viktorya evlerinin kancaları

const local = (F, p) => p.clone().applyMatrix4(F);
const putter = (add, F) => (mat, g) => add(mat, g, F);

MINE.map = (MAP, type, pi, P, S) => {
	const rnd = mulberry32(hash2(look.v + 1, look.type.length * 77 + look.type.charCodeAt(0), 41));
	Object.assign(look, {holy: type === 'kilise' || type === 'sapel', fine: type === 'konak', pal: pi, rnd, fh: P.floorH, seen: []});
	// Karkaslı evler: kır evinin yarısı, sıra evin üçte biri (tek katlıda yalnızca alınlık)
	look.timber = (type === 'kirevi' && look.v % 2 === 1) || (type === 'siraev' && look.v % 3 === 1);
	look.leaf = look.holy ? 'door' : ['doorW', 'door', 'doorW', 'doorG'][Math.floor(rnd() * 4)];
	look.bars = look.holy || look.fine || rnd() < 0.4 ? 'trim' : 'timber';
	MAP.wood = 'timber';
	const rubble = ![3, 4].includes(pi), kind = rnd(); // moloz taş, kesme taş ya da sıvalı duvar (tuğlalı evler tuğla kalır)
	if (look.holy ? look.v % 2 === 0 : rubble && !look.timber && kind < 0.3) MAP.stone = 'vAs' + pi;
	else if (!look.holy && rubble && !look.timber && kind < 0.62) MAP.stone = 'vPl' + pi;
};
MINE.part = (b) => { part = b; wins = []; };

MINE.vwin = ({add, F, w, h, k, lit, o, P}) => {
	const e = F.elements, upper = part && look.timber && e[13] > 0.6 + part.fh - 0.2;
	look.seen.push({F: F.clone(), w, h, k: upper ? 0 : k, lit: lit && !o.louver, wood: upper});
	if (part) wins.push({F: F.clone(), w, h: upper ? h * 0.82 : h});
	const cam = look.holy ? (lit ? 'stain' : 'stainDark') : lit ? 'glassLit' : 'glassDark';
	if (upper) window(putter(add, F), w, h * 0.82, 0, {b: 0.12, depth: 0.2, z: 0.07, glass: cam, frame: 'timber', bars: 'timber', louver: o.louver});
	else window(putter(add, F), w, h, k, {depth: o.depth ?? 0.24, glass: cam, frame: 'trim', bars: look.bars, louver: o.louver, hood: (look.holy || P.ornament > 0.55) && w > 0.6 && (o.depth ?? 0.24) > 0.2});
};
MINE.vrose = ({add, F, R, lit}) => {
	look.seen.push({F: F.clone(), R, lit});
	if (part) wins.push({F: F.clone(), w: 2 * R + 0.5, h: 2 * R + 0.5, middle: true});
	roseWindow(putter(add, F), R, look.holy ? (lit ? 'stain' : 'stainDark') : lit ? 'glassLit' : 'glassDark', 'trim');
};

// Tomurcuk: külah ve alınlık kenarlarından dışa kıvrılan taş yaprak (4 üçgen). dir: dışarısı
function crocket(d, [x, y, z], dir, q) {
	const l = Math.hypot(...dir), [a, b, c] = dir.map(v => v / l), flat = Math.hypot(a, c) || 1, side = [-c / flat * q, 0, a / flat * q];
	const up = [-a * b, flat * flat, -c * b].map(v => v * q * 1.3 / Math.max(0.3, flat)), tip = [x + a * q * 1.9, y + b * q * 1.9 + q * 0.9, z + c * q * 1.9];
	const ring = [[x - side[0], y, z - side[2]], [x + up[0], y + up[1], z + up[2]], [x + side[0], y, z + side[2]], [x - up[0], y - up[1], z - up[2]]];
	for (let j = 0; j < 4; j++) {
		const p = ring[j], n = ring[(j + 1) % 4], m = [(p[0] + n[0]) / 2 - x + a * q * 0.4, (p[1] + n[1]) / 2 - y + b * q * 0.4, (p[2] + n[2]) / 2 - z + c * q * 0.4], e = Math.hypot(...m) || 1;
		d.tri(p, n, tip, m.map(v => v / e), [0, 0.02], [q, 0.02], [q, 0.02 + q]);
	}
}

// Sivri taş kulecik: dört yüzünde alınlık, kenarlarında tomurcuklar
MINE.pinnacle = ({add, F, s}) => pinnacle((mat, g) => add(mat, g, F), s, 'trim');
function pinnacle(put, s, stone) {
	const d = new Draw(), w = 0.17 * s, y1 = 0.72 * s, top = 1.95 * s;
	block(d, -w, w, 0, y1, -w, w); // önü ve yanları
	d.quad([-w, 0, -w], [w, 0, -w], [w, y1, -w], [-w, y1, -w], [0, 0, -1], [0, 0], [2 * w, 0], [2 * w, y1], [0, y1]);
	block(d, -w * 1.25, w * 1.25, y1, y1 + 0.07 * s, -w * 1.25, w * 1.25);
	put(stone, d.geo);
	const y2 = y1 + 0.07 * s, tall = top - y2;
	put(stone, new THREE.ConeGeometry(w * 1.38, tall, 4).applyMatrix4(M(0, y2 + tall / 2, 0, PI / 4)));
	const bud = new Draw();
	for (let i = 0; i < 4; i++) for (const t of [0.2, 0.45, 0.68]) {
		const a = PI / 4 + i * PI / 2, r = w * 1.38 * (1 - t);
		crocket(bud, [Math.sin(a) * r, y2 + tall * t, Math.cos(a) * r], [Math.sin(a), 0.35, Math.cos(a)], 0.045 * s * (1.25 - t * 0.6));
	}
	put(stone, bud.geo);
	put(stone, new THREE.SphereGeometry(0.07 * s, 6, 4).applyMatrix4(M(0, top + 0.02 * s, 0, 0, 0, 0, 1, 1.4, 1)));
}

MINE.portal = ({add, F, d, D, a, k}) => portal(putter(add, F), d.w, d.h, k, D.ord, D.st, 0.16, look.leaf, look.holy ? 'stain' : 'glassLit', 0.18);
// Kapı: kanatlar ve iç içe kemerler; her biri bir öncekinden önde. n: kemer sayısı, st: eni, dz: basamağın derinliği
function portal(put, w, h, k, n, st, dz, leaf, cam, rise = 0.18) {
	const a = archPath(w, h, k), arch = new Draw();
	leaves(put, w, a.s, a.rise, k, leaf, cam);
	for (let i = 0; i < n; i++) {
		const z = 0.18 + dz * i, last = i + 1 === n;
		sweep(arch, archPath(w + 2 * st * i, h + rise * i, k, 7).pts, [[0, i ? z - dz - 0.08 : 0], [0, z - 0.05], [st * 0.35, z - 0.035], [st * 0.5, z], [st + (last ? 0 : 0.05), z], ...(last ? [[st, 0]] : [])], false, i * 0.21);
	}
	put('trim', arch.geo);
}

MINE.block = (c) => {
	const {add, b, FM, occluded, faces} = c, holy = look.holy, top = b.h - 0.26, wood0 = look.timber ? 0.6 + b.fh : Infinity;
	const seen = (f, u, y, out = 0.1) => { const n = [Math.sin(f.yaw), Math.cos(f.yaw)], r = [Math.cos(f.yaw), -Math.sin(f.yaw)]; return !occluded(f.cx + r[0] * u + n[0] * out, y, f.cz + r[1] * u + n[1] * out, b); };
	const mine = (f) => { // bu yüzün pencereleri: [ortası, altı, eni, boyu]
		const back = FM(f.cx, 0, f.cz, f.yaw).invert(), z = new V3();
		return wins.filter(w => { const at = local(back, z.setFromMatrixPosition(w.F)); return Math.abs(at.z) < 0.1 && Math.abs(at.x) < f.w / 2 && w.F.elements[8] * Math.sin(f.yaw) + w.F.elements[10] * Math.cos(f.yaw) > 0.9; })
			.map(w => { const at = local(back, z.setFromMatrixPosition(w.F)); return [at.x, at.y - (w.middle ? w.h / 2 : 0), w.w, w.h]; });
	};
	for (const f of faces(b)) {
		const F = FM(f.cx, 0, f.cz, f.yaw), front = f.yaw === 0, gable = b.ridge === 'z' ? Math.abs(Math.sin(f.yaw)) < 0.5 : Math.abs(Math.cos(f.yaw)) < 0.5, holes = mine(f);
		const stone = new Draw(), wood = new Draw();
		// Köşe taşları: bir uzun bir kısa; komşu bloğa bitişik köşede yok
		for (const s of [-1, 1]) {
			if (!seen(f, s * (f.w / 2 + 0.25), b.h * 0.5, -0.3) && !holy) continue;
			for (let y = 0.6, i = 0; y + 0.3 < Math.min(top, wood0 - 0.1); y += 0.34, i++) {
				const l = (i + (Math.abs(Math.sin(f.yaw)) > 0.5 ? 1 : 0)) % 2 ? 0.46 : 0.27, x = s * (f.w / 2 + 0.045);
				if (seen(f, s * (f.w / 2 - 0.1), y + 0.15)) block(stone, Math.min(x, x - s * l), Math.max(x, x - s * l), y + 0.012, y + 0.33, -0.02, 0.045);
			}
		}
		// Saçak altı taş dizisi
		if ((holy || look.fine || (front && b.front)) && !look.timber) {
			const n = Math.floor((f.w - 0.3) / 0.46);
			for (let i = 0; i < n; i++) { const u = (i - (n - 1) / 2) * 0.46; if (seen(f, u, top - 0.1, 0.2)) block(stone, u - 0.075, u + 0.075, top - 0.2, top + 0.01, 0, 0.12); }
		}
		if (stone.p.length) add('trim', stone.geo, F);
		if (look.timber) timberFace(c, f, F, wood, holes, gable, seen);
		if (wood.p.length) add('timber', wood.geo, F);
		// Yağmur borusu: ön yüzün bir kenarında
		const s = look.v % 2 ? 1 : -1, u = s * (f.w / 2 - 0.62);
		if (front && b.front && !holy && f.w > 3 && seen(f, u, 1) && seen(f, u, b.h * 0.6) && !holes.some(w => Math.abs(w[0] - u) < w[2] / 2 + 0.25)
			&& !c.S.doors.some(d => Math.abs(d.x - f.cx - u) < d.w / 2 + 1.1 && Math.abs(d.z - f.cz) < 1)) {
			add('iron', new THREE.CylinderGeometry(0.05, 0.05, b.h - 0.5, 6, 1, true), F, M(u, (b.h - 0.5) / 2 + 0.1, 0.2));
			add('iron', new THREE.CylinderGeometry(0.15, 0.07, 0.24, 4, 1), F, M(u, b.h - 0.42, 0.2, PI / 4));
			for (const t of [0.15, 0.5, 0.82]) add('iron', new THREE.BoxGeometry(0.17, 0.05, 0.16), F, M(u, b.h * t, 0.16));
		}
	}
	part = null;
	wins = [];
};

// Üst katlar sıva, önünde kirişler: pencerelerin iki yanında dikmeler, aralarında payandalar; alınlıkta sık dikmeler
function timberFace({add, b, exposed}, f, F, wood, holes, gable, seen) {
	const W = f.w, y0 = 0.6 + b.fh, top = b.h - 0.26, z0 = 0.03, z1 = 0.1, wall = new Draw();
	const flat = (pts) => { for (let i = 1; i + 1 < pts.length; i++) wall.tri(...[pts[0], pts[i], pts[i + 1]].map(p => [...p, z0]), [0, 0, 1], ...[pts[0], pts[i], pts[i + 1]].map(p => [p[0] + f.cx * 0.7 + f.yaw, -p[1]])); };
	const line = (x0, a, x1, e, t = 0.15) => { if (seen(f, (x0 + x1) / 2, (a + e) / 2) && seen(f, x0 * 0.9 + x1 * 0.1, a * 0.9 + e * 0.1) && seen(f, x0 * 0.1 + x1 * 0.9, a * 0.1 + e * 0.9)) beam(wood, x0, a, x1, e, t, z0, z1); };
	for (let fl = 1; fl < b.floors; fl++) {
		const lo = 0.6 + fl * b.fh + 0.08, hi = (fl + 1 < b.floors ? 0.6 + (fl + 1) * b.fh : top) - (fl + 1 < b.floors ? 0.08 : 0);
		flat([[-W / 2 - z0, lo - 0.1], [W / 2 + z0, lo - 0.1], [W / 2 + z0, hi + 0.1], [-W / 2 - z0, hi + 0.1]]);
		const here = holes.filter(w => w[1] > lo - 0.3 && w[1] < hi), posts = [-W / 2 + 0.1, W / 2 - 0.1];
		for (const w of here) posts.push(w[0] - w[2] / 2 - 0.2, w[0] + w[2] / 2 + 0.2);
		posts.sort((p, q) => p - q);
		const all = [];
		posts.forEach((p, i) => { // çok yakın dikmeleri birleştir, geniş boşluğa ara dikme
			if (all.length && p - all.at(-1) < 0.2) return;
			const last = all.at(-1), filled = last !== undefined && here.some(w => w[0] > last && w[0] < p);
			if (last !== undefined && !filled && p - last > 1.35) { const n = Math.round((p - last) / 0.95); for (let q = 1; q < n; q++) all.push(last + (p - last) * q / n); }
			all.push(p);
		});
		for (let i = 0; i + 1 < all.length; i++) {
			const x0 = all[i], x1 = all[i + 1], w = here.find(q => q[0] > x0 && q[0] < x1), mid = (x0 + x1) / 2;
			line(x0, lo + 0.08, x1, lo + 0.08, 0.2); line(x0, hi - 0.08, x1, hi - 0.08, 0.2);
			if (w) { // pencerenin altında kısa dikmeler
				line(x0, w[1] - 0.2, x1, w[1] - 0.2, 0.12);
				line(mid, lo + 0.18, mid, w[1] - 0.26, 0.12);
			} else if (x1 - x0 > 0.45) {
				const up = i < all.length / 2;
				line(x0 + 0.07, up ? lo + 0.2 : hi - 0.2, x1 - 0.07, up ? hi - 0.2 : lo + 0.2, 0.13);
			}
		}
		for (const x of all) line(x, lo + 0.18, x, hi - 0.18, 0.16);
	}
	if (gable && exposed(b.ridge === 'z' ? (f.yaw === 0 ? 1 : -1) : Math.sin(f.yaw) > 0 ? 1 : -1)) {
		const span = b.span, y1 = b.h + 0.02, at = u => b.rise * (1 - Math.abs(u) / (span / 2));
		flat([[-span / 2 + 0.05, y1], [span / 2 - 0.05, y1], [0, y1 + b.rise - 0.05]]);
		line(-span / 2 + 0.35, y1 + 0.1, span / 2 - 0.35, y1 + 0.1, 0.2);
		const w = holes.find(q => q[1] > b.h - 0.1), n = Math.floor(span / 2 / 0.62);
		for (let i = -n; i <= n; i++) {
			const u = i * 0.62, h = at(u) - 0.28;
			if (h < 0.45 || (w && Math.abs(u - w[0]) < w[2] / 2 + 0.24)) continue;
			line(u, y1 + 0.2, u, y1 + h, 0.13);
		}
		if (w) for (const s of [-1, 1]) { const u = w[0] + s * (w[2] / 2 + 0.2); line(u, y1 + 0.2, u, y1 + Math.max(0.5, at(u) - 0.26), 0.14); }
	}
	if (wall.p.length) add('plaster', wall.geo, F);
}

// Uzak görünüm: kemerli pencere (beş köşe) ve sövesi, sıvalı katlar, kapı, saçak silmesi
MINE.lo = ({add, S, T, FM, occluded}) => {
	for (const w of look.seen) {
		const d = new Draw(), put = putter(add, w.F), z = 0.09, cam = (look.holy ? ['stainDark', 'stain'] : ['glassDark', 'glassLit'])[+w.lit];
		if (w.R) { glass(put, cam, circle(0, 0, w.R, 8), 2 * w.R, z + 0.03); const o = circle(0, 0, w.R + 0.24, 8); for (let i = 1; i < 7; i++) d.tri(...[o[0], o[i], o[i + 1]].map(p => [...p, z]), [0, 0, 1], o[0], o[i], o[i + 1]); put('trim', d.geo); continue; }
		const h = w.wood ? w.h * 0.82 : w.h, p = archPath(w.w, h, w.k, 1), b = 0.15, five = w.k ? [p.pts[0], p.pts[1], p.pts[2], p.pts.at(-2), p.pts.at(-1)] : p.pts;
		glass(put, cam, five, h, z + 0.03);
		const big = five.map(([x, y], i) => [x + Math.sign(x) * b, y <= 0 ? -b : y + (Math.abs(x) < 0.01 ? b * 1.3 : w.k ? 0 : b)]);
		for (let i = 1; i + 1 < big.length; i++) d.tri(...[big[0], big[i], big[i + 1]].map(q => [...q, z]), [0, 0, 1], big[0], big[i], big[i + 1]);
		put(w.wood ? 'timber' : 'trim', d.geo);
	}
	for (const b of S.blocks) {
		add('trim', new THREE.BoxGeometry(b.w + 0.26, 0.26, b.d + 0.26), null, M(b.x, b.h - 0.13, b.z));
		const y0 = 0.6 + b.fh, h = b.h - 0.26 - y0;
		if (look.timber && h > 0.5) {
			add('plaster', new THREE.BoxGeometry(b.w + 0.06, h, b.d + 0.06), null, M(b.x, y0 + h / 2, b.z));
			for (const y of [y0 + 0.1, y0 + h - 0.1]) add('timber', new THREE.BoxGeometry(b.w + 0.12, 0.2, b.d + 0.12), null, M(b.x, y, b.z));
		}
		const R = T(b.x, b.h, b.z, b.ridge === 'x' ? PI / 2 : 0);
		for (const s of [-1, 1]) { const d = new Draw(), z = s * (b.len / 2 + 0.28); d.tri([-b.span / 2, 0, z], [b.span / 2, 0, z], [0, b.rise, z], [0, 0, s], [0, 0], [b.span, 0], [b.span / 2, -b.rise]); add(look.timber ? 'plaster' : 'stone', d.geo, R); }
	}
	for (const q of S.doors) {
		const F = FM(q.x, 0.6, q.z, q.yaw), p = archPath(q.w, q.h, 1.6, 1), put = putter(add, F), d = new Draw(), o = new Draw(), z = 0.12, s = p.s;
		d.quad([-q.w / 2, 0, z + 0.03], [q.w / 2, 0, z + 0.03], [q.w / 2, s, z + 0.03], [-q.w / 2, s, z + 0.03], [0, 0, 1], [0.1, 1.8], [1.8, 1.8], [1.8, 0.1], [0.1, 0.1]);
		put(look.leaf, d.geo);
		glass(put, look.holy ? 'stain' : 'glassLit', [p.pts[1], p.pts[2], p.pts.at(-2)], q.h, z + 0.03);
		const b = 0.28, big = [[-q.w / 2 - b, 0], [-q.w / 2 - b, s], [0, q.h + b * 1.3], [q.w / 2 + b, s], [q.w / 2 + b, 0]];
		for (let i = 1; i < 4; i++) o.tri(...[big[0], big[i], big[i + 1]].map(c => [...c, z]), [0, 0, 1], big[0], big[i], big[i + 1]);
		put('trim', o.geo);
	}
};

// ---------------------------------------------------------------- eski parçalı yapıların pencere ve kapıları (saat kulesi, fener, anıt mezar...)

const into = (k, x, y, z, ry) => (mat, g) => k.add(g, mat === 'trim' ? look.own : mat, M(x, y, z, ry));
MINE.win = (k, x, y, z, ry, w, h, o = {}) => {
	const frame = o.frame || (look.type === 'library' ? 'stone' : 'statue'), put = into(k, x, y, z, ry), b = Math.max(0.07, o.f ?? 0.1);
	look.own = frame;
	if (o.door) {
		const p = archPath(w, h, 2, 6);
		if (o.glass === 'iron') { plainDoor(put, p, h); } else leaves(put, w, p.s, p.rise, 2, o.glass, look.stainDoor ? 'stain' : 'glassLit');
		const d = new Draw();
		sweep(d, p.pts, [[0, 0], [0, 0.16], [0.05, 0.18], [0.07, 0.24], [b + 0.05, 0.24], [b + 0.05, 0]]);
		put(frame, d.geo);
		return;
	}
	window(put, w, h, 2, {b, depth: o.open ? 0.16 : 0.18, z: 0.04, glass: o.glass || 'glassDark', frame, bars: w > 0.7 ? frame : null, open: o.open, sill: !o.open && w > 0.3});
};
function plainDoor(put, p, h) { // anıt mezarın demir kapısı: çerçeve, orta kayıt, perçinli kuşaklar
	const d = new Draw(), c = p.pts;
	for (let i = 1; i + 1 < c.length; i++) d.tri(...[c[0], c[i], c[i + 1]].map(q => [...q, 0.05]), [0, 0, 1], c[0], c[i], c[i + 1]);
	const w = c.at(-1)[0];
	for (const y of [0.12, h * 0.36, p.s]) block(d, -w, w, y - 0.05, y + 0.05, 0.05, 0.09, false);
	for (const x of [-w * 0.94, -w * 0.5, 0, w * 0.5, w * 0.94]) block(d, x - 0.03, x + 0.03, 0, p.s, 0.05, 0.1, false);
	put('iron', d.geo);
}
MINE.rose = (k, x, y, z, ry, R) => { look.own = 'statue'; roseWindow(into(k, x, y, z, ry), R, 'stain', 'trim', 0.22); };

// ---------------------------------------------------------------- dışarıya

/// tpl(tür, çeşit) gibi, ama ayrıntılı. Ayak izi hesabı (build_planet) bunu kullanmaz: orada kancalar boş kalır.
export function detailed(type, v) {
	active = true;
	Object.assign(HOOKS, MINE);
	look = {type, v, own: 'stone'};
	glassNo = v * 37 + type.length * 11;
	blockNo = 0;
	try {
		if (!OWN[type]) return tpl(type, v);
		const grp = OWN[type](v);
		return {grp, box: new THREE.Box3().setFromObject(grp)};
	} finally { active = false; for (const k in MINE) delete HOOKS[k]; }
}
export {OWN, portal, crocket, Draw, archPath, circle, sweep, plate, block, beam, window, roseWindow, leaves, pinnacle, into, look, glass};
