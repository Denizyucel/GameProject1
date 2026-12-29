// Mezar taşlarının oymaları: 12 ayrı yazıt (isim, tarihler, kısa bir söz) ve üstlerinde kabartma süs. Taşın kendisi burada değil
// (tools/planet/graves.mjs modeli, "siva" dokusu yüzeyi verir); oyma onun üstüne biner. Hangi mezara hangi yazıtın geleceğini
// planet_surface.gdshader (CARVED) mezarın yerinden seçer: aynı biçimli iki taş yan yana gelse de isimleri başkadır.
// Proje kökünden: node tools/textures/make_graves.mjs   (~3 sn), sonra: godot --headless --path godot --import
// Çıktı: godot/textures/mezar/oyma.png: 4 x 3 göz; kırmızı ve yeşil: oymanın eğimi (normal, OpenGL), mavi: oyuğun kiri (0 düz taş, 1 dip)
// Göz: üst yarısı süs, alt yarısı yazı (kaidelere yalnızca alt yarısı konur).
import { mkdirSync, writeFileSync, existsSync } from 'node:fs';
import { png, IMPORT } from './png.mjs';

const W = 512, H = 682, COLS = 4, ROWS = 3;
// [süs, ad, soyad, tarihler, söz]
const STONES = [
	['kurukafa', 'ELIZA', 'THORNE', '1789 - 1836', 'MEMENTO MORI'], ['hac', 'THOMAS', 'ASHBY', '1761 - 1824', 'REQUIESCAT'],
	['vazo', 'MARGARET', 'HOLLOW', '1802 - 1833', 'IN PACE'], ['kum', 'JOHN', 'CALDER', '1770 - 1831', 'TEMPUS FUGIT'],
	['gul', 'ROSE', 'WHITLOCK', '1815 - 1829', 'SLEEP WELL'], ['sogut', 'EDMUND', 'GRAVES', '1748 - 1819', 'DUST TO DUST'],
	['hac', 'AGNES', 'MORROW', '1793 - 1827', 'AT REST'], ['kurukafa', 'SILAS', 'CROWE', '1755 - 1812', 'AS I AM NOW'],
	['kum', 'HESTER', 'VALE', '1780 - 1834', 'VITA BREVIS'], ['vazo', 'WILLIAM', 'PIKE', '1766 - 1830', 'BELOVED'],
	['sogut', 'CLARA', 'FENWICK', '1808 - 1832', 'TOO SOON'], ['gul', 'IVY', 'BLACKWOOD', '1811 - 1835', 'REMEMBER ME'],
];

const arc = (cx, cy, rx, ry, a, b, n = 10) => Array.from({ length: n + 1 }, (_, i) => { const t = (a + (b - a) * i / n) * Math.PI / 180; return [cx + rx * Math.cos(t), cy + ry * Math.sin(t)]; });
// Harfler: [en, çizgiler...]; y: 0 taban, 1 tepe
const LETTERS = {
	A: [0.8, [[0, 0], [0.4, 1], [0.8, 0]], [[0.15, 0.36], [0.65, 0.36]]], B: [0.62, [[0, 0], [0, 1], [0.32, 1], ...arc(0.32, 0.77, 0.22, 0.23, 90, -90), [0, 0.54]], [[0.3, 0.54], ...arc(0.33, 0.27, 0.28, 0.27, 90, -90), [0, 0]]],
	C: [0.76, arc(0.43, 0.5, 0.43, 0.5, 48, 312, 16)], D: [0.76, [[0, 0], [0, 1], [0.28, 1], ...arc(0.28, 0.5, 0.47, 0.5, 90, -90), [0, 0]]],
	E: [0.55, [[0.55, 1], [0, 1], [0, 0], [0.55, 0]], [[0, 0.52], [0.42, 0.52]]], F: [0.52, [[0.52, 1], [0, 1], [0, 0]], [[0, 0.52], [0.4, 0.52]]],
	G: [0.8, [...arc(0.43, 0.5, 0.43, 0.5, 48, 325, 16), [0.78, 0.45], [0.52, 0.45]]], H: [0.74, [[0, 0], [0, 1]], [[0.74, 0], [0.74, 1]], [[0, 0.52], [0.74, 0.52]]],
	I: [0.06, [[0.03, 0], [0.03, 1]]], J: [0.4, [[0.36, 1], [0.36, 0.25], ...arc(0.14, 0.22, 0.22, 0.22, 0, -130, 6)]], K: [0.68, [[0, 0], [0, 1]], [[0.62, 1], [0, 0.42]], [[0.2, 0.6], [0.68, 0]]],
	L: [0.54, [[0, 1], [0, 0], [0.54, 0]]], M: [0.92, [[0, 0], [0.1, 1], [0.46, 0.18], [0.82, 1], [0.92, 0]]], N: [0.76, [[0, 0], [0, 1], [0.76, 0], [0.76, 1]]],
	O: [0.88, arc(0.44, 0.5, 0.44, 0.5, 90, 450, 24)], P: [0.58, [[0, 0], [0, 1], [0.3, 1], ...arc(0.3, 0.73, 0.27, 0.27, 90, -90), [0, 0.46]]],
	Q: [0.88, arc(0.44, 0.5, 0.44, 0.5, 90, 450, 24), [[0.5, 0.24], [0.9, -0.12]]], R: [0.66, [[0, 0], [0, 1], [0.3, 1], ...arc(0.3, 0.75, 0.25, 0.25, 90, -90), [0, 0.5]], [[0.28, 0.5], [0.66, 0]]],
	S: [0.54, [...arc(0.28, 0.75, 0.24, 0.25, 35, 230, 10), ...arc(0.27, 0.26, 0.27, 0.26, 60, -145, 10)]], T: [0.7, [[0, 1], [0.7, 1]], [[0.35, 1], [0.35, 0]]],
	U: [0.72, [[0, 1], [0, 0.34], ...arc(0.36, 0.34, 0.36, 0.34, 180, 360, 12), [0.72, 1]]], V: [0.78, [[0, 1], [0.39, 0], [0.78, 1]]], W: [1.12, [[0, 1], [0.28, 0], [0.56, 0.9], [0.84, 0], [1.12, 1]]],
	X: [0.7, [[0, 0], [0.7, 1]], [[0, 1], [0.7, 0]]], Y: [0.72, [[0, 1], [0.36, 0.48], [0.72, 1]], [[0.36, 0.48], [0.36, 0]]], Z: [0.64, [[0.02, 1], [0.62, 1], [0, 0], [0.64, 0]]],
	0: [0.6, arc(0.3, 0.5, 0.3, 0.5, 90, 450, 20)], 1: [0.22, [[0, 0.82], [0.16, 1], [0.16, 0]]], 2: [0.54, [...arc(0.27, 0.73, 0.26, 0.27, 165, -30, 10), [0, 0], [0.54, 0]]],
	3: [0.5, [...arc(0.23, 0.77, 0.22, 0.23, 150, -80, 9), ...arc(0.23, 0.27, 0.27, 0.27, 80, -150, 10)]], 4: [0.62, [[0.46, 0], [0.46, 1], [0, 0.3], [0.62, 0.3]]],
	5: [0.52, [[0.48, 1], [0.1, 1], [0.06, 0.58], ...arc(0.23, 0.32, 0.28, 0.32, 110, -145, 10)]], 6: [0.58, [[0.44, 1], [0.1, 0.52], ...arc(0.29, 0.29, 0.28, 0.29, 150, -210, 18)]],
	7: [0.54, [[0, 1], [0.54, 1], [0.16, 0]]], 8: [0.54, arc(0.27, 0.76, 0.21, 0.24, -90, 270, 16), arc(0.27, 0.26, 0.27, 0.26, 90, 450, 18)], 9: [0.58, [[0.14, 0], [0.48, 0.48], ...arc(0.29, 0.71, 0.28, 0.29, -30, 330, 18)]],
	'-': [0.3, [[0, 0.5], [0.3, 0.5]]], ' ': [0.34],
};

function rng(seed) { let a = seed >>> 0; return () => { a = (a + 0x6d2b79f5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), smooth = (a, b, x) => { const t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t); };
const hash = (x, y) => { const s = Math.sin(x * 127.1 + y * 311.7) * 43758.5453; return s - Math.floor(s); };
function noise(x, y) { const i = Math.floor(x), j = Math.floor(y), f = x - i, g = y - j, u = f * f * (3 - 2 * f), v = g * g * (3 - 2 * g); return (hash(i, j) * (1 - u) + hash(i + 1, j) * u) * (1 - v) + (hash(i, j + 1) * (1 - u) + hash(i + 1, j + 1) * u) * v; }

// Yükseklik tahtası (piksel): + kabartma, - oyuk
class Relief {
	constructor() { this.h = new Float32Array(W * H); }
	each(x0, y0, x1, y1, f) { for (let y = Math.max(0, Math.floor(y0)); y <= Math.min(H - 1, y1); y++) for (let x = Math.max(0, Math.floor(x0)); x <= Math.min(W - 1, x1); x++) this.h[y * W + x] = f(this.h[y * W + x], x, y); }
	// Çizgi: width(t) yarı en; depth < 0 V kesitli oyuk, > 0 yuvarlak kabartma. Aynı çizginin parçaları birbirini derinleştirmez
	line(pts, width, depth) {
		const len = [0]; for (let i = 1; i < pts.length; i++) len.push(len[i - 1] + Math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]));
		const best = new Map(), total = len.at(-1);
		for (let i = 1; i < pts.length; i++) {
			const [ax, ay] = pts[i - 1], [bx, by] = pts[i], dx = bx - ax, dy = by - ay, l2 = dx * dx + dy * dy || 1, m = 20;
			for (let y = Math.max(0, Math.floor(Math.min(ay, by) - m)); y <= Math.min(H - 1, Math.max(ay, by) + m); y++) for (let x = Math.max(0, Math.floor(Math.min(ax, bx) - m)); x <= Math.min(W - 1, Math.max(ax, bx) + m); x++) {
				const t = clamp(((x - ax) * dx + (y - ay) * dy) / l2), d = Math.hypot(x - ax - t * dx, y - ay - t * dy), w = width(len[i - 1] + t * (len[i] - len[i - 1]), total, Math.abs(dy) / Math.sqrt(l2)), v = 1 - d / w;
				if (v > 0 && v > (best.get(y * W + x) ?? 0)) best.set(y * W + x, v);
			}
		}
		for (const [k, v] of best) this.h[k] = depth < 0 ? Math.min(this.h[k], this.h[k] * 0.3 + depth * v) : Math.max(this.h[k], depth * Math.sqrt(1 - (1 - v) * (1 - v)));
	}
	dome(cx, cy, rx, ry, height, power = 0.5) { this.each(cx - rx, cy - ry, cx + rx, cy + ry, (h, x, y) => { const d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2; return d >= 1 ? h : height < 0 ? Math.min(h, h + height * Math.pow(1 - d, power)) : Math.max(h, height * Math.pow(1 - d, power)); }); }
	sink(cx, cy, r, depth) { this.each(cx - r - 8, cy - r - 8, cx + r + 8, cy + r + 8, (h, x, y) => h - depth * smooth(4, -4, Math.hypot(x - cx, y - cy) - r)); } // madalyon: çevresi hafif çukur
	text(str, cy, size, limit = W * 0.86) {
		let w = -0.16; for (const c of str) w += LETTERS[c][0] + 0.2;
		const s = Math.min(size, limit / w); let x = W / 2 - w * s / 2 - 0.02 * s;
		for (const c of str) {
			const [adv, ...lines] = LETTERS[c];
			for (const l of lines) this.line(l.map(([a, b]) => [x + a * s, cy + s / 2 - b * s]), (at, total, up) => s * (0.055 + 0.035 * up) * (1 + 0.75 * Math.exp(-Math.min(at, total - at) / (s * 0.09))), -s * 0.13); // uçları açılan, dikeyi kalın çizgi
			x += (adv + 0.2) * s;
		}
	}
}
const ORNAMENTS = {
	kurukafa(g, x, y) { // kanatlı kurukafa: eski mezar taşlarının ölüm simgesi
		for (const s of [-1, 1]) for (let i = 0; i < 6; i++) { const a = 0.55 - i * 0.24, L = 178 - i * 17; g.line(Array.from({ length: 9 }, (_, q) => { const t = q / 8; return [x + s * (38 + L * t * Math.cos(a * (1 - t * 0.5))), y - 18 + i * 13 - L * t * Math.sin(a) * (0.65 - 0.4 * t) + 26 * t * t]; }), (at, total) => 11 * (1 - 0.55 * at / total), 7 + i * 0.8); }
		g.dome(x, y - 12, 52, 56, 17, 0.55); g.dome(x, y + 38, 31, 32, 13, 0.5);
		for (const s of [-1, 1]) g.dome(x + s * 21, y - 6, 15, 17, -17, 0.6);
		g.line([[x, y + 14], [x - 6, y + 30], [x + 6, y + 30], [x, y + 14]], () => 6, -10);
		for (let i = -2; i <= 2; i++) g.line([[x + i * 9, y + 42], [x + i * 9, y + 60]], () => 2.6, -7);
		g.line([[x - 24, y + 50], [x + 24, y + 50]], () => 2.6, -6);
	},
	hac(g, x, y) {
		g.sink(x, y, 112, 6);
		const arm = (a) => { const c = Math.cos(a), s = Math.sin(a); g.line([[x, y], [x + c * 82, y + s * 82]], (at, t) => 15 + 9 * smooth(0.5, 1, at / t), 9); for (const o of [-0.5, 0.5]) g.dome(x + Math.cos(a + o) * 84, y + Math.sin(a + o) * 84, 13, 13, 9); g.dome(x + c * 98, y + s * 98, 13, 13, 9); };
		for (let i = 0; i < 4; i++) arm(i * Math.PI / 2);
		g.dome(x, y, 27, 27, 15); g.line(arc(x, y, 52, 52, 0, 360, 40), () => 7, 6);
	},
	vazo(g, x, y) { // örtülü kül vazosu
		g.dome(x, y - 14, 56, 52, 15, 0.45); g.line([[x, y + 30], [x, y + 72]], (at, t) => 11 + 20 * Math.pow(at / t, 3), 9); g.line([[x - 34, y + 82], [x + 34, y + 82]], () => 11, 9);
		g.line([[x - 44, y - 62], [x + 44, y - 62]], () => 10, 10); g.dome(x, y - 80, 28, 24, 11); g.dome(x, y - 106, 9, 11, 9);
		for (const s of [-1, 1]) { g.line(arc(x + s * 58, y - 30, 24, 30, 90, s > 0 ? -110 : 290, 14), () => 6, 7); g.line([[x + s * 40, y - 60], [x + s * 74, y - 30], [x + s * 78, y + 24], [x + s * 66, y + 66]], (at, t) => 9 * (1 - 0.4 * at / t), 7); }
		for (let i = -2; i <= 2; i++) g.line([[x + i * 13, y - 48], [x + i * 19, y - 14], [x + i * 9, y + 26]], () => 2.6, -5);
	},
	kum(g, x, y) { // kum saati, iki yanında kanat
		for (const s of [-1, 1]) for (let i = 0; i < 4; i++) g.line(Array.from({ length: 7 }, (_, q) => { const t = q / 6; return [x + s * (50 + (120 - i * 18) * t), y - 26 + i * 17 - 44 * t * (1 - t * 0.55)]; }), (at, t) => 10 * (1 - 0.5 * at / t), 7);
		for (const s of [-1, 1]) { g.line([[x - 48, y + s * 78], [x + 48, y + s * 78]], () => 10, 12); g.dome(x, y + s * 40, 38, 40, 14, 0.45); g.line([[x + s * 44, y - 72], [x + s * 44, y + 72]], () => 5, 8); }
		g.dome(x, y + 60, 26, 16, -5); g.line([[x, y - 20], [x, y + 50]], () => 2.4, -6);
	},
	gul(g, x, y) {
		g.line([[x + 4, y + 40], [x - 8, y + 80], [x + 6, y + 112]], () => 5, 7);
		for (const [s, yy] of [[-1, 78], [1, 60]]) { g.line([[x, y + yy + 6], [x + s * 34, y + yy - 10], [x + s * 66, y + yy - 6]], (at, t) => 4 + 15 * Math.sin(Math.PI * clamp(at / t)), 8); g.line([[x + s * 8, y + yy + 2], [x + s * 60, y + yy - 7]], () => 2.2, -5); }
		for (let i = 0; i < 5; i++) { const a = i * 1.2566 + 0.3; g.dome(x + Math.cos(a) * 40, y - 14 + Math.sin(a) * 38, 36, 34, 9); }
		for (let i = 0; i < 5; i++) { const a = i * 1.2566 + 0.9; g.dome(x + Math.cos(a) * 19, y - 14 + Math.sin(a) * 18, 25, 24, 13); }
		g.line(Array.from({ length: 30 }, (_, i) => [x + Math.cos(i * 0.5) * (2 + i * 1.1), y - 14 + Math.sin(i * 0.5) * (2 + i * 1.1)]), () => 2.8, -7);
		for (let i = 0; i < 5; i++) { const a = i * 1.2566 - 0.3; g.line([[x + Math.cos(a) * 34, y - 14 + Math.sin(a) * 32], [x + Math.cos(a) * 66, y - 14 + Math.sin(a) * 62]], () => 2.6, -7); }
	},
	sogut(g, x, y) { // ağlayan söğüt
		g.line([[x - 6, y + 104], [x + 2, y + 50], [x - 2, y - 10], [x + 4, y - 60]], (at, t) => 13 - 7 * at / t, 10);
		for (const s of [-1, 1]) for (let i = 0; i < 6; i++) { const reach = 22 + i * 22, top = y - 84 + i * 7; g.line(Array.from({ length: 10 }, (_, q) => { const t = q / 9; return [x + s * reach * Math.sin(Math.min(1, t * 1.7) * Math.PI / 2), top + 26 - 30 * Math.sin(Math.min(1, t * 1.7) * Math.PI / 2) + Math.pow(t, 1.8) * (150 - i * 9)]; }), (at) => 5.4 + 1.8 * Math.sin(at * 0.42), 7); }
		g.line([[x - 96, y + 112], [x + 96, y + 112]], () => 7, 6);
	},
};

const t0 = Date.now(), rgb = Buffer.alloc(W * COLS * H * ROWS * 3);
STONES.forEach(([ornament, first, last, dates, words], n) => {
	const g = new Relief(), r = rng(n * 97 + 3);
	ORNAMENTS[ornament](g, W / 2, H * 0.235);
	g.text(first, H * 0.5, 62); g.text(last, H * 0.612, 62); g.text(dates, H * 0.722, 44, W * 0.72); g.text(words, H * 0.835, 36, W * 0.74);
	g.line([[W * 0.3, H * 0.905], [W * 0.7, H * 0.905]], (at, t) => 5 * Math.sin(Math.PI * clamp(at / t, 0.04, 0.96)) + 1, -5);
	// Aşınma: yağmur ve don oymayı yer yer siler; küçük çukurlar ve bir çatlak
	const ox = r() * 50, oy = r() * 50, h = g.h, crack = [[r() * W, 0]];
	for (let i = 1; i <= 9; i++) crack.push([clamp(crack[i - 1][0] + (r() - 0.5) * 90, 6, W - 6), i / 9 * H * (0.5 + 0.5 * (n % 3 === 0))]);
	for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
		const k = y * W + x, worn = smooth(0.8, 0.45, noise(x / 95 + ox, y / 95 + oy) * 0.7 + noise(x / 30 + oy, y / 30 + ox) * 0.3);
		h[k] = h[k] * (0.32 + 0.68 * worn) + (noise(x / 7 + ox, y / 7) - 0.5) * 0.5;
	}
	for (let i = 0; i < 70; i++) { const q = 2 + 5 * r() * r(); g.dome(r() * W, r() * H, q, q * (0.7 + 0.6 * r()), -2.6); }
	if (n % 2 === 0) g.line(crack, (at) => 2 + 1.6 * noise(at / 14, n), -5);
	// Oyuğun dibi: çevresinden ne kadar alçak (iki kez kutu bulanıklığı)
	const blur = (src, q) => { const mid = new Float32Array(W * H), out = new Float32Array(W * H); for (const [a, b, dx] of [[src, mid, 1], [mid, out, 0]]) for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { let s = 0; for (let o = -q; o <= q; o++) s += a[clamp(y + (dx ? 0 : o), 0, H - 1) * W + clamp(x + (dx ? o : 0), 0, W - 1)]; b[y * W + x] = s / (2 * q + 1); } return out; };
	const near = blur(h, 4), wide = blur(h, 11), cx = n % COLS * W, cy = Math.floor(n / COLS) * H;
	for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
		const k = y * W + x, edge = Math.min(x, y, W - 1 - x, H - 1 - y), fade = smooth(2, 26, edge); // gözlerin kenarı düz: komşusu sızmasın
		const dx = (h[y * W + Math.min(W - 1, x + 1)] - h[y * W + Math.max(0, x - 1)]) * 0.5 * fade, dy = (h[Math.min(H - 1, y + 1) * W + x] - h[Math.max(0, y - 1) * W + x]) * 0.5 * fade, l = Math.hypot(dx, dy, 1), o = ((cy + y) * W * COLS + cx + x) * 3;
		rgb[o] = (-dx / l * 0.5 + 0.5) * 255; rgb[o + 1] = (dy / l * 0.5 + 0.5) * 255;
		rgb[o + 2] = clamp(((near[k] - h[k]) * 0.13 + (wide[k] - h[k]) * 0.1) * fade) * 255;
	}
});
const out = 'godot/textures/mezar';
mkdirSync(out, { recursive: true });
writeFileSync(`${out}/oyma.png`, png(rgb, 3, W * COLS, H * ROWS));
if (!existsSync(`${out}/oyma.png.import`)) writeFileSync(`${out}/oyma.png.import`, IMPORT);
console.log(`oyma.png: ${STONES.length} yazıt, ${W * COLS} x ${H * ROWS}, ${Date.now() - t0} ms`);
