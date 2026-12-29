// Evlerin duvarına tırmanan gül sarmaşığının çizimleri: iki yaprak demeti (dişli gül yaprakları, kıvrılan sülükler) ve iki kırmızı gül.
// Tek görüntü, dört kare: üstte yaprak demetleri, altta güller; sol alt karenin köşesinde dal kabuğu (tools/planet/roses.mjs kullanır).
// Proje kökünden: node tools/textures/make_roses.mjs, sonra node tools/planet/build_buildings.mjs ve godot --headless --path godot --import
// Çıktı: godot/textures/yaprak/gul.png (renk + saydamlık), gul_normal.png
import { mkdirSync, writeFileSync, existsSync } from 'node:fs';
import { png, IMPORT } from './png.mjs';

const SIZE = 1024, CELL = SIZE / 2, BARK = 96;
const out = 'godot/textures/yaprak';
const GREENS = ['#3c5a2a', '#4a6b31', '#2f4c26', '#58763a', '#3f6136'], REDS = [[150, 14, 28], [172, 20, 30]];
const hex = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16));
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t); };
const hash = (x, y) => { const s = Math.sin(x * 127.1 + y * 311.7) * 43758.5453; return s - Math.floor(s); };
function noise(x, y) { const i = Math.floor(x), j = Math.floor(y), f = x - i, g = y - j, u = f * f * (3 - 2 * f), v = g * g * (3 - 2 * g);
	return (hash(i, j) * (1 - u) + hash(i + 1, j) * u) * (1 - v) + (hash(i, j + 1) * (1 - u) + hash(i + 1, j + 1) * u) * v; }
let a0 = 77;
const r = () => { a0 = (a0 + 0x6d2b79f5) | 0; let t = Math.imul(a0 ^ (a0 >>> 15), 1 | a0); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };

const n = SIZE * SIZE, col = new Float32Array(n * 3), alpha = new Float32Array(n), nx = new Float32Array(n), ny = new Float32Array(n);
let clip = [0, 0]; // çizilen karenin köşesi
function paint(x0, x1, y0, y1, pixel) {
	for (let y = Math.max(clip[1] + 3, Math.floor(y0)); y <= Math.min(clip[1] + CELL - 4, y1); y++) for (let x = Math.max(clip[0] + 3, Math.floor(x0)); x <= Math.min(clip[0] + CELL - 4, x1); x++) pixel(x, y, y * SIZE + x);
}
function put(k, cover, color, tx, ty) {
	for (let c = 0; c < 3; c++) col[k * 3 + c] = col[k * 3 + c] * (1 - cover) + color[c] * cover;
	alpha[k] = Math.max(alpha[k], cover);
	nx[k] = nx[k] * (1 - cover) + tx * cover; ny[k] = ny[k] * (1 - cover) + ty * cover;
}
const shade = (k, s) => { for (let c = 0; c < 3; c++) col[k * 3 + c] *= s; };

function leaf(cx, cy, angle, L, bright) {
	const ca = Math.cos(angle), sa = Math.sin(angle), color = hex(GREENS[Math.floor(r() * GREENS.length)]), tx = (r() - 0.5) * 0.8, ty = (r() - 0.5) * 0.8, red = r() < 0.18 ? 0.5 : 0.12;
	const edge = (u, v) => (u < 0 || u > 1 ? -1 : 0.37 * Math.pow(Math.sin(Math.PI * Math.pow(clamp(u), 0.7)), 0.95) * (1 - 0.1 * ((u * 11 - Math.abs(v) * 4 + 100) % 1)) - Math.abs(v));
	for (const pass of [0, 1]) {
		const off = pass ? 0 : L * 0.08;
		paint(cx - L * 1.1, cx + L * 1.1, cy - L * 1.1, cy + L * 1.1 + off, (x, y, k) => {
			const px = (x + 0.5 - cx) / L, py = (y + 0.5 - off - cy) / L, u = px * ca + py * sa, v = py * ca - px * sa, d = edge(u, v);
			if (!pass) { shade(k, 1 - 0.5 * smooth(-0.06, 0.06, d)); return; }
			const cover = clamp(d * L + 0.5);
			if (cover <= 0) return;
			const a = Math.abs(v), vein = Math.max(smooth(0.03, 0.008, a), 0.6 * smooth(0.02, 0, Math.abs(((u * 6 - a * 4.5 + 100) % 1) - 0.5) / 6));
			const light = bright * (0.8 + 0.35 * noise(x * 0.05, y * 0.05)) * (v > 0 ? 1.1 : 0.9), rust = red * smooth(0.06, 0, d);
			const fold = (v > 0 ? 1 : -1) * 0.35 * smooth(0, 0.06, a) - v;
			put(k, cover, [0, 1, 2].map((c) => (color[c] * (1 - rust) + [110, 40, 26][c] * rust) * light * (1 + vein * 0.35)), tx - sa * fold, ty + ca * fold);
		});
	}
}
function line(points, w0, w1, color) {
	const last = points.length - 1;
	points.forEach(([x, y], i) => { const w = w0 + (w1 - w0) * i / last; paint(x - w - 1, x + w + 2, y - w - 1, y + w + 2, (a, b, k) => {
		const d = Math.hypot(a + 0.5 - x, b + 0.5 - y), c = clamp(w - d + 0.5); if (c > 0) put(k, c, color.map((q) => q * (1.15 - 0.4 * d / w)), (a - x) / w * 0.6, (b - y) / w * 0.6); }); });
}
function spray(ci, cj) {
	clip = [ci * CELL, cj * CELL];
	const mx = clip[0] + CELL / 2, my = clip[1] + CELL / 2, turn = r() * 6.28;
	for (let i = 0; i < 9; i++) { const a = r() * 6.28, d = r() * 0.2 * CELL; leaf(mx + Math.cos(a) * d, my + Math.sin(a) * d, a + r() - 0.5, (0.18 + r() * 0.05) * CELL, 0.55); } // alttakiler: koyu
	const COUNT = 5;
	for (let s = 0; s < COUNT; s++) {
		let a = turn + (s + (r() - 0.5) * 0.5) / COUNT * 6.283, x = mx, y = my;
		const bend = (r() - 0.5) * 0.03, long = (0.3 + r() * 0.07) * CELL, points = [];
		for (let i = 0; i < long; i++) { a += bend * 0.45; x += Math.cos(a); y += Math.sin(a); points.push([x, y, a]); }
		line(points, 4.5, 2.5, [72, 66, 36]);
		for (const t of [0.3, 0.62, 0.9]) for (const side of [-1, 1]) { const p = points[Math.floor(t * (points.length - 1))]; leaf(p[0], p[1], p[2] + side * (0.95 + r() * 0.3), (0.165 + r() * 0.04) * CELL * (1.1 - 0.3 * t), 0.75 + t * 0.35 + r() * 0.1); }
		const e = points[points.length - 1]; leaf(e[0], e[1], e[2], (0.14 + r() * 0.02) * CELL, 1.1);
	}
	for (let s = 0; s < 3; s++) { // sülük: ucuna doğru sarılan ince filiz
		let a = turn + (s + 0.5) / 3 * 6.283, x = mx + Math.cos(a) * 0.2 * CELL, y = my + Math.sin(a) * 0.2 * CELL; const points = [], way = r() < 0.5 ? -1 : 1;
		for (let i = 0; i < 300; i++) { a += way * (0.002 + 0.075 * Math.pow(i / 300, 2)); x += Math.cos(a); y += Math.sin(a); points.push([x, y]); }
		line(points, 3.5, 2.2, [96, 112, 52]);
	}
}
function rose(ci, cj, red, open) {
	clip = [ci * CELL, cj * CELL];
	const mx = clip[0] + CELL / 2, my = clip[1] + CELL / 2, R = 214;
	for (let i = 0; i < 5; i++) leaf(mx, my, i / 5 * 6.283 + 0.3, R * 1.06, 0.8); // çanak yaprakları, taçların arasından görünür
	const RINGS = [[0.98, 6], [0.84, 5], [0.68, 5], [0.52, 4], [0.38, 3], [0.26, 3]];
	RINGS.forEach(([reach, count], ring) => {
		const start = r() * 6.28;
		for (let i = 0; i < count; i++) {
			const dir = start + (i + (r() - 0.5) * 0.3) / count * 6.283, ux = Math.cos(dir), uy = Math.sin(dir), far = reach * R * (0.95 + r() * 0.08);
			const half = far * 0.5, wide = far * (0.62 + 0.05 * (6 - count)) * open, seed = r() * 40, tone = 0.92 + r() * 0.16;
			const inside = (x, y) => { // 0 kenarda, 1 ortada
				const px = x + 0.5 - mx, py = y + 0.5 - my, u = (px * ux + py * uy - half) / half, v = (py * ux - px * uy) / wide;
				const wave = 1 + 0.07 * Math.sin(v * 7 + seed) + 0.05 * (noise(v * 4 + seed, seed) - 0.5) - (u > 0 ? 0.1 * Math.exp(-v * v * 30) : 0);
				return [1 - Math.pow(Math.pow(Math.abs(u), 2.4) + Math.pow(Math.abs(v), 2.4), 1 / 2.4) / wave, (u + 1) / 2, v];
			};
			for (const pass of [0, 1]) paint(mx - R - 8, mx + R + 8, my - R - 8, my + R + 8, (x, y, k) => {
				const [d, t, v] = inside(x, y);
				if (!pass) { if (alpha[k] > 0) shade(k, 1 - 0.5 * smooth(-0.22, 0.05, d)); return; }
				const cover = clamp(d * half + 0.5);
				if (cover <= 0) return;
				const lip = smooth(0.14, 0.02, d) * smooth(0.45, 0.8, t), vein = 0.94 + 0.12 * noise(v * 26 + seed, t * 3);
				const light = tone * vein * (0.34 + 0.75 * smooth(0.25, 1, t)) * (1 - 0.05 * ring), tip = lip * 0.55;
				const tilt = 0.9 * (t - 0.45) - lip * 0.9;
				put(k, cover, [red[0] * light + 70 * tip, red[1] * light + 26 * tip, red[2] * light + 30 * tip], ux * tilt - uy * v * 0.4, uy * tilt + ux * v * 0.4);
			});
		}
	});
	const core = 0.15 * R; // ortası: sarılmış taç yaprakları
	paint(mx - core, mx + core, my - core, my + core, (x, y, k) => {
		const px = x + 0.5 - mx, py = y + 0.5 - my, d = Math.hypot(px, py), c = clamp(core - d + 0.5), w = 0.5 + 0.5 * Math.sin(Math.atan2(py, px) + d * 0.55);
		if (c > 0) put(k, c, red.map((q) => q * (0.3 + 0.75 * w)), px / core * 0.5, py / core * 0.5);
	});
}
spray(0, 0); spray(1, 0); rose(0, 1, REDS[0], 1.0); rose(1, 1, REDS[1], 0.9);
for (let y = SIZE - BARK; y < SIZE; y++) for (let x = 0; x < BARK; x++) { // dal kabuğu
	const k = y * SIZE + x, q = 0.65 + 0.6 * noise(x * 0.25, y * 0.05);
	col[k * 3] = 78 * q; col[k * 3 + 1] = 66 * q; col[k * 3 + 2] = 40 * q; alpha[k] = 1; nx[k] = ny[k] = 0;
}

const rgba = Buffer.alloc(n * 4), nor = Buffer.alloc(n * 3);
for (let k = 0; k < n; k++) {
	const a = alpha[k], back = Math.floor(k / SIZE) < CELL ? [52, 78, 38] : [110, 16, 24]; // saydam yerin rengi: küçülünce koyu saçak olmasın
	for (let c = 0; c < 3; c++) rgba[k * 4 + c] = clamp(col[k * 3 + c] + back[c] * (1 - a), 0, 255);
	rgba[k * 4 + 3] = a * 255;
	const l = Math.hypot(nx[k], ny[k], 1);
	nor[k * 3] = (nx[k] / l * 0.5 + 0.5) * 255; nor[k * 3 + 1] = (-ny[k] / l * 0.5 + 0.5) * 255; nor[k * 3 + 2] = (1 / l * 0.5 + 0.5) * 255;
}
mkdirSync(out, { recursive: true });
for (const [file, data, channels] of [['gul.png', rgba, 4], ['gul_normal.png', nor, 3]]) {
	writeFileSync(`${out}/${file}`, png(data, channels, SIZE, SIZE));
	if (!existsSync(`${out}/${file}.import`)) writeFileSync(`${out}/${file}.import`, IMPORT);
}
