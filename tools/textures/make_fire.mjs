// Alev ve dumanı küçük bir akışkan benzetimiyle çizer: sıcak hava yükselir, soğur, kıvrılır (gerçek alevin yaptığı). Kareler tek dokuya dizilir,
// oyun onları film gibi oynatır (planet/planet_flame.gdshader). Yalnızca Node.
// Proje kökünden: node tools/textures/make_fire.mjs   (~25 sn), sonra: godot --headless --path godot --import
// Çıktı: godot/textures/ates/alev.png — 8 x 8 kare (384 x 384), başı sonuna bağlı. R: tek alev, G: geniş yangın (sıcaklık), B: duman (yoğunluk).
// Hızlı deneme: node tools/textures/make_fire.mjs kaba   (küçük ızgara, ~2 sn)
import { mkdirSync, writeFileSync } from 'node:fs';
import { Worker, isMainThread, parentPort, workerData } from 'node:worker_threads';
import { png, IMPORT } from './png.mjs';

const GRID = 8, FRAMES = GRID * GRID, BLEND = 14, SIZE = 384;
const out = 'godot/textures/ates';

/** Benzetimlerin ayarları: source(x, t) tabandaki ısı (x 0..1); rise kaldırma, cool soğuma (1/sn), curl kıvrılma, step kare başına süre */
const KINDS = {
	tek: { rise: 3.6, cool: 2.0, curl: 0.34, swell: 21, step: 1 / 30, width: 0.19, tongues: 3, seed: 7 },
	genis: { rise: 3.6, cool: 2.1, curl: 0.34, swell: 17, step: 1 / 30, width: 0.36, tongues: 7, seed: 21 },
	duman: { rise: 0.5, cool: 0.16, curl: 0.16, swell: 9, step: 1 / 9, width: 0.15, tongues: 3, seed: 40, smoke: true },
};

function simulate(kind, n) {
	const set = KINDS[kind], N = n + 2, L = N * N, h = 1 / n;
	const at = (x, y) => y * N + x;
	const make = () => new Float32Array(L);
	let u = make(), v = make(), t = make(), p = make();
	const a = make(), c = make(), d = make(), swell = make();
	let state = set.seed;
	const r = () => { state = (state + 0x6d2b79f5) | 0; let q = Math.imul(state ^ (state >>> 15), 1 | state); q = (q + Math.imul(q ^ (q >>> 7), 61 | q)) ^ q; return ((q ^ (q >>> 14)) >>> 0) / 4294967296; };
	const tongues = Array.from({ length: set.tongues }, (_, i) => ({ x: (i + 0.5) / set.tongues * 2 - 1, wide: 0.5 + r() * 0.5, f: [0.7 + r() * 1.2, 1.7 + r() * 2.2, 3 + r() * 3], p: [r() * 9, r() * 9, r() * 9] }));
	const sample = (f, x, y) => {
		x = Math.max(0.5, Math.min(n + 0.5, x)); y = Math.max(0.5, Math.min(n + 0.5, y));
		const i = Math.floor(x), j = Math.floor(y), s = x - i, q = y - j, k = j * N + i;
		return (f[k] * (1 - s) + f[k + 1] * s) * (1 - q) + (f[k + N] * (1 - s) + f[k + N + 1] * s) * q;
	};
	const limit = (f, x, y, value) => { // MacCormack düzeltmesi çevresindeki değerlerin dışına taşmasın
		x = Math.max(0.5, Math.min(n + 0.5, x)); y = Math.max(0.5, Math.min(n + 0.5, y));
		const k = Math.floor(y) * N + Math.floor(x), e = f[k], g = f[k + 1], m = f[k + N], o = f[k + N + 1];
		return Math.min(Math.max(value, Math.min(e, g, m, o)), Math.max(e, g, m, o));
	};
	const carry = (f, dt, sharp) => { // değeri akışla taşı; sharp: gidip gelerek (MacCormack), ince diller bulanmasın
		const to = make(), s = dt * n;
		for (let y = 1; y <= n; y++) for (let x = 1; x <= n; x++) { const k = at(x, y); a[k] = sample(f, x - s * u[k], y - s * v[k]); }
		for (let y = 1; y <= n; y++) for (let x = 1; x <= n; x++) {
			const k = at(x, y), back = sample(a, x + s * u[k], y + s * v[k]);
			to[k] = limit(f, x - s * u[k], y - s * v[k], a[k] + (f[k] - back) * sharp);
		}
		return to;
	};
	let time = 0;
	const step = (dt) => {
		time += dt;
		for (let y = 1; y <= n; y++) for (let x = 1; x <= n; x++) { // tabandaki ısı: birbirinden bağımsız kabaran diller
			const k = at(x, y), px = (x * h - 0.5) / set.width, py = y * h;
			if (py < 0.09 && Math.abs(px) < 1.3) {
				let heat = 0;
				for (const g of tongues) {
					const pulse = 0.64 + 0.2 * Math.sin(time * g.f[0] * 3 + g.p[0]) + 0.17 * Math.sin(time * g.f[1] * 3 + g.p[1]) + 0.15 * Math.sin(time * g.f[2] * 3 + g.p[2]);
					const away = (px - g.x * 0.8 - 0.12 * Math.sin(time * g.f[1] * 2 + g.p[2])) * set.tongues / (g.wide * 2.1);
					heat = Math.max(heat, Math.exp(-away * away) * Math.max(0, pulse) * 1.45);
				}
				heat *= Math.min(1, py / 0.02) * (1 - Math.max(0, (py - 0.05) / 0.04));
				t[k] = Math.max(t[k], Math.min(1.25, heat));
				swell[k] = heat * set.swell; // yanan gaz genleşir: alevin gövdesi dolu olsun
				u[k] += (r() - 0.5) * 6 * dt * heat;

			}
			v[k] += set.rise * t[k] * dt * (set.smoke ? 1 : 1.15);
			u[k] += (Math.sin(time * 1.7 + y * h * 5) * 0.16 + (set.smoke ? 0 : t[k] * 1.5 * Math.sin(y * h * 31 - time * 21 + x * h * 9) * Math.sin(y * h * 17 - time * 9 - x * h * 23))) * dt; // hava akımı ve alevi titreten küçük girdaplar
		}
		// Kıvrılma (vorticity confinement): ızgaranın yuttuğu küçük girdapları geri ver
		for (let y = 1; y <= n; y++) for (let x = 1; x <= n; x++) { const k = at(x, y); c[k] = (v[k + 1] - v[k - 1] - u[k + N] + u[k - N]) * 0.5 * n; }
		for (let y = 2; y < n; y++) for (let x = 2; x < n; x++) {
			const k = at(x, y), gx = Math.abs(c[k + 1]) - Math.abs(c[k - 1]), gy = Math.abs(c[k + N]) - Math.abs(c[k - N]), len = Math.hypot(gx, gy) + 1e-4;
			u[k] += set.curl * h * (gy / len) * c[k] * dt * 9; v[k] -= set.curl * h * (gx / len) * c[k] * dt * 9;
		}
		// Sıkışmazlık: basınç çöz (kırmızı-siyah Gauss-Seidel, SOR), hızın dağılan kısmını sil
		for (let y = 1; y <= n; y++) for (let x = 1; x <= n; x++) { const k = at(x, y); d[k] = h * h * swell[k] - 0.5 * h * (u[k + 1] - u[k - 1] + v[k + N] - v[k - N]); }
		for (let i = 0; i < 26; i++) for (let odd = 0; odd < 2; odd++) for (let y = 1; y <= n; y++) for (let x = 1 + ((y + odd) & 1); x <= n; x += 2) {
			const k = at(x, y), below = y > 1 ? p[k - N] : p[k];
			p[k] += 1.72 * ((d[k] + p[k - 1] + p[k + 1] + below + (y < n ? p[k + N] : 0)) / 4 - p[k]);
		}
		for (let y = 1; y <= n; y++) for (let x = 1; x <= n; x++) {
			const k = at(x, y);
			u[k] -= 0.5 * n * (p[k + 1] - p[k - 1]); v[k] -= 0.5 * n * (p[k + N] - (y > 1 ? p[k - N] : p[k]));
			if (y === 1) v[k] = Math.max(0, v[k]);
		}
		const nu = carry(u, dt, 0), nv = carry(v, dt, 0);
		t = carry(t, dt, 0.4); u = nu; v = nv;
		for (let y = 1; y <= n; y++) for (let x = 1; x <= n; x++) {
			const k = at(x, y), away = Math.abs(x * h - 0.5) * 2, high = y * h;
			// Soğuma: ucu incelen dil. Kartın kenarına varmadan söner (kesik kenar görünmesin)
			const edge = Math.max(0, away - 0.72) * 9 + Math.max(0, high - 0.8) * (set.smoke ? 5 : 12);
			t[k] = Math.max(0, t[k] - dt * (set.cool * (set.smoke ? 0.35 + t[k] : 0.55 + 0.6 * t[k]) + edge));
			u[k] *= 1 - 0.35 * dt; v[k] *= 1 - 0.35 * dt;
		}
	};
	const film = [], parts = 5;
	for (let i = 0; i < 40; i++) for (let j = 0; j < parts; j++) step(set.step / parts);
	for (let i = 0; i < FRAMES + BLEND; i++) {
		for (let j = 0; j < parts; j++) step(set.step / parts);
		const frame = new Float32Array(SIZE * SIZE); // y yukarıdan aşağı
		for (let y = 0; y < SIZE; y++) for (let x = 0; x < SIZE; x++) frame[(SIZE - 1 - y) * SIZE + x] = sample(t, (x + 0.5) / SIZE * n + 0.5, (y + 0.5) / SIZE * n + 0.5);
		film.push(frame);
	}
	return Array.from({ length: FRAMES }, (_, i) => { // başa sarınca sıçramasın: son kareler ilklerin yerine yavaşça karışır
		if (i >= BLEND) return film[i];
		const s = i / BLEND, w = s * s * (3 - 2 * s);
		return film[i].map((value, k) => value * w + film[FRAMES + i][k] * (1 - w));
	});
}

if (!isMainThread) {
	parentPort.postMessage(simulate(workerData.kind, workerData.n));
} else {
	const n = process.argv[2] === 'kaba' ? 96 : 320, started = Date.now();
	const films = await Promise.all(Object.keys(KINDS).map((kind) => new Promise((done, fail) => {
		new Worker(new URL(import.meta.url), { workerData: { kind, n } }).once('message', done).once('error', fail);
	})));
	const W = SIZE * GRID, data = Buffer.alloc(W * W * 4, 255);
	films.forEach((film, channel) => film.forEach((frame, i) => {
		const ox = (i % GRID) * SIZE, oy = Math.floor(i / GRID) * SIZE;
		for (let y = 0; y < SIZE; y++) for (let x = 0; x < SIZE; x++) {
			const rim = Math.min(1, Math.min(x, y, SIZE - 1 - x) / 6); // yandaki karenin rengi sızmasın
			data[((oy + y) * W + ox + x) * 4 + channel] = Math.max(0, Math.min(255, Math.round(frame[y * SIZE + x] * rim * 230)));
		}
	}));
	mkdirSync(out, { recursive: true });
	writeFileSync(`${out}/alev.png`, png(data, 4, W, W));
	writeFileSync(`${out}/alev.png.import`, IMPORT.replace('compress/high_quality=false', 'compress/high_quality=true'));
	console.log(`alev.png: ${FRAMES} kare, ${((Date.now() - started) / 1000).toFixed(0)} sn`);
}
