// Ot tutamlarını çizer: yan yana dört tutam (kuru ot, yeşile çalan ot, başaklı uzun ot, funda). Yalnızca Node.
// Proje kökünden: node tools/textures/make_grass.mjs   (~1 sn), sonra: godot --headless --path godot --import
// Çıktı: godot/textures/yaprak/ot.png (2048 x 512, renk + saydamlık); planet/planet_grass.gdshader kullanır.
import { mkdirSync, writeFileSync, existsSync } from 'node:fs';
import { png, IMPORT } from './png.mjs';

const TILE = 512, W = TILE * 4, H = TILE, out = 'godot/textures/yaprak';
let state = 77;
const r = () => { state = (state + 0x6d2b79f5) | 0; let t = Math.imul(state ^ (state >>> 15), 1 | state); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
const hex = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16));
const pick = (list) => hex(list[Math.floor(r() * list.length)]);
const col = new Float32Array(W * H * 3), alpha = new Float32Array(W * H);

function dot(tile, x, y, radius, color, light) {
	for (let j = Math.floor(y - radius - 1); j <= y + radius + 1; j++) for (let i = Math.floor(x - radius - 1); i <= x + radius + 1; i++) {
		if (i < 2 || i > TILE - 3 || j < 2 || j >= H) continue;
		const c = Math.min(1, Math.max(0, radius - Math.hypot(i + 0.5 - x, j + 0.5 - y) + 0.5));
		if (c <= 0) continue;
		const k = j * W + tile * TILE + i, side = light * (i + 0.5 < x ? 1.08 : 0.9); // sapın bir yanı ışıkta
		for (let e = 0; e < 3; e++) col[k * 3 + e] = col[k * 3 + e] * (1 - c) + Math.min(255, color[e] * side) * c;
		alpha[k] = Math.max(alpha[k], c);
	}
}

// Kökten uca kıvrılan sap; dönen: [uç x, uç y]
function blade(tile, x0, lean, height, width, color, depth) {
	const x1 = x0 + lean * 0.25, y1 = H - height * 0.62, x2 = x0 + lean, y2 = H - height + Math.abs(lean) * 0.25;
	const steps = Math.ceil(height * 1.3);
	for (let i = 0; i <= steps; i++) {
		const t = i / steps, x = (1 - t) ** 2 * x0 + 2 * t * (1 - t) * x1 + t * t * x2, y = (1 - t) ** 2 * H + 2 * t * (1 - t) * y1 + t * t * y2;
		dot(tile, x, y, Math.max(0.5, width * (1 - t ** 1.6)), color, depth * (0.55 + 0.55 * t));
	}
	return [x2, y2];
}

const DRY = ['#8f8350', '#a39560', '#7d7440', '#b3a26c', '#6f6a3a'], GREEN = ['#66682f', '#74743a', '#5a5e2b', '#868047', '#979055'];
const TILES = [
	{ colors: DRY, count: 120, tall: [110, 430] },
	{ colors: GREEN, count: 130, tall: [100, 400] },
	{ colors: DRY, count: 85, tall: [120, 360], ears: 11 },
	{ colors: ['#4d3f2a', '#5b4a30', '#463c24'], count: 46, tall: [130, 380], heather: true },
];
TILES.forEach((tile, n) => {
	for (let i = 0; i < tile.count; i++) {
		const depth = 0.7 + 0.35 * (i / tile.count), out01 = (r() + r() + r()) / 1.5 - 1; // çoğu ortada, kenardakiler dışa yatık
		const x = TILE / 2 + out01 * 190, height = (tile.tall[0] + r() * (tile.tall[1] - tile.tall[0])) * (1 - Math.abs(out01) * 0.5);
		const lean = out01 * 45 + (r() - 0.5) * 120;
		const [tx, ty] = blade(n, x, lean, height, tile.heather ? 2.6 : 3.2 + r() * 2.4, pick(tile.colors), depth);
		if (tile.heather) for (let q = 0; q < 34; q++) { // solmuş çiçekler ve minik yapraklar
			const t = r(), px = tx + (x - tx) * t * 0.6 + (r() - 0.5) * 20, py = ty + (H - ty) * t * 0.62 + (r() - 0.5) * 12;
			dot(n, px, py, 2.5 + r() * 3, pick(t < 0.6 ? ['#6b4c50', '#7a5856', '#5c4244', '#86705c'] : ['#4c4a2c', '#5a5232']), depth);
		}
	}
	for (let i = 0; i < (tile.ears || 0); i++) { // başaklar
		const x = TILE / 2 + (r() - 0.5) * 260, lean = (x - TILE / 2) * 0.45 + (r() - 0.5) * 70, color = pick(['#a08c5c', '#b39c68', '#8c7a4e']);
		const [tx, ty] = blade(n, x, lean, 400 + r() * 90, 2.4, color, 1);
		for (let q = 0; q < 22; q++) dot(n, tx - lean * 0.0016 * q * 4 + (q % 2 ? 3 : -3), ty + q * 3.6, 4.2 * Math.sin(Math.PI * (q + 2) / 25) + 1, color, 0.9 + 0.2 * r());
	}
});

// Saydam yerler kendi tutamının ortalama renginde (küçültülünce koyu saçak olmasın)
const rgba = Buffer.alloc(W * H * 4);
for (let n = 0; n < 4; n++) {
	const avg = [0, 0, 0]; let sum = 0;
	const each = (f) => { for (let y = 0; y < H; y++) for (let x = 0; x < TILE; x++) f(y * W + n * TILE + x); };
	each((k) => { if (alpha[k] > 0.5) { sum++; for (let e = 0; e < 3; e++) avg[e] += col[k * 3 + e]; } });
	each((k) => { for (let e = 0; e < 3; e++) rgba[k * 4 + e] = Math.min(255, col[k * 3 + e] + avg[e] / sum * (1 - alpha[k])); rgba[k * 4 + 3] = alpha[k] * 255; });
	console.log(`tutam ${n}: %${(sum / TILE / H * 100).toFixed(0)} dolu, ortalama ${avg.map((v) => Math.round(v / sum))}`);
}
mkdirSync(out, { recursive: true });
writeFileSync(`${out}/ot.png`, png(rgba, 4, W, H));
if (!existsSync(`${out}/ot.png.import`)) writeFileSync(`${out}/ot.png.import`, IMPORT);
