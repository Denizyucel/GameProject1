// Denizin dokularını çizer; ikisi de kenarlarından dikişsiz tekrar eder. Yalnızca Node.
// Proje kökünden: node tools/textures/make_water.mjs   (~2 sn), sonra: godot --headless --path godot --import
// Çıktı: godot/textures/su/dalga.png (R, G: yüzeyin eğimi; B: yükseklik) ve kopuk.png (köpük ağı). planet/planet_sea.gdshader kullanır.
// Dalga: rastgele yönlü (çoğu rüzgârla aynı yönde) yüzlerce dalganın toplamı; tepeleri sivri, çukurları geniş (gerçek su gibi).
import { mkdirSync, writeFileSync } from 'node:fs';
import { png, IMPORT } from './png.mjs';

const N = 512, out = 'godot/textures/su';
let state = 1837;
const r = () => { state = (state + 0x6d2b79f5) | 0; let t = Math.imul(state ^ (state >>> 15), 1 | state); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
const byte = (v) => Math.max(0, Math.min(255, Math.round(v * 255)));

// --- Dalgalar: dokuya tam sayıda sığan (kx, ky) dalgalar
const waves = [];
while (waves.length < 110) {
	const k = 3 * (34 / 3) ** r(), way = 0.6 + (r() + r() + r() - 1.5) * 1.9;
	const kx = Math.round(Math.cos(way) * k), ky = Math.round(Math.sin(way) * k), len = Math.hypot(kx, ky);
	if (len < 2.5 || waves.some((w) => w[0] === kx && w[1] === ky)) continue;
	waves.push([kx, ky, len ** -1.35 * (0.6 + r() * 0.8), r() * Math.PI * 2]);
}
const height = new Float64Array(N * N), dx = new Float64Array(N * N), dy = new Float64Array(N * N);
for (const [kx, ky, a, p] of waves) for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
	const t = (kx * x + ky * y) / N * Math.PI * 2 + p, h = a * Math.exp(Math.sin(t) - 1), d = h * Math.cos(t), i = y * N + x;
	height[i] += h; dx[i] += d * kx; dy[i] += d * ky;
}
const spread = (list) => Math.sqrt(list.reduce((s, v) => s + v * v, 0) / list.length);
const mean = height.reduce((s, v) => s + v, 0) / height.length, dev = spread(height.map((v) => v - mean));
const slope = Math.max(spread(dx), spread(dy)) * 3.6; // eğimler -1..1 aralığına sığsın
const wave = Buffer.alloc(N * N * 4, 255);
for (let i = 0; i < N * N; i++) {
	wave[i * 4] = byte(0.5 + dx[i] / slope / 2); wave[i * 4 + 1] = byte(0.5 + dy[i] / slope / 2);
	wave[i * 4 + 2] = byte(0.5 + (height[i] - mean) / dev / 6);
}

// --- Köpük: hücrelerin arasındaki ince ağ (iki boyda), hücre içleri boş
function net(cells) {
	const points = Array.from({ length: cells * cells }, () => [r(), r()]), result = new Float64Array(N * N);
	for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
		const u = x / N * cells, v = y / N * cells, i = Math.floor(u), j = Math.floor(v);
		let a = 9, b = 9;
		for (let m = -1; m <= 1; m++) for (let n = -1; n <= 1; n++) {
			const q = points[((j + m + cells) % cells) * cells + (i + n + cells) % cells], d = Math.hypot(i + n + q[0] - u, j + m + q[1] - v);
			if (d < a) { b = a; a = d; } else if (d < b) b = d;
		}
		result[y * N + x] = Math.max(0, 1 - (b - a) * 2.6);
	}
	return result;
}
const big = net(7), mid = net(15), fine = net(36), foam = Buffer.alloc(N * N * 4, 255);
for (let i = 0; i < N * N; i++) {
	const v = byte(Math.min(1, big[i] ** 1.5 * 0.55 + mid[i] ** 1.6 * 0.45 * (0.4 + big[i]) + fine[i] ** 2 * 0.3 * (0.3 + big[i])));
	foam[i * 4] = foam[i * 4 + 1] = foam[i * 4 + 2] = v;
}
mkdirSync(out, { recursive: true });
// Sıkıştırmasız: sıkıştırma eğimleri basamaklı yapıp suda kareler gösteriyor
const plain = IMPORT.replace('compress/mode=2', 'compress/mode=0');
for (const [name, data] of [['dalga', wave], ['kopuk', foam]]) {
	writeFileSync(`${out}/${name}.png`, png(data, 4, N, N));
	writeFileSync(`${out}/${name}.png.import`, plain);
}
