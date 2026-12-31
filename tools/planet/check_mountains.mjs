// Dağları denetler (proje kökünden, build_planet.mjs'den sonra; ~10 sn):  node tools/planet/check_mountains.mjs [eski planet_terrain.bin]
// 1) Çıkılır denen her zirveye yürüyerek çıkılıyor mu, çıkılmaz denenlere hiçbir yandan çıkılamıyor mu. Oyunun kuralıyla
//    (godot/planet/planet_move.gd): gidilen yönde 45°'den, yerin kendisi CLIFF'ten dik olmasın.
// 2) Birbirine karadan bağlı yerleşimler hâlâ bağlı mı, yol ne kadar uzadı (eski arazi verilirse onunla karşılaştırır).
import {readFileSync} from 'node:fs';
import {R, G, GV, H, vnorm, vdot, genTerrain} from './planet_core.mjs';
import {loadTerrain, climb, right} from './mountains.mjs';

const SEED = 1837, SEA = .15;
genTerrain(SEED);
const mountains = JSON.parse(readFileSync('godot/planet/planet_mountains.json')), places = JSON.parse(readFileSync('godot/planet/planet_regions.json'));
loadTerrain(SEED);
let bad = 0;
for (const [i, m] of mountains.entries()) {
	const {part, top, low} = climb(m), ok = right(m, part);
	if (!ok) bad++;
	console.log(`${String(i).padStart(2)} ${m.style.padEnd(8)} ${m.trail ? 'patika' : '      '} ${String(Math.round(top - low)).padStart(3)} m (eteği ${Math.round(low)})  yürünen: %${Math.round(part * 100)}  ${ok ? '' : m.climb ? 'ÇIKILMALIYDI' : 'ÇIKILMAMALIYDI'}`);
}
console.log(`${mountains.length} dağ, ${bad} yanlış`);

// ---- Yerleşimler arası yollar: arazinin her ikinci köşesi bir nokta (planet_route.gd gibi), en kısa yol (m)
const S = 2, W = G / S + 1;
function network() {
	const at = [], id = new Map(), node = new Int32Array(6 * W * W).fill(-1), up = [];
	for (let f = 0; f < 6; f++) for (let j = 0; j < W; j++) for (let i = 0; i < W; i++) {
		const ix = j * S * GV + i * S, v = H[f][ix]; if (v < SEA) continue;
		const d = place(f, i * S, j * S), key = d.map(x => Math.round(x * 1e4)).join();
		if (!id.has(key)) { id.set(key, at.length); at.push(d); up.push(v); }
		node[(f * W + j) * W + i] = id.get(key);
	}
	const links = at.map(() => []);
	for (let f = 0; f < 6; f++) for (let j = 0; j < W; j++) for (let i = 0; i < W; i++) for (const [a, b] of [[1, 0], [0, 1], [1, 1], [-1, 1]]) {
		if (i + a < 0 || i + a >= W || j + b >= W) continue;
		const n = node[(f * W + j) * W + i], m = node[(f * W + j + b) * W + i + a]; if (n < 0 || m < 0) continue;
		const far = Math.hypot(at[n][0] - at[m][0], at[n][1] - at[m][1], at[n][2] - at[m][2]) * R; if (Math.abs(up[n] - up[m]) > far * .9) continue;
		links[n].push([m, far]); links[m].push([n, far]);
	}
	return {at, links};
}
function place(f, i, j) { const ta = Math.tan((-1 + 2 * i / G) * Math.PI / 4), tb = Math.tan((-1 + 2 * j / G) * Math.PI / 4); return vnorm([[1, tb, -ta], [-1, tb, ta], [ta, 1, -tb], [ta, -1, tb], [ta, tb, 1], [-ta, tb, -1]][f]); }
function ways() {
	const {at, links} = network(), spot = places.map(p => { let b = 0, w = -2; at.forEach((d, n) => { const c = vdot(d, p.d); if (c > w) { w = c; b = n; } }); return b; });
	return spot.map((s) => {
		const D = new Float64Array(at.length).fill(Infinity), buckets = []; D[s] = 0; (buckets[0] = [s]);
		for (let b = 0; b < buckets.length; b++) for (const n of buckets[b] ?? []) { if (Math.floor(D[n] / 5) !== b) continue; for (const [m, w] of links[n]) if (D[n] + w < D[m] - 1e-6) { D[m] = D[n] + w; (buckets[Math.floor(D[m] / 5)] ??= []).push(m); } }
		return spot.map(q => D[q]);
	});
}
if (process.argv[2]) {
	const now = ways(); loadTerrain(SEED, process.argv[2]); const old = ways();
	let lost = 0, worst = [];
	for (let a = 0; a < places.length; a++) for (let b = a + 1; b < places.length; b++) if (old[a][b] < Infinity) { if (now[a][b] === Infinity) { lost++; if (lost < 6) console.log(`KOPTU: ${places[a].n} - ${places[b].n}`); } else worst.push([now[a][b] / old[a][b], now[a][b] - old[a][b], `${places[a].n} - ${places[b].n}`]); }
	worst.sort((a, b) => b[0] - a[0]);
	console.log(`yerleşim çiftleri: ${worst.length} bağlı, ${lost} koptu; yol ortalama %${((worst.reduce((s, q) => s + q[0], 0) / worst.length - 1) * 100).toFixed(1)} uzadı; en çok: ` + worst.slice(0, 4).map(q => `${q[2]} %${Math.round((q[0] - 1) * 100)} (+${Math.round(q[1])} m)`).join(', '));
}
