// Dünya haritasının (M) mürekkep çizimi: gezegenin arazisinden eski, elle çizilmiş bir harita. Kıyılar ve kıyıdan denize inen dalga çizgileri,
// dağların olduğu yerde dağ, ormanın olduğu yerde ağaç (türü de aynı), yollar, her yerleşime küçük bir çizim, denizde gemi / canavar / pusula.
// Çalıştırma (proje kökünden, build_planet ve build_decor'dan sonra; ~20 sn):  node tools/textures/make_map.mjs [boy = 3072]
// sonra: godot --headless --path godot --import
// Okuduğu: godot/planet/planet_terrain.bin, planet_decor.bin, planet_regions.json. Yazdığı: godot/planet/harita/murekkep.png: küp doku
// (3 x 2 yüz: X+ X- Y+ / Y- Z+ Z-), 0 = kâğıt, 255 = mürekkep. Kâğıdın rengi, lekeleri ve ışık planet_map.gdshader'da.
// Çizimin yukarısı kuzey: gezegenin ekseni NORTH (editörün REF'i; planet_map.gd NORTH ile aynı kalmalı).
import {readFileSync, writeFileSync, mkdirSync} from 'node:fs';
import {deflateSync, crc32} from 'node:zlib';

const N = Number(process.argv[2] ?? 3072); // küp yüzünün boyu (piksel)
const NORTH = unit([0.31, 0.92, 0.24]);
const t0 = Date.now();

// --- arazi
const terrain = readFileSync('godot/planet/planet_terrain.bin'), R = terrain.readInt32LE(8), G = terrain.readInt32LE(12), GV = G + 1;
const heights = [], types = [];
for (let f = 0, at = 20; f < 6; f++) {
	heights.push(new Float32Array(terrain.buffer.slice(terrain.byteOffset + at, terrain.byteOffset + at + GV * GV * 4))); at += GV * GV * 4;
	types.push(terrain.subarray(at, at + GV * GV)); at += GV * GV;
}
const KIND = Object.fromEntries('glokdcfmhtsr'.split('').map((k, i) => [k, i])); // planet.gd GROUND sırası
const regions = JSON.parse(readFileSync('godot/planet/planet_regions.json', 'utf8'));

function unit(v) { const l = Math.hypot(...v); return v.map(x => x / l); }
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const away = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]) * R; // m (kiriş)
const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
let state = 1837;
const rnd = () => { state = state + 0x6D2B79F5 | 0; let t = Math.imul(state ^ state >>> 15, 1 | state); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
const between = (a, b) => a + (b - a) * rnd();

// Planet.gd face_of / face_coords / grid_pos'un aynısı
function gridAt([x, y, z]) {
	const ax = Math.abs(x), ay = Math.abs(y), az = Math.abs(z);
	let f, a, b;
	if (ax >= ay && ax >= az) [f, a, b] = x > 0 ? [0, -z / ax, y / ax] : [1, z / ax, y / ax];
	else if (ay >= az) [f, a, b] = y > 0 ? [2, x / ay, -z / ay] : [3, x / ay, z / ay];
	else [f, a, b] = z > 0 ? [4, x / az, y / az] : [5, -x / az, y / az];
	const g = (t) => clamp((Math.atan(t) * 4 / Math.PI + 1) * 0.5 * G, 0, G - 1e-4);
	return [f, g(a), g(b)];
}
function heightAt(d) {
	const [f, x, y] = gridAt(d), i = x | 0, j = y | 0, u = x - i, v = y - j, h = heights[f], o = j * GV + i;
	return (h[o] * (1 - u) + h[o + 1] * u) * (1 - v) + (h[o + GV] * (1 - u) + h[o + GV + 1] * u) * v;
}
function typeAt(d) { const [f, x, y] = gridAt(d); return types[f][Math.round(y) * GV + Math.round(x)]; }
function gridDir(f, i, j) {
	const a = Math.tan((-1 + 2 * i / G) * Math.PI / 4), b = Math.tan((-1 + 2 * j / G) * Math.PI / 4);
	return unit([[1, b, -a], [-1, b, a], [a, 1, -b], [a, -1, b], [a, b, 1], [-a, b, -1]][f]);
}

// Yerin çevresi: doğu ve kuzey (yüzeye teğet); (x, y) metre → yön
function frame(d) { const e = unit(cross(NORTH, d)); return {d, e, n: cross(d, e)}; }
const at = (F, x, y) => unit([0, 1, 2].map(k => F.d[k] * R + F.e[k] * x + F.n[k] * y));
const latitude = (d) => Math.asin(clamp(dot(d, NORTH), -1, 1));
const EAST0 = unit(cross(NORTH, [0, 0, 1])), EAST1 = cross(EAST0, NORTH);
const byAngles = (lat, lon) => [0, 1, 2].map(k => NORTH[k] * Math.sin(lat) + (EAST0[k] * Math.sin(lon) + EAST1[k] * Math.cos(lon)) * Math.cos(lat));

// --- kâğıt: küp dokunun altı yüzü. Yüzlerin sırası ve yönü ekran kartının küp doku kuralı
const faces = Array.from({length: 6}, () => new Uint8Array(N * N));
const PX = N / 2 / R; // yüzün ortasında bir metre kaç piksel
function onFace(f, [x, y, z]) {
	const m = [x, -x, y, -y, z, -z][f];
	if (m < 0.35) return null;
	const [s, t] = [[-z, -y], [z, -y], [x, z], [x, -z], [x, -y], [-x, -y]][f];
	return [(s / m + 1) * 0.5 * N, (t / m + 1) * 0.5 * N];
}
// Bir çizimin noktalarını değdiği her yüze taşı
function eachFace(points, margin, draw) {
	for (let f = 0; f < 6; f++) {
		const list = points.map(p => onFace(f, p));
		if (list.some(p => !p)) continue;
		let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
		for (const [x, y] of list) { x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); }
		if (x1 < -margin || y1 < -margin || x0 > N + margin || y0 > N + margin) continue;
		draw(faces[f], list);
	}
}
// Kalem çizgisi: widths = nokta başına kalınlık (m). dark 0..1. erase: mürekkebi siler (kâğıt bırakır)
function stroke(points, widths, dark = 1, erase = false) {
	if (points.length < 2) return;
	const w = Array.isArray(widths) ? widths : points.map(() => widths);
	if (points.length > 14) { // uzun çizgi parça parça: bir yüzün arkasında kalan ucu bütününü düşürmesin
		for (let i = 0; i < points.length - 1; i += 12) stroke(points.slice(i, i + 13), w.slice(i, i + 13), dark, erase);
		return;
	}
	eachFace(points, 12, (face, p) => {
		for (let i = 0; i < p.length - 1; i++) {
			const [ax, ay] = p[i], [bx, by] = p[i + 1], ra = w[i] * PX / 2, rb = w[i + 1] * PX / 2, r = Math.max(ra, rb) + 1;
			const dx = bx - ax, dy = by - ay, l2 = dx * dx + dy * dy || 1e-9;
			const x0 = Math.max(0, Math.floor(Math.min(ax, bx) - r)), x1 = Math.min(N - 1, Math.ceil(Math.max(ax, bx) + r));
			const y0 = Math.max(0, Math.floor(Math.min(ay, by) - r)), y1 = Math.min(N - 1, Math.ceil(Math.max(ay, by) + r));
			for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) {
				const qx = x + 0.5 - ax, qy = y + 0.5 - ay, t = clamp((qx * dx + qy * dy) / l2, 0, 1);
				const radius = ra + (rb - ra) * t, d = Math.hypot(qx - dx * t, qy - dy * t);
				// Pikselden ince çizgi kaybolmasın: kalınlığı yarım pikselde durur, koyuluğu azalır
				const cover = clamp(Math.max(radius, 0.5) - d + 0.5, 0, 1) * Math.min(1, radius / 0.5) * dark;
				if (cover <= 0) continue;
				const o = y * N + x;
				face[o] = erase ? face[o] * (1 - cover) : Math.max(face[o], cover * 255);
			}
		}
	});
}
// Kapalı şekli tek tonla doldur (0: kâğıt; arkasında kalan çizimleri örter)
function fill(points, tone = 0) {
	eachFace(points, 0, (face, p) => {
		let y0 = Infinity, y1 = -Infinity;
		for (const q of p) { y0 = Math.min(y0, q[1]); y1 = Math.max(y1, q[1]); }
		const line = new Float32Array(N + 1);
		for (let y = Math.max(0, Math.floor(y0)); y <= Math.min(N - 1, Math.ceil(y1)); y++) {
			let lo = N, hi = -1;
			for (let s = 0; s < 4; s++) {
				const yy = y + (s + 0.5) / 4, cuts = [];
				for (let i = 0; i < p.length; i++) {
					const [ax, ay] = p[i], [bx, by] = p[(i + 1) % p.length];
					if ((ay <= yy) !== (by <= yy)) cuts.push(ax + (yy - ay) / (by - ay) * (bx - ax));
				}
				cuts.sort((a, b) => a - b);
				for (let i = 0; i + 1 < cuts.length; i += 2) {
					const a = clamp(cuts[i], 0, N), b = clamp(cuts[i + 1], 0, N);
					for (let x = Math.floor(a); x < b; x++) { line[x] += (Math.min(b, x + 1) - Math.max(a, x)) / 4; lo = Math.min(lo, x); hi = Math.max(hi, x); }
				}
			}
			for (let x = lo; x <= hi && x < N; x++) { const c = Math.min(1, line[x]); face[y * N + x] = face[y * N + x] * (1 - c) + tone * 255 * c; line[x] = 0; }
		}
	});
}

// --- kalem: bir yerin çevresinde (x sağ, y yukarı; m) elle çizilmiş gibi hafif titreyen çizgiler
const FINE = 1.0, PEN = 1.5, BOLD = 2.3; // çizgi kalınlıkları (m)
function pen(d, shake = 0.5) {
	const F = frame(d), place = (list) => list.map(([x, y]) => at(F, x, y));
	const soft = (list, step = 7) => { // uzun parçaları böl, her noktayı biraz oynat
		const out = [];
		list.forEach(([x, y], i) => {
			if (i) { const [px, py] = list[i - 1], n = Math.floor(Math.hypot(x - px, y - py) / step); for (let k = 1; k <= n; k++) out.push([px + (x - px) * k / (n + 1) + between(-shake, shake), py + (y - py) * k / (n + 1) + between(-shake, shake)]); }
			out.push([x + between(-shake, shake) * 0.6, y + between(-shake, shake) * 0.6]);
		});
		return out;
	};
	return {
		line: (list, w = PEN, dark = 1) => { const q = soft(list); stroke(place(q), q.map(() => w * between(0.8, 1.15)), dark); },
		taper: (list, w = PEN, dark = 1, end = 0.25) => { const q = soft(list); stroke(place(q), q.map((_, i) => w * (1 - (1 - end) * i / (q.length - 1))), dark); }, // ucu incelir
		shape: (list, w = PEN, tone = 0, dark = 1) => { const q = soft([...list, list[0]]); q[q.length - 1] = q[0]; fill(place(q), tone); if (w) stroke(place(q), q.map(() => w * between(0.8, 1.15)), dark); },
		dot: (x, y, r, dark = 1) => stroke(place([[x, y], [x + 0.1, y]]), r * 2, dark),
	};
}
const arc = (x, y, rx, ry, from, to, n = 10) => Array.from({length: n + 1}, (_, i) => { const a = from + (to - from) * i / n; return [x + Math.cos(a) * rx, y + Math.sin(a) * ry]; });

function mountain(d, w, h) {
	const p = pen(d, 0.7), peak = between(-0.07, 0.07) * w, n = 5;
	const side = (s) => Array.from({length: n + 1}, (_, i) => { const t = i / n; return [peak + (s * w / 2 - peak) * t + (i && i < n ? between(-1, 1) * w * 0.022 : 0), h * (1 - t) ** 1.08 + (i && i < n ? between(-1, 1) * h * 0.035 : 0)]; });
	const left = side(-1), right = side(1);
	p.shape([...left.slice().reverse(), ...right.slice(1)], 0);
	const ridge = [[peak, h], ...[0.2, 0.4, 0.6, 0.8].map((t, i) => [peak + w * (0.03 * i + (i % 2 ? 0.05 : -0.03)) + between(-1, 1) * w * 0.012, h * (1 - t)])];
	// Gölgeli yüz (sağ): doruğun altı dolu kara, sırttan yamaca inen sık taramalar
	const dark = between(0.3, 0.46), edge = right.findIndex(([, y]) => y < h * (1 - dark * 0.8));
	p.shape([...ridge.slice(0, 3), [ridge[2][0] + w * 0.05, h * (0.6 - dark * 0.35)], [(ridge[2][0] + right[edge][0]) / 2, h * (0.72 - dark * 0.3)], ...right.slice(0, edge + 1).reverse()], 0, 0.95);
	const lines = Math.round(w / 5);
	for (let i = 0; i < lines; i++) {
		const t = (i + rnd() * 0.6) / lines * 0.86, k = Math.min(3, Math.floor(t / 0.2)), u = t / 0.2 - k;
		const x = ridge[k][0] + (ridge[k + 1][0] - ridge[k][0]) * Math.min(1, u) + w * between(0, 0.16) * t, y = ridge[k][1] + (ridge[k + 1][1] - ridge[k][1]) * Math.min(1, u);
		const reach = between(0.55, 1.05) * (0.36 + 0.46 * t), slope = h / (w / 2 - peak);
		const ex = x + w * 0.5 * reach, ey = Math.max(y - w * 0.5 * reach * slope * between(1.05, 1.35), between(0, 0.05) * h);
		const f = (y - ey) / Math.max(1e-3, w * 0.5 * reach * slope * 1.2);
		p.taper([[x, y], [x + (ex - x) * Math.min(1, f), ey]], BOLD * between(0.8, 1.55), 1, 0.15);
	}
	for (let i = 0; i < 3; i++) { const t = between(0.12, 0.6); p.taper([[peak - w * 0.5 * t * 0.75, h * (1 - t) * 0.96], [peak - w * 0.5 * (t + 0.16) * 0.8, h * (1 - t - 0.2) * 0.95]], FINE, 0.75); }
	p.line(ridge, PEN * 0.9);
	p.line(left, PEN);
	p.line(right, BOLD);
}
function hill(d, w, h) {
	const p = pen(d, 0.4), top = arc(0, 0, w / 2, h, Math.PI, 0, 9).map(([x, y]) => [x + y * 0.12, y]);
	p.shape(top, 0);
	p.line(top, PEN * 0.95);
	for (let i = 0; i < 4; i++) { const a = 1.25 - i * 0.27; p.taper([[Math.cos(a) * w * 0.47 + h * 0.1, Math.sin(a) * h * 0.86], [Math.cos(a) * w * 0.47 + w * 0.05, Math.sin(a) * h * 0.86 - h * between(0.28, 0.5)]], FINE, 0.85); }
}
const TREES = {
	round(d, h) { // meşe, akçaağaç, huş: kabarık taç
		const p = pen(d, 0.25), r = h * 0.33, y = h * 0.64, lobes = 7, turn = rnd() * 6, crown = [];
		p.line([[0, 0], [0.2, h * 0.4]], PEN * 1.25);
		for (let i = 0; i < lobes * 4; i++) { const a = i / (lobes * 4) * Math.PI * 2; crown.push([Math.cos(a) * r * (1 + 0.13 * Math.abs(Math.sin(a * lobes / 2 + turn))) * 1.08, y + Math.sin(a) * r * (0.94 + 0.13 * Math.abs(Math.sin(a * lobes / 2 + turn)))]); }
		p.shape(crown, PEN * 0.9);
		for (const [x, k, q] of [[0.42, -0.5, 0.34], [0.12, -0.66, 0.3], [0.56, -0.12, 0.3], [0.22, -0.22, 0.28], [-0.22, 0.12, 0.26], [0.3, 0.3, 0.24]]) p.taper(arc(r * (x + between(-0.08, 0.08)), y + r * (k + between(-0.08, 0.08)), r * q, r * q * 0.85, Math.PI * 1.05, Math.PI * 1.98, 4), PEN * (k < -0.1 ? 1.25 : 0.75), 1, 0.5);
	},
	pine(d, h) { // porsuk: iğneli, üç katlı
		const p = pen(d, 0.2), w = h * 0.27, out = [[0, h]];
		for (const t of [0.7, 0.42, 0.14]) out.push([w * (1.12 - t), h * t], [w * (1.12 - t) * 0.5, h * (t + 0.03)]);
		p.line([[0, 0], [0, h * 0.2]], PEN * 1.2);
		p.shape([...out, ...out.slice(1).reverse().map(([x, y]) => [-x, y])], PEN * 0.85);
		for (const t of [0.74, 0.56, 0.4, 0.26]) p.taper([[w * 0.04, h * t], [w * (1 - t) * 0.86, h * (t - 0.1)]], PEN * 1.2, 1, 0.4);
	},
	bare(d, h) { // yapraksız
		const p = pen(d, 0.3);
		p.taper([[0, 0], [between(-1, 1), h * 0.5], [between(-2, 2), h]], PEN * 1.3, 1, 0.3);
		for (const [t, s] of [[0.36, 1], [0.48, -1], [0.62, 1], [0.72, -1]]) p.taper([[0, h * t], [s * h * 0.17, h * (t + 0.13)], [s * h * between(0.18, 0.3), h * (t + 0.3)]], FINE, 1, 0.4);
	},
};

// --- yapılar (yerleşim çizimleri): x, y = tabanın sol altı
function house(p, x, y, w, h, side = 0.9) { // önden üçgen alınlık, sağda yan duvar ve çatı
	const roof = h * 0.62, s = w * side;
	p.shape([[x, y], [x + w + s, y], [x + w + s, y + h], [x, y + h]], 0);
	p.shape([[x + w / 2, y + h + roof], [x + w / 2 + s, y + h + roof], [x + w + s, y + h], [x + w, y + h]], PEN * 0.9);
	p.shape([[x, y], [x + w, y], [x + w, y + h], [x + w / 2, y + h + roof], [x, y + h]], PEN * 0.9);
	p.line([[x + w, y], [x + w + s, y], [x + w + s, y + h]], PEN * 0.9);
	for (let i = 1; i < 5; i++) p.line([[x + w / 2 + s * i / 5, y + h + roof], [x + w + s * i / 5, y + h]], FINE, 0.9);
	p.line([[x + w * 0.42, y], [x + w * 0.42, y + h * 0.5], [x + w * 0.62, y + h * 0.5], [x + w * 0.62, y]], FINE);
}
function spire(p, x, y, w, h, tip, cross = true) { // sivri külahlı kule
	p.shape([[x, y], [x + w, y], [x + w, y + h], [x, y + h]], PEN * 0.95);
	p.shape([[x - w * 0.12, y + h], [x + w * 1.12, y + h], [x + w / 2, y + h + tip]], PEN * 0.95);
	for (let i = 0; i < 4; i++) p.taper([[x + w * (0.58 + i * 0.13), y + h * 0.98], [x + w * (0.58 + i * 0.13), y + h * between(0.1, 0.35)]], FINE * 1.2, 0.95, 0.6);
	p.taper([[x + w * 0.62, y + h + tip * 0.68], [x + w * 0.9, y + h + tip * 0.06]], PEN * 1.4, 1, 0.7);
	p.dot(x + w * 0.32, y + h * 0.72, 1.3);
	if (cross) { p.line([[x + w / 2, y + h + tip], [x + w / 2, y + h + tip + 9]], PEN * 0.9); p.line([[x + w / 2 - 3, y + h + tip + 6], [x + w / 2 + 3, y + h + tip + 6]], PEN * 0.9); }
}
function battlement(p, x, y, w, h, teeth) { // mazgallı sur ya da burç
	const top = [];
	for (let i = 0; i < teeth; i++) { const a = x + w * i / teeth, b = x + w * (i + 0.55) / teeth, c = x + w * (i + 1) / teeth; top.push([a, y + h], [b, y + h], [b, y + h - 4], [i < teeth - 1 ? c : x + w, y + h - 4]); }
	p.shape([[x, y], ...top, [x + w, y]], PEN);
}
const PLACES = { // tür → çizim (ortası yerleşimin merkezi)
	cap(p) {
		battlement(p, -46, 16, 92, 26, 9);
		for (const [x, s] of [[-38, 0.9], [-14, 1], [14, 0.9]]) house(p, x, 26, 15 * s, 13 * s);
		spire(p, -17, 24, 15, 44, 36); spire(p, 5, 24, 15, 44, 36);
		p.shape([[-4, 24], [7, 24], [7, 56], [1.5, 66], [-4, 56]], PEN);
		for (const [x, y, s] of [[-52, -8, 1], [-30, -14, 1.05], [26, -10, 1], [2, 2, 0.9]]) house(p, x, y, 15 * s, 13 * s);
		battlement(p, -66, -30, 132, 20, 13);
		for (const x of [-74, 58]) battlement(p, x, -32, 17, 36, 3);
		battlement(p, -13, -32, 26, 30, 4);
		p.shape([[-6, -32], [6, -32], ...arc(0, -20, 6, 7, 0, Math.PI, 6)], PEN * 0.9, 0.95);
	},
	town(p) {
		for (const [x, y, s] of [[-34, 6, 0.95], [16, 7, 0.95]]) house(p, x, y, 15 * s, 12 * s);
		spire(p, -8, 2, 13, 30, 25);
		for (const [x, y, s] of [[-44, -14, 1], [-18, -19, 1.05], [10, -17, 1], [33, -9, 0.85]]) house(p, x, y, 15 * s, 12 * s);
	},
	village(p) { for (const [x, y, s] of [[-7, 3, 0.95], [-26, -11, 1], [4, -13, 1.05]]) house(p, x, y, 14 * s, 11 * s); },
	estate(p) {
		house(p, -10, -8, 14, 17, 1.5);
		battlement(p, -26, -10, 15, 31, 3);
		for (const [x, y] of [[-15, 2], [2, 5]]) p.dot(x, y, 1.1);
		p.line([[-40, -13], [-28, -14]], FINE); p.line([[30, -13], [42, -14]], FINE);
	},
	abbey(p) { house(p, -6, -13, 15, 15, 1.35); spire(p, -21, -14, 14, 27, 23); },
	light(p) {
		p.shape([[-9, -20], [9, -20], [5.5, 18], [-5.5, 18]], PEN);
		for (const y of [-9, 4]) p.line([[-7.5, y], [7.5, y]], FINE * 1.1);
		p.shape([[-7, 18], [7, 18], [7, 21], [-7, 21]], PEN * 0.9, 0.8);
		p.shape([[-4.5, 21], [4.5, 21], [4.5, 29], [-4.5, 29]], PEN * 0.9);
		p.shape([[-6, 29], [6, 29], [0, 36]], PEN * 0.9, 0.75);
		for (const s of [-1, 1]) for (const a of [-0.32, 0, 0.32]) p.taper([[s * 9, 25 + a * 9], [s * between(19, 25), 25 + a * 26]], PEN, 1, 0.3);
		p.taper([[3, 15], [5, -17]], BOLD, 1, 0.9);
		p.line([[-19, -21], [-9, -19.5], [9, -20.5], [18, -22]], PEN);
	},
	shrine(p) {
		p.shape([[-13, -11], [13, -11], [13, -8], [-13, -8]], PEN * 0.9);
		p.shape([[-10, -8], [10, -8], [10, 6], [0, 15], [-10, 6]], PEN);
		p.shape([[-3.5, -8], [3.5, -8], ...arc(0, 0, 3.5, 4, 0, Math.PI, 5)], PEN * 0.8, 0.95);
		p.line([[0, 15], [0, 25]], PEN); p.line([[-3.6, 21], [3.6, 21]], PEN);
	},
	forest(p) {
		house(p, -13, -10, 13, 9, 1.05);
		p.taper([[7, 6], [9, 12], [6, 17], [9, 23]], PEN, 0.9, 0.4);
	},
};
const ROOM = {cap: 88, town: 62, village: 44, estate: 46, abbey: 38, light: 36, shrine: 32, forest: 34}; // çizimin çevresinde ağaç / dağ çizilmeyen yarıçap (m)

// ============================ çizim
const land = (d) => heightAt(d) > 0;
const step = (name) => console.log(`  ${name}: ${((Date.now() - t0) / 1000).toFixed(1)} sn`);

// 1) Enlem ve boylam çizgileri
for (let lat = -75; lat <= 75; lat += 15) for (const o of lat ? [0] : [-2.6, 2.6]) stroke(Array.from({length: 361}, (_, i) => byAngles(lat * Math.PI / 180 + o / R, i * Math.PI / 180)).map((p, i, l) => p), FINE * 1.1, 0.62);
for (let lon = 0; lon < 360; lon += 15) stroke(Array.from({length: 151}, (_, i) => byAngles((i - 75) * Math.PI / 180, lon * Math.PI / 180)), FINE * 1.1, 0.62);
step('çizgiler');

// 2) Denizin boş yerleri: pusula, gemiler, canavarlar (kıyıdan en uzak noktalar)
const spots = [];
for (let i = 0; i < 5000; i++) {
	const y = 1 - 2 * (i + 0.5) / 5000, r = Math.sqrt(1 - y * y), d = [Math.cos(i * 2.399963) * r, y, Math.sin(i * 2.399963) * r];
	if (Math.abs(latitude(d)) > 1.05 || heightAt(d) > -3) continue;
	const F = frame(d);
	let room = 0;
	for (let m = 30; m <= 460 && !Array.from({length: 20}, (_, a) => at(F, Math.cos(a * Math.PI / 10) * m, Math.sin(a * Math.PI / 10) * m)).some(land); m += 15) room = m;
	spots.push({d, room});
}
spots.sort((a, b) => b.room - a.room);
const used = [];
const openSea = (need, apart = 420) => { const s = spots.find(q => q.room >= need && used.every(u => away(u, q.d) > apart)); if (s) used.push(s.d); return s?.d; };
function compass(d, r) {
	const p = pen(d, 0.15), F = frame(d);
	for (let k = 0; k < 16; k++) { // yön çizgileri: denizde kesik kesik, karaya kadar
		const a = k * Math.PI / 8;
		for (let m = r * 1.2; m < 900; m += 17) { const q = [at(F, Math.sin(a) * m, Math.cos(a) * m), at(F, Math.sin(a) * (m + 10), Math.cos(a) * (m + 10))]; if (q.some(land)) break; stroke(q, FINE * 0.75, 0.5); }
	}
	p.shape(arc(0, 0, r * 0.74, r * 0.74, 0, Math.PI * 2, 48).slice(0, -1), FINE);
	p.line(arc(0, 0, r * 0.68, r * 0.68, 0, Math.PI * 2, 48), PEN);
	for (let k = 0; k < 32; k++) { const a = k * Math.PI / 16; p.line([[Math.sin(a) * r * 0.68, Math.cos(a) * r * 0.68], [Math.sin(a) * r * 0.74, Math.cos(a) * r * 0.74]], FINE); }
	for (const [n, off, len, wide] of [[8, Math.PI / 8, 0.5, 0.1], [4, Math.PI / 4, 0.7, 0.14], [4, 0, 1, 0.16]]) for (let k = 0; k < n; k++) {
		const a = off + k * Math.PI * 2 / n, tip = [Math.sin(a) * r * len, Math.cos(a) * r * len], c = Math.PI / n;
		for (const s of [-1, 1]) p.shape([[0, 0], [Math.sin(a + s * c) * r * wide, Math.cos(a + s * c) * r * wide], tip], FINE, s > 0 ? 0.95 : 0);
	}
	p.shape([[0, r * 1.05], [r * 0.09, r * 1.17], [0, r * 1.4], [-r * 0.09, r * 1.17]], PEN, 0.95); // kuzeyin ucu: zambak
	for (const s of [-1, 1]) p.taper([[s * 2, r * 1.08], [s * r * 0.15, r * 1.14], [s * r * 0.19, r * 1.27], [s * r * 0.12, r * 1.3]], BOLD, 1, 0.4);
}
function ship(d, s, way) {
	const p = pen(d, 0.25), q = (list) => list.map(([x, y]) => [x * s * way, y * s]);
	p.shape(q([[-24, 4], [-20, -7], [16, -7], [25, 6], [17, 3], [-16, 2]]), PEN);
	for (const y of [-1, -4]) p.line(q([[-20, y], [18, y]]), FINE);
	for (const [x, h, w] of [[-10, 36, 13], [7, 43, 15]]) {
		p.line(q([[x, 2], [x, h]]), PEN);
		p.shape(q([[x - w * 0.5, h - 4], [x + w * 0.6, h - 4], [x + w * 1.05, h * 0.55], [x + w * 0.75, h * 0.24], [x - w * 0.55, h * 0.24], [x - w * 0.12, h * 0.56]]), PEN);
		for (const t of [0.3, 0.6]) p.taper(q([[x + w * 0.35, h * (0.86 - t * 0.2)], [x + w * (0.72 - t * 0.15), h * (0.56 - t * 0.2)]]), FINE, 0.9);
		p.shape(q([[x, h], [x + 10, h + 3], [x, h + 6]]), FINE, 0.9);
	}
	for (const [x, y, w] of [[-32, -10, 22], [-4, -12, 28], [22, -9, 18], [-20, -16, 26], [8, -17, 20]]) p.taper(q([[x, y], [x + w / 2, y + 1.4], [x + w, y]]), FINE * 1.2, 0.95, 0.5);
}
function serpent(d, s, way) {
	const p = pen(d, 0.3), q = (list) => list.map(([x, y]) => [x * s * way, y * s]);
	for (const [x, r] of [[-44, 9], [-20, 13], [8, 15]]) { // sudan çıkan kıvrımlar
		p.shape(q([...arc(x, 0, r, r * 1.15, Math.PI, 0, 10), ...arc(x, 0, r * 0.52, r * 0.6, 0, Math.PI, 8)]), PEN);
		for (let i = 1; i < 8; i++) { const a = Math.PI * i / 8; p.taper(q([[x + Math.cos(a) * r, Math.sin(a) * r * 1.15], [x + Math.cos(a) * r * 1.22, Math.sin(a) * r * 1.4]]), PEN, 1, 0.3); p.line(q([[x + Math.cos(a) * r * 0.62, Math.sin(a) * r * 0.7], [x + Math.cos(a) * r * 0.85, Math.sin(a) * r * 0.98]]), FINE, 0.8); }
	}
	p.shape(q([[30, 0], [32, 16], [38, 26], [48, 30], [60, 25], [66, 19], [56, 18], [64, 13], [52, 14], [46, 16], [43, 8], [42, 0]]), PEN); // boyun ve baş
	p.dot(48 * s * way, 25 * s, 1.5 * s); for (const [x, y] of [[33, 18], [35, 24], [40, 29]]) p.taper(q([[x, y], [x - 6, y + 5]]), PEN, 1, 0.3);
	p.shape(q([[-62, 0], [-66, 11], [-76, 17], [-68, 18], [-70, 25], [-60, 15], [-55, 0]]), PEN); // kuyruk
	for (const [x, y, w] of [[-80, -2, 26], [-34, -3, 24], [-8, -3, 24], [20, -3, 30], [48, -5, 22], [-50, -8, 30], [0, -9, 34]]) p.taper(q([[x, y], [x + w / 2, y + 1.5], [x + w, y]]), FINE * 1.2, 0.95, 0.5);
}
const rose = openSea(240, 0);
if (rose) compass(rose, 105);
const second = openSea(210, 1900);
if (second) compass(second, 80);
for (let i = 0; i < 7; i++) { // ikisi de denizin en açık yerlerine, birbirinden uzağa
	const a = openSea(90, 330), way = i % 2 ? 1 : -1;
	if (a) ship(a, between(1.5, 1.9), way);
	const b = i < 5 && openSea(110, 330);
	if (b) serpent(b, between(1.35, 1.7), -way);
}
for (const {d, room} of spots) if (room >= 45 && rnd() < 0.42 && used.every(u => away(u, d) > 150)) { // açık denizde tek tük dalga
	const p = pen(d, 0.2), w = between(11, 19);
	for (const o of [0, w * 0.9]) p.taper([[o - w, 0], [o - w * 0.5, 2.8], [o, 0]], PEN, 0.8, 0.5);
}
step('deniz');

// 3) Kıyı: yükseklik ızgarasında 0 çizgisi (kare kare), uç uca eklenip yumuşatılır; denize doğru yatay dalga çizgileri
const lines = [];
for (let f = 0; f < 6; f++) {
	const h = heights[f], ends = new Map(), key = (p) => p.join();
	const cut = (i0, j0, i1, j1) => { const a = h[j0 * GV + i0], b = h[j1 * GV + i1], t = a / (a - b); return [+(i0 + (i1 - i0) * t).toFixed(4), +(j0 + (j1 - j0) * t).toFixed(4)]; };
	const segments = [];
	for (let j = 0; j < G; j++) for (let i = 0; i < G; i++) {
		const s = [h[j * GV + i] > 0, h[j * GV + i + 1] > 0, h[(j + 1) * GV + i + 1] > 0, h[(j + 1) * GV + i] > 0], c = [];
		if (s[0] !== s[1]) c.push(cut(i, j, i + 1, j));
		if (s[1] !== s[2]) c.push(cut(i + 1, j, i + 1, j + 1));
		if (s[2] !== s[3]) c.push(cut(i, j + 1, i + 1, j + 1));
		if (s[3] !== s[0]) c.push(cut(i, j, i, j + 1));
		for (let k = 0; k + 1 < c.length; k += 2) segments.push([c[k], c[k + 1]]);
	}
	segments.forEach((s, n) => s.forEach(p => { const k = key(p); ends.has(k) ? ends.get(k).push(n) : ends.set(k, [n]); }));
	const seen = new Uint8Array(segments.length);
	const walk = (n, from) => { const out = [from]; let p = from; while (n !== undefined && !seen[n]) { seen[n] = 1; p = key(segments[n][0]) === key(p) ? segments[n][1] : segments[n][0]; out.push(p); n = ends.get(key(p)).find(k => !seen[k]); } return out; };
	for (const [k, list] of ends) if (list.length === 1 && !seen[list[0]]) lines.push([f, walk(list[0], k.split(',').map(Number))]);
	segments.forEach((s, n) => { if (!seen[n]) lines.push([f, walk(n, s[0])]); });
}
let coast = 0;
for (const [f, raw] of lines) {
	let q = raw.map(([i, j]) => gridDir(f, i, j));
	const length = q.reduce((s, p, i) => i ? s + away(p, q[i - 1]) : 0, 0), closed = away(q[0], q[q.length - 1]) < 0.5;
	if (closed && length < 60) continue; // minik göl ve adacıklar
	coast += length;
	for (let k = 0; k < 2; k++) q = q.flatMap((p, i) => i ? [[0.25, 0.75], [0.75, 0.25]].map(([a]) => unit(p.map((x, c) => q[i - 1][c] * (1 - a) + x * a))) : [p]).concat([q[q.length - 1]]);
	stroke(q, q.map((p, i) => BOLD * (1.7 + 0.5 * Math.sin(i * 0.21) + 0.3 * Math.sin(i * 0.57 + 2))));
}
for (let row = 0, lat = -1.42; lat < 1.42; lat += 6.4 / R, row++) { // enlem boyunca yürü, karadan denize geçilen yerde tara
	const wide = Math.cos(lat) * R, n = Math.floor(Math.PI * 2 * wide / 2.5), sea = Array.from({length: n}, (_, i) => heightAt(byAngles(lat, i / n * Math.PI * 2)) < 0);
	for (let i = 0; i < n; i++) for (const s of [1, -1]) {
		if (sea[i] || !sea[(i + s + n) % n]) continue;
		const wave = 0.5 + 0.5 * Math.sin(row * 0.9 + Math.sin(row * 0.23) * 3), reach = Math.round((14 + 46 * wave * between(0.4, 1) + 12 * rnd()) / 2.5);
		let last = 2; while (last < reach && sea[(i + s * (last + 2) + n * 2) % n]) last++;
		if (last < 4) continue;
		const list = []; for (let k = 2; k <= last; k += 3) list.push(byAngles(lat + between(-0.3, 0.3) / R, (i + s * k) / n * Math.PI * 2));
		if (list.length > 1) stroke(list, list.map((_, k) => FINE * 1.35 * (1 - 0.6 * k / (list.length - 1))), 0.95);
	}
}
step(`kıyı (${Math.round(coast / 1000)} km)`);

// 4) Yollar (editörün genSettlements'ındaki gibi en yakın iki komşu; hikâyenin yolları EXTRA)
const EXTRA = [['Coldharbour', 'Sessizlik Manastırı'], ['Sessizlik Manastırı', 'Son Işık Feneri'], ['Sisli Koy Feneri', 'Nettlecombe'], ['St. Aldric Manastırı', 'Coldharbour']];
const nodes = regions.filter(r => ['cap', 'town', 'village', 'estate'].includes(r.k)), pairs = new Map();
for (const a of nodes) for (const b of nodes.filter(q => q !== a).sort((p, q) => away(a.d, p.d) - away(a.d, q.d)).slice(0, 2)) if (away(a.d, b.d) < 840) pairs.set([a.n, b.n].sort().join('|'), [a, b]);
for (const [a, b] of EXTRA) pairs.set([a, b].sort().join('|'), [a, b].map(n => regions.find(r => r.n === n)));
const roads = [];
for (const [a, b] of pairs.values()) {
	const n = Math.ceil(away(a.d, b.d) / 4), side = unit(cross(a.d, b.d)), bend = between(-1, 1) * 9, q = [];
	let wet = 0;
	for (let i = 0; i <= n; i++) { const t = i / n, w = Math.sin(t * Math.PI), o = (bend * w + Math.sin(t * n * 0.16) * 3.2 * w) / R, p = unit(a.d.map((x, k) => x * (1 - t) + b.d[k] * t)); q.push(unit(p.map((x, k) => x + side[k] * o))); if (heightAt(p) < 0.5) wet++; }
	if (wet <= n * 0.06) roads.push(q);
}
const roadCells = new Map(); // yola yakınlık sorusu için kaba ızgara
const cell = (d) => d.map(x => Math.floor(x * R / 30)).join();
for (const q of roads) for (const p of q) { const k = cell(p); roadCells.has(k) ? roadCells.get(k).push(p) : roadCells.set(k, [p]); }
const nearRoad = (d, m) => { const c = d.map(x => Math.floor(x * R / 30)); for (let i = -1; i < 2; i++) for (let j = -1; j < 2; j++) for (let k = -1; k < 2; k++) for (const p of roadCells.get([c[0] + i, c[1] + j, c[2] + k].join()) ?? []) if (away(p, d) < m) return true; return false; };

// 5) Dağlar, tepeler, ağaçlar: yerleri seçilir, sonra kuzeyden güneye çizilir (öndeki arkadakini örter)
const items = [], taken = new Map();
const roomy = (d, m, layer) => { // aynı türden bir çizime m'den yakın mı
	const size = 90, c = d.map(x => Math.floor(x * R / size)), near = [];
	for (let i = -1; i < 2; i++) for (let j = -1; j < 2; j++) for (let k = -1; k < 2; k++) near.push(...(taken.get(layer + [c[0] + i, c[1] + j, c[2] + k].join()) ?? []));
	if (near.some(([p, r]) => away(p, d) < Math.min(size, (m + r) / 2))) return false;
	const key = layer + c.join(); taken.has(key) ? taken.get(key).push([d, m]) : taken.set(key, [[d, m]]);
	return true;
};
const nearPlace = (d, k = 1) => regions.some(r => away(r.d, d) < ROOM[r.k] * k);
const peaks = [];
for (let f = 0; f < 6; f++) for (let j = 2; j < G; j += 3) for (let i = 2; i < G; i += 3) peaks.push([heights[f][j * GV + i] + rnd() * 7, gridDir(f, i, j)]);
peaks.sort((a, b) => b[0] - a[0]); // önce en yüksekler yerini alır
let mountains = 0, hills = 0, trees = 0;
for (const [h, d] of peaks) {
	if (h < 21) break;
	if (h >= 40) {
		const w = clamp(36 + (h - 40) * 1.35, 36, 118) * between(0.8, 1.15);
		if (nearPlace(d, 0.95) || !roomy(d, w * 0.72, 'm')) continue;
		const base = at(frame(d), 0, -w * 0.3);
		if (nearRoad(at(frame(d), 0, w * 0.2), w * 0.36)) continue;
		items.push([latitude(base), () => mountain(base, w, w * between(0.82, 1.02))]); mountains++;
	} else if (rnd() < 0.55) {
		const w = between(24, 38);
		if ([KIND.o, KIND.k].includes(typeAt(d)) || nearPlace(d) || nearRoad(d, 20) || !roomy(d, w * 1.25, 'm')) continue;
		items.push([latitude(d), () => hill(d, w, w * between(0.3, 0.42))]); hills++;
	}
}
const decor = readFileSync('godot/planet/planet_decor.bin'), kinds = [];
let o = 4; const kindCount = decor.readInt32LE(o); o += 4;
for (let k = 0; k < kindCount; k++) { const n = decor[o]; kinds.push(decor.subarray(o + 1, o + 1 + n).toString()); o += n + 2; }
o += 4;
const LOOK = {oak: 'round', maple: 'round', birch: 'round', yew: 'pine', bare: 'bare'}, all = [];
while (o < decor.length) { const n = decor.readInt32LE(o); o += 4; for (let i = 0; i < n; i++, o += 50) { const look = LOOK[kinds[decor[o]]]; if (look) all.push([look, unit([0, 1, 2].map(k => decor.readFloatLE(o + 2 + 36 + k * 4))), typeAtSafe(o)]); } }
function typeAtSafe(p) { return typeAt(unit([0, 1, 2].map(k => decor.readFloatLE(p + 2 + 36 + k * 4)))); }
for (let i = all.length - 1; i > 0; i--) { const j = Math.floor(rnd() * (i + 1)); [all[i], all[j]] = [all[j], all[i]]; }
for (const [look, d, type] of all) {
	const wood = type === KIND.o || type === KIND.k; // orman: sık; çayırda tek tük
	if (!wood && rnd() < 0.8) continue;
	if (look === 'bare' && wood && rnd() < 0.55) continue;
	if (nearPlace(d, 0.92) || nearRoad(d, 11) || !roomy(d, wood ? 13.5 : 52, 't')) continue;
	if (!wood && !roomy(d, 24, 'm')) continue;
	const h = between(19, 26) * (look === 'pine' ? 1.12 : 1);
	items.push([latitude(d) + 5 / R, () => TREES[look](at(frame(d), 0, -h * 0.4), h)]); trees++;
}
// Bataklıkta saz, fundada ot, tarlada saban izi
for (let f = 0; f < 6; f++) for (let j = 1; j < G; j += 2) for (let i = 1; i < G; i += 2) {
	const t = types[f][j * GV + i];
	if (![KIND.m, KIND.h, KIND.t].includes(t) || heights[f][j * GV + i] < 0.5 || heights[f][j * GV + i] > 38) continue;
	const d = gridDir(f, i, j);
	if (nearRoad(d, 8) || (t !== KIND.t && nearPlace(d, 0.9)) || !roomy(d, t === KIND.m ? 22 : t === KIND.h ? 27 : 9, 'g')) continue;
	items.push([latitude(d), () => {
		const p = pen(d, 0.2);
		if (t === KIND.t) p.line([[-5, -1.5], [5, 1.5]], FINE, 0.7);
		else if (t === KIND.m) { for (const [x, y] of [[-3, 6], [0, 8.5], [3, 6.5]]) p.taper([[x * 0.4, 0], [x, y]], FINE * 1.2, 1, 0.5); p.line([[-8, -1], [8, -1]], FINE); p.line([[-4, -3.5], [6, -3.5]], FINE, 0.8); }
		else for (const x of [-3.2, 0, 3.2]) p.taper([[x * 0.3, 0], [x, 4.6]], FINE, 0.85, 0.5);
	}]);
}
items.sort((a, b) => b[0] - a[0]);
for (const [, draw] of items) draw();
step(`${mountains} dağ, ${hills} tepe, ${trees} ağaç`);

// 6) Yollar (altlarını biraz açarak kesik çizgi), en üste yerleşimler
for (const q of roads) {
	const free = q.filter(p => !regions.some(r => away(r.d, p) < ROOM[r.k] * 0.62));
	for (let i = 0; i + 2 < free.length; i += 4) { const s = free.slice(i, i + 3); if (away(s[0], s[2]) > 12) continue; stroke(s, 8, 0.75, true); stroke(s, PEN * 1.35); }
}
for (const r of [...regions].sort((a, b) => latitude(b.d) - latitude(a.d))) PLACES[r.k](pen(unit(r.d), 0.35));
step(`${roads.length} yol, ${regions.length} yerleşim`);

// --- yaz: 3 x 2 yüz, tek kanallı PNG
const W = N * 3, raw = Buffer.alloc((W + 1) * N * 2);
for (let f = 0; f < 6; f++) for (let y = 0; y < N; y++) raw.set(faces[f].subarray(y * N, (y + 1) * N), ((f / 3 | 0) * N + y) * (W + 1) + 1 + (f % 3) * N);
const chunk = (type, body) => { const b = Buffer.alloc(12 + body.length); b.writeUInt32BE(body.length, 0); b.write(type, 4, 'latin1'); body.copy(b, 8); b.writeUInt32BE(crc32(b.subarray(4, 8 + body.length)), 8 + body.length); return b; };
const head = Buffer.alloc(13); head.writeUInt32BE(W, 0); head.writeUInt32BE(N * 2, 4); head[8] = 8; head[9] = 0;
mkdirSync('godot/planet/harita', {recursive: true});
const file = Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('IDAT', deflateSync(raw, {level: 9})), chunk('IEND', Buffer.alloc(0))]);
writeFileSync('godot/planet/harita/murekkep.png', file);
console.log(`murekkep.png: ${W} x ${N * 2}, ${(file.length / 1e6).toFixed(1)} MB, ${((Date.now() - t0) / 1000).toFixed(1)} sn`);
