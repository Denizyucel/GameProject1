// Ağaç ve çalıların yaprak kartlarını çizer (editörün 256 px'lik düz elips yapraklarının yerine): meşe (loplu), akçaağaç
// (beş parmaklı), huş / kayın (sivri, dişli), porsuk (iğneli sürgün). Her yaprağın damarı, kenarı kuruyan rengi, kendi
// eğimi (normal haritası) ve altta kalana düşen gölgesi var. Gerekenler: yalnızca Node (PNG'yi zlib ile yazar).
// lf*: ortadan dışa saçılan demet (çalı, çit, yerdeki yaprak). dl*: sürgün: sapı kartın altından girer, yapraklar iki yana dizilir
// (ağaçlar, tools/planet/trees.mjs; dlBare çıplak ince dal, dlFern eğreltiotu). husKabuk: huşun gövdesi.
// Proje kökünden: node tools/textures/make_leaves.mjs   (~4 sn; her yaprak türü ayrı süreçte), sonra: godot --headless --path godot --import
// Çıktı: godot/textures/yaprak/<malzeme adı>.png (renk + saydamlık) ve <ad>_normal.png (OpenGL). Malzeme adları editörün
// MATS anahtarları (lfOak ...); oyunda planet_materials.gd takar.
import { mkdirSync, writeFileSync, existsSync } from 'node:fs';
import { spawn } from 'node:child_process';
import { png, IMPORT } from './png.mjs';

const SIZE = 1024;
const out = 'godot/textures/yaprak';
// Renkler sonbahar paleti (editörünkinin solgunlaştırılmışı: gotik hava)
const LEAVES = {
	lfOak: { shape: 'oak', count: 230, len: [0.075, 0.12], colors: ['#a4551f', '#bd7a2e', '#7d4520', '#96642a', '#b38a38', '#6d5324'] },
	lfOak2: { shape: 'oak', count: 230, len: [0.075, 0.12], colors: ['#8a6328', '#b08a34', '#665624', '#9c6e2c', '#5d5a28'] },
	lfMaple: { shape: 'maple', count: 190, len: [0.085, 0.135], colors: ['#99281b', '#b73d20', '#c25c2b', '#7a1d17', '#ad4b1e', '#8a3418'] },
	lfBirch: { shape: 'birch', count: 260, len: [0.055, 0.085], colors: ['#bd932b', '#cfae47', '#a87c24', '#d3b866', '#977428', '#8c8433'] },
	lfYew: { shape: 'yew', count: 120, len: [0.12, 0.2], colors: ['#25351f', '#314527', '#1d2b1a', '#3d5030'] },
	lfBush: { shape: 'birch', count: 260, len: [0.06, 0.1], colors: ['#7b3522', '#94682b', '#6a291d', '#a55b25', '#5c4a24'] },
	lfBeech: { shape: 'birch', count: 260, len: [0.065, 0.105], colors: ['#7a4725', '#935632', '#61351d', '#a16d38'] },
	lfDead: { shape: 'oak', count: 200, len: [0.08, 0.13], colors: ['#5f4329', '#6e5132', '#513621', '#7d5c36'] },
	dlOak: { spray: true, shape: 'oak', count: 150, len: [0.12, 0.18], colors: ['#a4551f', '#b9742c', '#7d4520', '#96642a', '#ad8236', '#6d5324'] },
	dlOak2: { spray: true, shape: 'oak', count: 140, len: [0.12, 0.18], colors: ['#8a6328', '#a68233', '#665624', '#94692b', '#5d5a28', '#7a4a22'] },
	dlMaple: { spray: true, shape: 'maple', count: 105, len: [0.14, 0.21], colors: ['#99281b', '#b23b1f', '#b9562a', '#7a1d17', '#a5461d', '#8a3418'] },
	dlBirch: { spray: true, shape: 'birch', count: 170, len: [0.085, 0.125], colors: ['#b98f2b', '#c9a843', '#a57923', '#cdb060', '#957228', '#8c8433'] },
	dlYew: { spray: true, shape: 'yew', count: 60, len: [0.16, 0.24], colors: ['#25351f', '#314527', '#1d2b1a', '#3d5030'] },
	dlBare: { spray: true, shape: 'bare', count: 0, len: [0, 0], colors: ['#5b4a3c'] },
	dlBush: { spray: true, shape: 'birch', count: 210, len: [0.07, 0.11], berries: 26, colors: ['#6b4224', '#7a5a2b', '#5a3420', '#80582c', '#57492a', '#6a5a2e', '#4f4a28'] }, // çalı: kuşburnu taneli
	dlBeech: { spray: true, shape: 'birch', count: 165, len: [0.085, 0.13], colors: ['#7a4725', '#8c5430', '#61351d', '#966536', '#6d4a26'] },
	dlFern: { spray: true, shape: 'fern', count: 0, len: [0, 0], colors: ['#6f5a24', '#8a6a2a', '#5f4a20', '#73702f', '#94602a'] },
};

function rng(seed) { let a = seed >>> 0; return () => { a = (a + 0x6d2b79f5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }
const hex = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16));
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t); };
const hash = (x, y) => { const s = Math.sin(x * 127.1 + y * 311.7) * 43758.5453; return s - Math.floor(s); };
function noise(x, y) { const i = Math.floor(x), j = Math.floor(y), f = x - i, g = y - j, u = f * f * (3 - 2 * f), v = g * g * (3 - 2 * g);
	return (hash(i, j) * (1 - u) + hash(i + 1, j) * u) * (1 - v) + (hash(i, j + 1) * (1 - u) + hash(i + 1, j + 1) * u) * v; }

// Yaprak biçimleri: (u: sap 0 → uç 1, v: yana, yaprak boyuna göre) → [kenardan içeri uzaklık (>0 içerde), damar (0..1)]
const SHAPES = {
	oak(u, v) {
		const a = Math.abs(v);
		const lobes = 0.5 + 0.5 * Math.cos((u * 4.6 - a * 0.9 + 0.1) * Math.PI * 2);
		const w = 0.31 * Math.pow(Math.sin(Math.PI * clamp(Math.pow(u, 0.75))), 0.75) * (0.52 + 0.48 * lobes);
		const side = smooth(0.03, 0.0, Math.abs(((u * 4.6 - a * 2.4 + 100.1) % 1) - 0.0) / 4.6) * smooth(0.28, 0.1, a);
		return [u < 0 || u > 1 ? -1 : w - a, Math.max(smooth(0.014, 0.004, a), side * 0.6)];
	},
	birch(u, v) {
		const a = Math.abs(v);
		const teeth = 1 - 0.09 * ((u * 16 - a * 6 + 100) % 1);
		const w = 0.34 * Math.pow(Math.sin(Math.PI * Math.pow(clamp(u), 0.62)), 1.15) * teeth;
		const side = smooth(0.012, 0.0, Math.abs(((u * 7 - a * 5 + 100) % 1) - 0.5) / 7) * smooth(0.3, 0.05, a);
		return [u < 0 || u > 1 ? -1 : w - a, Math.max(smooth(0.014, 0.004, a), side * 0.6)];
	},
	maple(u, v) {
		// Ortası sapın ucuna yakın; beş sivri lob
		const x = u - 0.34, y = v, r = Math.hypot(x, y), t = Math.atan2(y, x);
		let edge = 0.13, vein = 0;
		for (const [at, reach, width] of [[0, 0.66, 0.36], [0.88, 0.55, 0.34], [-0.88, 0.55, 0.34], [1.9, 0.36, 0.36], [-1.9, 0.36, 0.36]]) {
			const d = Math.abs(t - at);
			const tooth = 1 + 0.22 * Math.max(0, Math.cos(d * 17)) * smooth(0.02, 0.16, d);
			edge = Math.max(edge, reach * Math.pow(clamp(1 - d / (width * 1.75)), 0.85) * tooth);
			if (d < 1.2) vein = Math.max(vein, smooth(0.013, 0.003, r * Math.sin(d)) * smooth(reach, reach * 0.6, r));
		}
		const stalk = u < 0.3 && u > 0 ? 0.012 - Math.abs(v) : -1;
		return [Math.max((edge - r) * 0.6, stalk), vein];
	},
	pinna(u, v) { const c = Math.abs(((u * 13 - Math.abs(v) * 5 + 100) % 1) - 0.5) * 2; return [u < 0 || u > 1 ? -1 : 0.13 * Math.pow(1 - u, 0.55) * Math.min(1, u * 14 + 0.15) * (0.3 + 0.7 * Math.pow(c, 0.6)) - Math.abs(v), smooth(0.012, 0.0, Math.abs(v))]; },
	needle(u, v) { return [u < 0 || u > 1 ? -1 : 0.085 * Math.pow(Math.sin(Math.PI * Math.pow(clamp(u), 0.8)), 0.5) - Math.abs(v), smooth(0.02, 0.0, Math.abs(v)) * 0.5]; },
};

function draw(spec, seed) {
	const r = rng(seed), n = SIZE * SIZE;
	const col = new Float32Array(n * 3), alpha = new Float32Array(n), nx = new Float32Array(n), ny = new Float32Array(n);
	const stamp = (shape, cx, cy, angle, len, color, bright, tilt) => {
		const L = len * SIZE, ca = Math.cos(angle), sa = Math.sin(angle), fn = SHAPES[shape];
		const reach = shape === 'maple' ? 1.05 : 1.02, half = shape === 'maple' ? 0.7 : shape === 'needle' ? 0.12 : 0.4;
		const xs = [], ys = [];
		for (const [u, v] of [[0, half], [0, -half], [reach, half], [reach, -half]]) { xs.push(cx + (u * ca - v * sa) * L); ys.push(cy + (u * sa + v * ca) * L); }
		const [tx, ty] = tilt, seedx = cx * 0.37, seedy = cy * 0.53;
		// Önce gölge: yaprağın biraz aşağısındaki, daha önce çizilmiş yapraklar koyulaşır
		for (const pass of shape === 'needle' ? [1] : [0, 1]) {
			const off = pass ? 0 : L * 0.07;
			for (let y = Math.max(0, Math.floor(Math.min(...ys) + off - 2)); y <= Math.min(SIZE - 1, Math.max(...ys) + off + 2); y++)
				for (let x = Math.max(0, Math.floor(Math.min(...xs) - 2)); x <= Math.min(SIZE - 1, Math.max(...xs) + 2); x++) {
					const px = (x + 0.5 - cx) / L, py = (y + 0.5 - off - cy) / L, u = px * ca + py * sa, v = -px * sa + py * ca;
					const [d, vein] = fn(u, v), k = y * SIZE + x;
					if (!pass) { const s = 1 - 0.45 * smooth(-0.05, 0.06, d); col[k * 3] *= s; col[k * 3 + 1] *= s; col[k * 3 + 2] *= s; continue; }
					const cover = clamp(d * L + 0.5);
					if (cover <= 0) continue;
					const blotch = noise(x * 0.045 + seedx, y * 0.045 + seedy), fine = noise(x * 0.22 + seedy, y * 0.22);
					const dry = smooth(0.07, 0.0, d) * (0.35 + 0.5 * blotch) + smooth(0.62, 0.85, blotch) * 0.45; // kuruyan kenar ve lekeler
					const light = bright * (0.82 + 0.3 * blotch) * (0.94 + 0.12 * fine) * (v > 0 ? 1.06 : 0.92) * (1 - 0.1 * u);
					for (let c = 0; c < 3; c++) {
						let q = color[c] * light;
						q = q * (1 - dry) + [74, 46, 26][c] * light * dry;
						q = q * (1 - vein * 0.35) + (color[c] * 0.6 + [150, 130, 86][c] * 0.6) * light * vein * 0.35;
						col[k * 3 + c] = col[k * 3 + c] * (1 - cover) + q * cover;
					}
					alpha[k] = Math.max(alpha[k], cover);
					// Eğim: yaprağın kendi duruşu + orta damardan iki yana kıvrılma
					const fold = (v > 0 ? 1 : -1) * 0.28 * smooth(0, 0.05, Math.abs(v)) - v * 0.8;
					nx[k] = nx[k] * (1 - cover) + (tx - sa * fold) * cover;
					ny[k] = ny[k] * (1 - cover) + (ty + ca * fold) * cover;
				}
		}
	};
	const twig = (x0, y0, x1, y1, w0, w1, bend = 0.4) => {
		const L = Math.hypot(x1 - x0, y1 - y0), mx = (x0 + x1) / 2 + (bend && (r() - 0.5) * L * bend), my = (y0 + y1) / 2 + (bend && (r() - 0.5) * L * bend);
		for (let i = 0, m = Math.ceil(L * 1.5); i <= m; i++) {
			const t = i / m, x = (1 - t) ** 2 * x0 + 2 * t * (1 - t) * mx + t * t * x1, y = (1 - t) ** 2 * y0 + 2 * t * (1 - t) * my + t * t * y1, w = w0 + (w1 - w0) * t;
			for (let b = Math.floor(-w - 1); b <= w + 1; b++) for (let a = Math.floor(-w - 1); a <= w + 1; a++) {
				const X = Math.round(x + a), Y = Math.round(y + b), c = clamp(w - Math.hypot(a, b) + 0.5);
				if (c <= 0 || X < 0 || Y < 0 || X >= SIZE || Y >= SIZE) continue;
				const k = Y * SIZE + X; [58, 42, 30].forEach((q, e) => { col[k * 3 + e] = col[k * 3 + e] * (1 - c) + q * c; }); alpha[k] = Math.max(alpha[k], c);
			}
		}
	};
	const mid = SIZE / 2;
	if (spec.spray) sprays(); else {
	// Dallar ortadan eşit olmayan boylarda çıkar; yapraklar dalların çevresine dizilir (kartın dış çizgisi yuvarlak olmasın)
	const twigs = [];
	for (let i = 0; i < 13; i++) { const a = (i + r() * 0.8) / 13 * 6.283, d = (0.2 + r() * 0.24) * SIZE; twigs.push([a, d]); twig(mid, mid, mid + Math.cos(a) * d, mid + Math.sin(a) * d, 4.5, 1.5); }
	for (let i = 0; i < spec.count; i++) {
		const [ta, td] = twigs[Math.floor(r() * twigs.length)], along = 0.2 + 0.8 * Math.pow(r(), 0.7), aside = (r() + r() - 1) * 0.075 * SIZE;
		const px = Math.cos(ta) * td * along - Math.sin(ta) * aside, py = Math.sin(ta) * td * along + Math.cos(ta) * aside;
		const a = Math.atan2(py, px), d = Math.hypot(px, py), len = spec.len[0] + r() * (spec.len[1] - spec.len[0]);
		const depth = 0.62 + 0.42 * (i / spec.count) + (r() - 0.5) * 0.12; // önce çizilen altta: daha koyu
		const color = hex(spec.colors[Math.floor(r() * spec.colors.length)]), tilt = [(r() - 0.5) * 0.9, (r() - 0.5) * 0.9];
		const turn = a + (r() - 0.5) * 2.6; // çoğu dışa bakar
		const x = mid + Math.cos(a) * d - Math.cos(turn) * len * SIZE * 0.45, y = mid + Math.sin(a) * d - Math.sin(turn) * len * SIZE * 0.45;
		if (spec.shape !== 'yew') { stamp(spec.shape, x, y, turn, len, color, depth, tilt); continue; }
		const L = len * SIZE, bend = (r() - 0.5) * 0.7; // sürgün: iki yana dizili iğneler
		for (let q = 0; q < 24; q++) {
			const t = q / 24, an = turn + bend * t, sx = x + Math.cos(turn + bend * t * 0.5) * L * t, sy = y + Math.sin(turn + bend * t * 0.5) * L * t;
			stamp('needle', sx, sy, an + (q % 2 ? 1 : -1) * (0.85 - 0.35 * t), 0.034 * (1.05 - 0.45 * t), color, depth * (0.85 + 0.35 * t), tilt);
		}
	}
	}
	// Sürgün: ana sap alttan (ortadan) yukarı kıvrılır, yan dallar sırayla iki yana çıkar; en uzunları ortanın altında
	function sprays() {
		const bend = (r() - 0.5) * 0.12 * SIZE, stem = (t) => [mid + bend * Math.sin(t * 2.6) * t, SIZE * (0.995 - 0.83 * t)];
		const line = (f, a, b, w0, w1, n = 14) => { for (let i = 0; i < n; i++) { const p = f(a + (b - a) * i / n), q = f(a + (b - a) * (i + 1) / n); twig(...p, ...q, w0 + (w1 - w0) * i / n, w0 + (w1 - w0) * (i + 1) / n, 0); } };
		if (spec.shape === 'fern') { // tüysü yaprak: iki yana incelen, kendisi de dişli parçalar
			line(stem, 0, 1, 6, 2);
			for (let i = 0; i < 30; i++) for (const side of [-1, 1]) {
				const t = 0.14 + 0.85 * i / 30, [x, y] = stem(t), L = 0.4 * Math.pow(Math.sin(Math.PI * Math.pow(t, 0.62)), 0.9) * (0.9 + r() * 0.2) + 0.03;
				const color = hex(spec.colors[Math.floor(r() * spec.colors.length)]), tilt = [(r() - 0.5) * 0.7, (r() - 0.5) * 0.7];
				stamp('pinna', x, y, -Math.PI / 2 + side * (1.3 - 0.4 * t) + (r() - 0.5) * 0.12, L, color, 0.72 + 0.3 * i / 30 + r() * 0.12, tilt);
			}
			return;
		}
		const bare = spec.shape === 'bare', ends = [];
		line(stem, 0, 1, bare ? 9 : 6, 1.6);
		const n = bare ? 11 : 12;
		const side = (x, y, a, L, w, level) => { // yan dal; çıplakta kendisi de dallanır
			const turn = (r() - 0.5) * 0.7, f = (t) => [x + Math.cos(a + turn * t * 0.5) * L * t, y + Math.sin(a + turn * t * 0.5) * L * t];
			line(f, 0, 1, w, 1.1, 8);
			ends.push([f, a + turn * 0.5, L]);
			if (level > 0) for (let q = 0, m = 3 + Math.floor(r() * 3); q < m; q++) { const t = 0.25 + 0.7 * (q + r() * 0.6) / m, p = f(t); side(...p, a + (q % 2 ? 1 : -1) * (0.45 + r() * 0.45), L * (0.6 - 0.3 * t), w * 0.6, level - 1); }
		};
		for (let i = 0; i < n; i++) {
			const t = 0.16 + 0.8 * (i + r() * 0.5) / n, [x, y] = stem(t), sign = i % 2 ? 1 : -1;
			side(x, y, -Math.PI / 2 + sign * (0.95 - 0.45 * t + (r() - 0.5) * 0.25), SIZE * (0.44 - 0.3 * t) * (0.8 + r() * 0.35), bare ? 5 : 3, bare ? 2 : 0);
		}
		ends.push([(t) => stem(0.3 + 0.7 * t), -Math.PI / 2, SIZE * 0.6]);
		const put = [];
		for (let i = 0; i < spec.count; i++) {
			const [f, a, L] = ends[Math.floor(Math.pow(r(), 0.9) * ends.length)], t = 0.12 + 0.9 * Math.pow(r(), 0.75);
			put.push([f(Math.min(t, 1)), a + (r() < 0.5 ? -1 : 1) * (0.15 + r() * 0.95) * (t > 0.95 ? 0.4 : 1)]);
		}
		put.forEach(([[x, y], turn], i) => {
			const len = spec.len[0] + r() * (spec.len[1] - spec.len[0]), depth = 0.62 + 0.42 * (i / put.length) + (r() - 0.5) * 0.12;
			const color = hex(spec.colors[Math.floor(r() * spec.colors.length)]), tilt = [(r() - 0.5) * 0.9, (r() - 0.5) * 0.9];
			const reach = Math.max(Math.abs(x + Math.cos(turn) * len * SIZE - mid) / (mid - 6), (mid - (y + Math.sin(turn) * len * SIZE - mid)) / (SIZE - 6)); // kartın dışına taşan çizilmez
			if (reach > 1) return;
			if (spec.shape !== 'yew') { stamp(spec.shape, x, y, turn, len, color, depth, tilt); return; }
			needles(x, y, turn, len, color, depth, tilt);
		});
		for (let i = 0; i < (spec.berries ?? 0); i++) { // kuşburnu: ince sapın ucunda parlak kırmızı tane
			const [f, a] = ends[Math.floor(r() * ends.length)], [x, y] = f(0.45 + 0.5 * r()), q = SIZE * (0.011 + r() * 0.006), turn = a + (r() - 0.5) * 2.2, X = x + Math.cos(turn) * q * 3.2, Y = y + Math.sin(turn) * q * 3.2;
			if (X < 30 || X > SIZE - 30 || Y < 30) continue;
			twig(x, y, X, Y, 1.8, 1.4, 0);
			for (let b = Math.floor(Y - q * 1.3); b <= Y + q * 1.3; b++) for (let e = Math.floor(X - q); e <= X + q; e++) {
				const u = (e - X) / q, v = (b - Y) / (q * 1.25), d = Math.hypot(u, v), c = clamp((1 - d) * q + 0.5), k = b * SIZE + e;
				if (c <= 0) continue;
				const lit = (0.62 + 0.5 * clamp(-u * 0.5 - v * 0.7 + 0.3)) + 0.7 * smooth(0.34, 0.1, Math.hypot(u + 0.35, v + 0.4));
				[146, 34, 24].forEach((w, m) => { col[k * 3 + m] = col[k * 3 + m] * (1 - c) + w * lit * c; });
				alpha[k] = Math.max(alpha[k], c); nx[k] = nx[k] * (1 - c) + u * 1.1 * c; ny[k] = ny[k] * (1 - c) + v * 1.1 * c;
			}
		}
	}
	function needles(sx0, sy0, turn, len, color, depth, tilt) {
		const L = len * SIZE, bend = (r() - 0.5) * 0.7;
		for (let q = 0; q < 26; q++) {
			const t = q / 26, an = turn + bend * t, sx = sx0 + Math.cos(turn + bend * t * 0.5) * L * t, sy = sy0 + Math.sin(turn + bend * t * 0.5) * L * t;
			stamp('needle', sx, sy, an + (q % 2 ? 1 : -1) * (0.85 - 0.35 * t), 0.046 * (1.05 - 0.45 * t), color, depth * (0.85 + 0.35 * t), tilt);
		}
	}
	// Saydam yerlerin rengi: yaprakların ortalaması (küçültülünce koyu / beyaz saçak olmasın)
	const avg = [0, 0, 0]; let sum = 0;
	for (let k = 0; k < n; k++) if (alpha[k] > 0.5) { sum++; for (let c = 0; c < 3; c++) avg[c] += col[k * 3 + c]; }
	const rgba = Buffer.alloc(n * 4), nor = Buffer.alloc(n * 3);
	for (let k = 0; k < n; k++) {
		const a = alpha[k];
		for (let c = 0; c < 3; c++) rgba[k * 4 + c] = clamp(a > 0 ? col[k * 3 + c] / Math.max(a, 0.35) * 1 : avg[c] / sum, 0, 255);
		if (a > 0 && a < 1) for (let c = 0; c < 3; c++) rgba[k * 4 + c] = clamp(col[k * 3 + c] + avg[c] / sum * (1 - a), 0, 255);
		rgba[k * 4 + 3] = a * 255;
		const l = Math.hypot(nx[k], ny[k], 1);
		nor[k * 3] = (nx[k] / l * 0.5 + 0.5) * 255; nor[k * 3 + 1] = (-ny[k] / l * 0.5 + 0.5) * 255; nor[k * 3 + 2] = (1 / l * 0.5 + 0.5) * 255;
	}
	return { rgba, nor, cover: sum / n };
}

// Huş kabuğu (1 x 2 m, dört yanından dikişsiz): kâğıt gibi beyaz, yatay koyu çizgiler, dal yerlerinde kara üçgen lekeler, soyulan kıvrımlar
function birchBark(seed) {
	const r = rng(seed), W = 512, T = 1024, rgba = Buffer.alloc(W * T * 4), nor = Buffer.alloc(W * T * 3), high = new Float32Array(W * T), dark = new Float32Array(W * T);
	const wrap = (x, y, sx, sy, k) => { // iki yönde kendini tekrar eden gürültü
		let sum = 0, w = 0;
		for (let o = 0, f = 1, a = 1; o < 3; o++, f *= 2, a *= 0.5) { const X = x / W * sx * f, Y = y / T * sy * f, i = Math.floor(X), j = Math.floor(Y), u = X - i, v = Y - j, U = u * u * (3 - 2 * u), V = v * v * (3 - 2 * v), h = (a1, b1) => hash(((i + a1) % (sx * f)) + k + o * 37, ((j + b1) % (sy * f)) + k * 3);
			sum += a * ((h(0, 0) * (1 - U) + h(1, 0) * U) * (1 - V) + (h(0, 1) * (1 - U) + h(1, 1) * U) * V); w += a; }
		return sum / w;
	};
	for (let q = 0; q < 210; q++) { // yatay çizgiler (kabuğun solunum yarıkları)
		const cx = r() * W, cy = r() * T, L = 6 + Math.pow(r(), 2.5) * 90, h = 1 + r() * 2.4, d = 0.45 + r() * 0.5;
		for (let y = -5; y <= 5; y++) for (let x = -Math.ceil(L); x <= L; x++) { const e = clamp(1.3 - Math.hypot(x / L, y / h) * 1.1), k = ((Math.round(cy + y) + T) % T) * W + (Math.round(cx + x) + W * 2) % W; dark[k] = Math.max(dark[k], clamp(e * 2) * d); }
	}
	for (let q = 0; q < 7; q++) { // dal izleri: kara, aşağı doğru açılan
		const cx = r() * W, cy = r() * T, L = 34 + r() * 46;
		for (let y = -L; y <= L; y++) for (let x = -L * 1.6; x <= L * 1.6; x++) { const v = y / L, half = 0.25 + 0.75 * (v * 0.5 + 0.5), e = clamp((1 - Math.abs(x) / (L * 1.5 * half) - Math.pow(Math.abs(v), 3)) * 2.2 - noise(x * 0.07 + q * 9, y * 0.07) * 0.8), k = ((Math.round(cy + y) + T) % T) * W + (Math.round(cx + x) + W * 4) % W; dark[k] = Math.max(dark[k], e * 0.95); }
	}
	for (let y = 0; y < T; y++) for (let x = 0; x < W; x++) {
		const k = y * W + x, n = wrap(x, y, 4, 8, 1), fine = wrap(x, y, 12, 96, 5), peel = smooth(0.69, 0.74, wrap(x, y, 4, 26, 9)); // soyulan yer: altındaki bej kat
		const base = [214, 208, 194].map((c, i) => (c * (1 - peel) + [182, 160, 132][i] * peel) * (0.72 + 0.3 * n + 0.16 * (fine - 0.5)));
		for (let c = 0; c < 3; c++) rgba[k * 4 + c] = clamp(base[c] * (1 - dark[k]) + [38, 32, 28][c] * dark[k], 0, 255);
		rgba[k * 4 + 3] = 255;
		high[k] = fine * 0.5 + n * 0.5 - peel * 0.7 - dark[k] * 1.3;
	}
	for (let y = 0; y < T; y++) for (let x = 0; x < W; x++) {
		const k = y * W + x, dx = (high[y * W + (x + 1) % W] - high[y * W + (x + W - 1) % W]) * 1.6, dy = (high[((y + 1) % T) * W + x] - high[((y + T - 1) % T) * W + x]) * 1.6, l = Math.hypot(dx, dy, 1);
		nor[k * 3] = (-dx / l * 0.5 + 0.5) * 255; nor[k * 3 + 1] = (dy / l * 0.5 + 0.5) * 255; nor[k * 3 + 2] = (1 / l * 0.5 + 0.5) * 255;
	}
	return { rgba, nor, W, T };
}

mkdirSync(out, { recursive: true });
const only = process.argv[2];
if (!only) for (const name of [...Object.keys(LEAVES), 'husKabuk']) spawn(process.execPath, [process.argv[1], name], { stdio: 'inherit' }); // hepsi aynı anda
Object.entries(LEAVES).forEach(([name, spec], i) => {
	if (name !== only) return;
	const { rgba, nor, cover } = draw(spec, 11 + i);
	for (const [file, data, channels] of [[name + '.png', rgba, 4], [name + '_normal.png', nor, 3]]) {
		writeFileSync(`${out}/${file}`, png(data, channels, SIZE, SIZE));
		if (!existsSync(`${out}/${file}.import`)) writeFileSync(`${out}/${file}.import`, IMPORT);
	}
	console.log(`${name}: ${spec.shape}, kartın %${(cover * 100).toFixed(0)}'i dolu`);
});
if (only === 'husKabuk') {
	const { rgba, nor, W, T } = birchBark(5);
	for (const [file, data, channels] of [['husKabuk.png', rgba, 4], ['husKabuk_normal.png', nor, 3]]) {
		writeFileSync(`${out}/${file}`, png(data, channels, W, T));
		if (!existsSync(`${out}/${file}.import`)) writeFileSync(`${out}/${file}.import`, IMPORT);
	}
	console.log('husKabuk: huşun kabuğu');
}
