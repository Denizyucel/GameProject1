// Gezegenin dağları. Editörün dağları tek bir gürültü dalgasından geliyordu: hepsi aynı boyda, yuvarlak sırtlar. Burada her dağ bir türe
// göre yeniden biçimlenir (STYLES), üstüne sanal yağmur yağdırılır (hidrolik erozyon: damla yokuş aşağı akar, hızlıyken toprağı söker,
// yavaşlayınca bırakır; oluklar ve sırtlar böyle çıkar), en son dik yerler kayaya boyanır. Düz yerlere de birkaç yeni dağ eklenir.
// climb: true olan türlere çıkılır (ya yamacı yatıktır ya da çevresinden dolanan bir patika oyulur); ötekilerin eteğinde kayalık bir
// kuşak vardır: etrafından dolaşılır (godot/planet/planet_move.gd CLIFF).
// Yerleşimler, yollar, hikâyenin rotası ve bütün yapıların çevresi olduğu gibi kalır (keepers): görevlerin yeri değişmez.
// En son çağrılır (build_planet.mjs). build_decor.mjs aynı hesabı yinelemez, sonucu planet_terrain.bin'den okur (loadTerrain).
import {readFileSync} from 'node:fs';
import {R, G, GV, GI, DIR, H, Ty, PAVED, recs, regions, sampleH, gridPos, setT, forVerts, frameEZ, vnorm, vadd, vsc, vdot} from './planet_core.mjs';
import {mulberry32} from './planet_assets.mjs';
import {SITE} from './vault.mjs';
import {citadelDetails} from './citadel.mjs';

const CELL = 2.5; // hesap ızgarası (m); gezegenin köşeleri ~5 m arayla
const FREE = [10, 62]; // korunan yere bu kadar yakında dağ yok / bu kadar uzakta bütünüyle var (m)
const COVER = 42; // bundan yüksek her yer bir dağın içinde kalsın (m)
const EXTRA = 16; // düz yerlere eklenen dağ (en çok)
const DROP = .38; // korunan yerin çevresi en çok bu eğimle alçalır: yüksekteki bir manastır davul gibi havada kalmasın
const SNOW = [138, 158]; // kar burada başlar / buradan yukarısı bembeyaz (m)

// Dağ türleri. reach: yarıçapı (m), rise: eteğinden zirvesine yüksekliği (m), keep: eski arazinin ne kadarı altında kalsın,
// rain: köşe başına damla, talus: bundan dik yamaç dökülür (yükselme / yatay), rock: bundan dik yer kaya, trail: zirveye patika oyulur, belt: eteğinde kayalık kuşak
export const STYLES = {
  sivri: {climb: false, reach: [135, 175], rise: [125, 165], keep: .3, rain: 1.3, talus: 2.3, rock: .7, belt: true}, // sivri zirve, bıçak gibi sırtlar
  testere: {climb: false, reach: [190, 240], rise: [95, 130], keep: .3, rain: 1.2, talus: 2.3, rock: .7, belt: true}, // uzun, testere dişli duvar
  igneler: {climb: false, reach: [105, 140], rise: [48, 74], keep: .45, rain: .25, talus: 6, rock: .75}, // yan yana dikilen kaya sütunları
  masa: {climb: true, reach: [135, 170], rise: [62, 84], keep: .3, rain: .35, talus: 4, rock: .75, trail: true}, // düz tepeli, basamaklı kayalık
  kubbe: {climb: true, reach: [185, 230], rise: [62, 82], keep: .3, rain: .55, talus: .68, rock: .7}, // yatık, oluklu, yeşil
  hilal: {climb: true, reach: [170, 205], rise: [66, 84], keep: .28, rain: .6, talus: 2.2, rock: .72, trail: true}, // hilal gibi, içi oyuk: dışından çıkılır
};
const ORDER = ['sivri', 'masa', 'testere', 'kubbe', 'igneler', 'hilal']; // komşular farklı olsun diye sırayla
export const STYLE_NAMES = Object.keys(STYLES);

// Hikâyenin yürünen yolları: [nereden, nereye, iki yanda korunan genişlik (m)]
const ROUTES = [
  ['St. Aldric Manastırı', 'Coldharbour', 26], ['Coldharbour', 'Sessizlik Manastırı', 95], ['Sessizlik Manastırı', 'Son Işık Feneri', 34],
  ['Sisli Koy Feneri', 'Nettlecombe', 34], ['Nettlecombe', 'Ravensgate', 34], ['Ravensgate', 'Sis Kulübesi', 60],
];
const TOWN = {cap: 215, town: 125, village: 88, estate: 90, abbey: 38, light: 38, forest: 38, shrine: 24}; // yerleşimin çevresi (m)

const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
const ease = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
const mix = (a, b, t) => a + (b - a) * t;
const meters = (a, b) => 2 * Math.asin(Math.min(1, Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]) / 2)) * R;

// Her köşenin dağ türü (0 = dağ değil, k + 1 = STYLE_NAMES[k]) ve kar oranı: taşın rengi (planet.gd ROCKS)
export const STYLE = Array.from({length: 6}, () => new Uint8Array(GV * GV)), SNOWY = Array.from({length: 6}, () => new Uint8Array(GV * GV));

const CLAIM = Array.from({length: 6}, () => new Float32Array(GV * GV)); // köşe bir dağın ne kadar içinde (0..1): sonraki dağ onu bozmasın
function claimed(d) { const {f, gi, gj} = gridPos(...d), i = gi | 0, j = gj | 0, u = gi - i, v = gj - j, c = CLAIM[f], k = j * GV + i; return (c[k] * (1 - u) + c[k + 1] * u) * (1 - v) + (c[k + GV] * (1 - u) + c[k + GV + 1] * u) * v; }

// Dokunulmayacak yerler: [yön, yarıçap (m)]
function keepers() {
  const list = [], at = (name) => vnorm(regions.find(q => q.n === name).d);
  for (let f = 0; f < 6; f++) for (let ix = 0; ix < GV * GV; ix++) if (PAVED.has(Ty[f][ix]) || Ty[f][ix] === GI.t) list.push([[DIR[f][ix * 3], DIR[f][ix * 3 + 1], DIR[f][ix * 3 + 2]], 4]);
  for (const r of recs) list.push([r.d, 5 + Math.hypot(r._hx, r._hz)]);
  for (const r of regions) list.push([vnorm(r.d), TOWN[r.k]]);
  const line = (a, b, wide) => { const n = Math.ceil(meters(a, b) / 8); for (let i = 0; i <= n; i++) list.push([vnorm(vadd(vsc(a, 1 - i / n), vsc(b, i / n))), wide]); };
  for (const [a, b, wide] of ROUTES) line(at(a), at(b), wide);
  const tower = vnorm(citadelDetails().at);
  list.push([SITE, 70], [tower, 200]);
  line(at('Sis Kulübesi'), tower, 90); // kulenin yükselişi buradan izlenir
  line(at('Ravensgate'), tower, 60);
  return list;
}

function noiseOf(seed) {
  const r = mulberry32(seed), v = Float32Array.from({length: 4096}, () => r()), at = (i, j) => v[(Math.imul(i, 73) + Math.imul(j, 1179)) & 4095];
  const n = (x, y) => { const i = Math.floor(x), j = Math.floor(y), a = x - i, b = y - j, u = a * a * (3 - 2 * a), w = b * b * (3 - 2 * b); return (at(i, j) * (1 - u) + at(i + 1, j) * u) * (1 - w) + (at(i, j + 1) * (1 - u) + at(i + 1, j + 1) * u) * w; };
  const fbm = (x, y, o) => { let s = 0, a = .5, t = 0; for (let k = 0; k < o; k++) { s += a * n(x + k * 31.7, y - k * 17.3); t += a; a *= .5; x *= 2.03; y *= 2.03; } return s / t; };
  const ridged = (x, y, o) => { let s = 0, a = .5, t = 0; for (let k = 0; k < o; k++) { const q = 1 - Math.abs(n(x + k * 31.7, y - k * 17.3) * 2 - 1); s += a * q * q; t += a; a *= .5; x *= 2.03; y *= 2.03; } return s / t; };
  return {n, fbm, ridged};
}

// Bir dağın çevresinin düz haritası: merkeze göre (x, z) metre ↔ gezegendeki yön
function patch(center, reach) {
  const [E, Z] = frameEZ(center), N = 2 * Math.ceil((reach + 25) / CELL) + 1, half = (N - 1) / 2 * CELL;
  return {center, N, half, dir: (x, z) => vnorm([0, 1, 2].map(k => center[k] * R + E[k] * x + Z[k] * z)),
    local: (d) => { const k = vdot(d, center); return [vdot(d, E) / k * R, vdot(d, Z) / k * R]; }};
}

// Hücrelerin korunan yerlere uzaklığı (m): yayılan dalga gibi iki geçişte
function distances(p, keep) {
  const {N, half, local, center} = p, far = half * 1.5, D = new Float32Array(N * N).fill(400);
  for (const [d, r] of keep) {
    if (vdot(d, center) < Math.cos((far + r) / R)) continue;
    const [x, z] = local(d), i0 = Math.round((x + half) / CELL), j0 = Math.round((z + half) / CELL), n = r > 12 ? Math.ceil(r / CELL) : 0;
    for (let j = Math.max(0, j0 - n); j <= Math.min(N - 1, j0 + n); j++) for (let i = Math.max(0, i0 - n); i <= Math.min(N - 1, i0 + n); i++) {
      const v = Math.hypot(i - i0, j - j0) * CELL - r; if (v <= 2 && v < D[j * N + i]) D[j * N + i] = Math.max(v, 0);
    }
  }
  const a = CELL, b = CELL * Math.SQRT2;
  for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) { const k = j * N + i; if (i) D[k] = Math.min(D[k], D[k - 1] + a); if (j) { D[k] = Math.min(D[k], D[k - N] + a); if (i) D[k] = Math.min(D[k], D[k - N - 1] + b); if (i < N - 1) D[k] = Math.min(D[k], D[k - N + 1] + b); } }
  for (let j = N - 1; j >= 0; j--) for (let i = N - 1; i >= 0; i--) { const k = j * N + i; if (i < N - 1) D[k] = Math.min(D[k], D[k + 1] + a); if (j < N - 1) { D[k] = Math.min(D[k], D[k + N] + a); if (i < N - 1) D[k] = Math.min(D[k], D[k + N + 1] + b); if (i) D[k] = Math.min(D[k], D[k + N - 1] + b); } }
  return D;
}

// Eteğinden zirvesine biçimi, 0..1 (x, z: merkeze göre m). Dönen işlev her tür için ayrı kurulur.
function shape(style, reach, rise, axis, noise, r) {
  const {fbm, ridged} = noise, ca = Math.cos(axis), sa = Math.sin(axis), ph = r() * 6.28;
  const warp = (x, z, m) => [x + (fbm(x / 55 + 9, z / 55, 3) - .5) * m, z + (fbm(x / 55, z / 55 + 23, 3) - .5) * m];
  const along = (x, z) => [x * ca + z * sa, -x * sa + z * ca]; // sırtın boyunca, sırta dik
  if (style === 'sivri') {
    const arms = 3 + Math.floor(r() * 3), bend = r() * 1.6 - .8;
    return (x0, z0) => {
      const [x, z] = warp(x0, z0, 46), d = Math.hypot(x, z) / reach, t = Math.atan2(z, x) + bend * d, arm = Math.pow(Math.abs(Math.cos((t - ph) * arms / 2)), 1.6);
      const q = 1 - d * (1.22 - .34 * arm); // kollar (sırtlar) dışarı uzanır, araları oyuktur
      if (q <= 0) return 0;
      return .13 * ease(0, .34, q) + .87 * Math.pow(clamp((q - .3) / .7, 0, 1), 1.12) * (.8 + .34 * ridged(x0 / 48, z0 / 48, 4));
    };
  }
  if (style === 'testere') {
    const thin = .3 + r() * .06;
    return (x0, z0) => {
      const [x, z] = warp(x0, z0, 50), [u, v] = along(x, z), end = 1 - ease(.62, 1, Math.abs(u) / reach), q = 1 - Math.abs(v + 16 * Math.sin(u / 48 + ph)) / (reach * thin);
      if (q <= 0 || end <= 0) return 0;
      const teeth = .58 + .5 * ridged(u / 58 + ph, 4.2, 3); // dişler
      return end * (.14 * ease(0, .3, q) + .86 * Math.pow(clamp((q - .24) / .76, 0, 1), .95) * teeth * (.86 + .24 * ridged(x0 / 34, z0 / 34, 3)));
    };
  }
  if (style === 'igneler') {
    const pillars = [], n = 9 + Math.floor(r() * 5);
    for (let k = 0; k < 400 && pillars.length < n; k++) {
      const a = r() * 6.283, d = Math.sqrt(r()) * reach * .62, w = 12 + r() * 9, q = {x: Math.cos(a) * d, z: Math.sin(a) * d, w, h: (.5 + .5 * r()) * (1 - .35 * d / reach / .62)};
      if (pillars.every(o => Math.hypot(o.x - q.x, o.z - q.z) > o.w + q.w + 11)) pillars.push(q); // aralarından geçilir
    }
    pillars[0].h = 1;
    return (x0, z0) => {
      const [x, z] = warp(x0, z0, 9), base = .2 * ease(1, .25, Math.hypot(x0, z0) / reach);
      let top = 0;
      for (const o of pillars) { const d = Math.hypot(x - o.x, z - o.z) / o.w; if (d < 1.25) top = Math.max(top, o.h * (.93 * ease(1.18, .62, d) + .07 * ease(.6, 0, d))); }
      return base + top * (1 - base);
    };
  }
  if (style === 'masa') {
    const flat = .4 + r() * .05, step = .42 + r() * .12;
    return (x0, z0) => {
      const [x, z] = warp(x0, z0, 58), d = Math.hypot(x, z * (1.05 + .16 * Math.sin(ph))) / reach;
      return .2 * ease(1, flat + .2, d) + (step * ease(flat + .19, flat + .11, d) + (1 - step) * ease(flat + .07, flat - .01, d)) * .77 + .03 * fbm(x0 / 30, z0 / 30, 2); // etek, iki kayalık basamak, düz tepe
    };
  }
  if (style === 'kubbe') return (x0, z0) => {
    const [x, z] = warp(x0, z0, 60), [u, v] = along(x, z), d = Math.hypot(u, v * 1.18) / reach;
    return ease(1, .04, d) * (.86 + .2 * fbm(x0 / 60, z0 / 60, 3));
  };
  const open = r() * 6.283, ring = .42; // hilal: açık yanı, halkanın yeri
  return (x0, z0) => {
    const [x, z] = warp(x0, z0, 36), d = Math.hypot(x, z) / reach, t = Math.abs(((Math.atan2(z, x) - open + 9.4248) % 6.2832) - 3.1416), gap = 1 - ease(2.0, 2.62, t);
    const wall = d < ring ? .1 + .9 * ease(ring - .2, ring, d) : ease(1, ring - .06, d);
    return mix(.12 * ease(1, .5, d), wall, gap) * (.9 + .14 * fbm(x0 / 40, z0 / 40, 3));
  };
}

// Hidrolik erozyon: damlalar yokuş aşağı akar. W: nerede ne kadar işlesin (0..1)
const BRUSH = []; for (let a = -2; a <= 2; a++) for (let b = -2; b <= 2; b++) { const w = 1 - Math.hypot(a, b) / 2.6; if (w > 0) BRUSH.push([a, b, w]); }
const BRUSH_SUM = BRUSH.reduce((s, q) => s + q[2], 0);
function erode(h, W, N, drops, r) {
  const brush = BRUSH.map(([a, b]) => a * N + b), weight = BRUSH.map(q => q[2] / BRUSH_SUM), n = brush.length;
  for (let k = 0; k < drops; k++) {
    let x = 4 + r() * (N - 9), y = 4 + r() * (N - 9), dx = 0, dy = 0, speed = 1, water = 1, soil = 0;
    if (W[(y | 0) * N + (x | 0)] < .08) continue;
    for (let s = 0; s < 80; s++) {
      const i = x | 0, j = y | 0, u = x - i, v = y - j, c = j * N + i, a = h[c], b = h[c + 1], e = h[c + N], g = h[c + N + 1];
      dx = dx * .08 - ((b - a) * (1 - v) + (g - e) * v) * .92; dy = dy * .08 - ((e - a) * (1 - u) + (g - b) * u) * .92;
      const l = Math.hypot(dx, dy); if (l < 1e-6) break; dx /= l; dy /= l;
      const nx = x + dx, ny = y + dy; if (nx < 4 || ny < 4 || nx > N - 5 || ny > N - 5) break;
      const i2 = nx | 0, j2 = ny | 0, u2 = nx - i2, v2 = ny - j2, q = j2 * N + i2;
      const fall = (h[q] * (1 - u2) + h[q + 1] * u2) * (1 - v2) + (h[q + N] * (1 - u2) + h[q + N + 1] * u2) * v2 - (a * (1 - u) + b * u) * (1 - v) - (e * (1 - u) + g * u) * v;
      const carry = Math.max(-fall, .02) * speed * water * 2.2;
      if (soil > carry || fall > 0) { const put = (fall > 0 ? Math.min(fall, soil) : (soil - carry) * .25), w = put * W[c]; soil -= put; h[c] += w * (1 - u) * (1 - v); h[c + 1] += w * u * (1 - v); h[c + N] += w * (1 - u) * v; h[c + N + 1] += w * u * v; }
      else { const take = Math.min((carry - soil) * .3, -fall); for (let m = 0; m < n; m++) h[c + brush[m]] -= take * weight[m] * W[c + brush[m]]; soil += take; }
      speed = Math.min(6, Math.sqrt(Math.max(.01, speed * speed - fall * 2))); water *= .985; x = nx; y = ny;
    }
  }
}

// Fazla dik yamaç dökülür
function slump(h, W, N, talus, times) {
  const most = CELL * talus;
  for (let t = 0; t < times; t++) for (let y = 1; y < N - 1; y++) for (let x = 1; x < N - 1; x++) {
    const k = y * N + x; if (W[k] < .05) continue;
    let m = 0, to = 0; for (const o of [1, -1, N, -N]) { const e = h[k] - h[k + o]; if (e > m) { m = e; to = o; } }
    if (m > most && W[k + to] > .05) { const e = (m - most) * .4; h[k] -= e; h[k + to] += e; }
  }
}

const BELT = [8, 25]; // bu kadar metrelik yamaç şu kadar metreye gerilir

// Tek hücrelik çukur ve tümsekleri (erozyonun bıraktığı) hafifçe düzler
function soften(h, W, N) {
  const a = Float32Array.from(h);
  for (let y = 1; y < N - 1; y++) for (let x = 1; x < N - 1; x++) { const k = y * N + x; h[k] = mix(a[k], (a[k - 1] + a[k + 1] + a[k - N] + a[k + N]) / 4, .5 * W[k]); }
}

// Zirveye patika: dağın çevresinde dönerek yükselen, yarı genişliği WAY m olan set. Eğimi sabittir (GRADE).
const WAY = 6, BANK = 13, GRADE = .4;
function carve(p, h, W, top, foot) {
  const {N, half} = p, at = (x, z) => h[Math.round((z + half) / CELL) * N + Math.round((x + half) / CELL)];
  let best = null;
  for (let k = 0; k < 24; k++) { // en az toprak işi isteyen başlangıç; korunan yere girmesin
    const a0 = k / 24 * 6.283, line = []; let x = top[0], z = top[1], y = at(x, z), cost = 0, ok = true;
    let a = a0;
    for (let s = 0; s < 400; s++) {
      line.push([x, z, y]);
      const i = Math.round((z + half) / CELL) * N + Math.round((x + half) / CELL);
      if (W[i] === undefined || W[i] < .35) { ok = Math.abs(y - h[i]) < 4 && s > 20; break; }
      if (s > 12 && Math.abs(h[i] - y) < 1.5 && y < foot + (at(...top) - foot) * .18) break; // eteğe indi
      cost += Math.abs(h[i] - y);
      // Yamacın dışına doğru, hep biraz yana: yüksekliği patikanınkine eşit olan yer aranır
      let pick = null;
      for (let q = -6; q <= 6; q++) {
        const b = a + q * .12, nx = x + Math.cos(b) * CELL, nz = z + Math.sin(b) * CELL, v = at(nx, nz); if (v === undefined) continue;
        const near = line.length > 14 && line.slice(0, -14).some(o => Math.hypot(o[0] - nx, o[1] - nz) < WAY * 2 + 6 && Math.abs(o[2] - y) > 3) ? 40 : 0; // kendi üstünden geçmesin
        const c = Math.abs(v - (y - GRADE * CELL)) + Math.abs(q) * .12 + near; if (!pick || c < pick[0]) pick = [c, nx, nz, b];
      }
      if (!pick) { ok = false; break; }
      const v = at(pick[1], pick[2]); x = pick[1]; z = pick[2]; a = pick[3];
      y = clamp(v, y - GRADE * CELL, y + .12 * CELL);
      if (s === 399) ok = false;
    }
    if (ok && line.length > 10 && (!best || cost / line.length + line.length * .01 < best.cost)) best = {cost: cost / line.length + line.length * .01, line};
  }
  if (!best) return null;
  const line = best.line, D = new Float32Array(N * N).fill(99), Y = new Float32Array(N * N), n = Math.ceil((WAY + BANK) / CELL);
  for (let k = 0; k < 6; k++) for (let i = 1; i < line.length - 1; i++) for (const c of [0, 1, 2]) line[i][c] = (line[i - 1][c] + 2 * line[i][c] + line[i + 1][c]) / 4;
  for (const [x, z, y] of line) { const i0 = Math.round((x + half) / CELL), j0 = Math.round((z + half) / CELL); for (let j = Math.max(0, j0 - n); j <= Math.min(N - 1, j0 + n); j++) for (let i = Math.max(0, i0 - n); i <= Math.min(N - 1, i0 + n); i++) { const d = Math.hypot(i * CELL - half - x, j * CELL - half - z), q = j * N + i; if (d < D[q]) { D[q] = d; Y[q] = y; } } }
  for (let q = 0; q < N * N; q++) if (D[q] < WAY + BANK) h[q] = mix(h[q], Y[q], (1 - ease(WAY, WAY + BANK, D[q])) * ease(.1, .4, W[q]));
  return line;
}

function raise(center, style, keep, seed, size0 = 1) { // size0: dar yerde küçüğü

  const S = STYLES[style], r = mulberry32(seed), pick = ([a, b]) => a + (b - a) * r(), reach = pick(S.reach) * size0, rise = pick(S.rise) * mix(.45, 1, size0), p = patch(center, reach * 1.02), {N, half} = p;
  const h = new Float32Array(N * N), W = new Float32Array(N * N), F = new Float32Array(N * N), D = distances(p, keep), size = N * N;
  let sx = 0, sz = 0, sxz = 0;
  for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) { const x = i * CELL - half, z = j * CELL - half, v = sampleH(...p.dir(x, z)); h[j * N + i] = v; if (v > 45) { sx += x * x; sz += z * z; sxz += x * z; } }
  const before = Float32Array.from(h), axis = .5 * Math.atan2(2 * sxz, sx - sz), form = shape(style, reach, rise, axis, noiseOf(seed + 1), r); // axis: eski sırtın uzandığı yön
  for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) {
    const k = j * N + i, x = i * CELL - half, z = j * CELL - half, w = ease(FREE[0], FREE[1], D[k]) * ease(1.2, 7, h[k]) * (1 - ease(reach * .8, reach * 1.02, Math.hypot(x, z))) * (1 - claimed(p.dir(x, z)));
    W[k] = w;
    if (w > 0) { F[k] = form(x, z); h[k] += w * (rise * F[k] - Math.min(Math.max(0, h[k] - 14 - h[k] * S.keep), DROP * Math.max(0, D[k] - FREE[0]))); }
  }
  slump(h, W, N, S.talus, 6);
  erode(h, W, N, Math.round(size * S.rain), r);
  slump(h, W, N, S.talus, style === 'kubbe' ? 30 : 8);
  soften(h, W, N);
  let low = 0, n = 0; for (let k = 0; k < size; k++) if (W[k] > .02 && F[k] < .06) { low += h[k]; n++; }
  low = n ? low / n : 0;
  let top = 0; for (let k = 0; k < size; k++) if (W[k] > .5 && h[k] > h[top]) top = k;
  const summit = [top % N * CELL - half, Math.floor(top / N) * CELL - half];
  if (S.belt) { // kuşak: BELT'in içindeki yükseklikler dikey gerilir; yamaç nerede olursa olsun orada uçuruma döner
    const from = low + (h[top] - low) * .34;
    for (let k = 0; k < size; k++) h[k] += W[k] * (BELT[1] - BELT[0]) * clamp((h[k] - from) / BELT[0], 0, 1);
  }
  const trail = S.trail ? carve(p, h, W, summit, low, r) : null;
  forVerts(center, half * 1.4, (f, ix, dist, x, y, z) => {
    const [a, b] = p.local([x, y, z]), gx = (a + half) / CELL, gy = (b + half) / CELL; if (gx < 1 || gy < 1 || gx > N - 3 || gy > N - 3) return;
    const i = gx | 0, j = gy | 0, u = gx - i, v = gy - j, k = j * N + i, at = (m) => (m[k] * (1 - u) + m[k + 1] * u) * (1 - v) + (m[k + N] * (1 - u) + m[k + N + 1] * u) * v, w = at(W);
    if (w < .01) return;
    H[f][ix] += at(h) - at(before);
    CLAIM[f][ix] = Math.max(CLAIM[f][ix], ease(.04, .16, at(F)) * ease(0, .5, w));
    if (w > .25) STYLE[f][ix] = STYLE_NAMES.indexOf(style) + 1;
  });
  return {at: center, style, climb: S.climb, reach: Math.round(reach), top: p.dir(...summit), trail: trail?.map(([x, z]) => p.dir(x, z)) ?? null};
}

// ---- Zirveye çıkılıyor mu: oyunun kuralıyla (godot/planet/planet_move.gd ile aynı tut) ----
const WAYS = [[1, 0], [0, 1], [-1, 0], [0, -1], [1, 1], [-1, 1], [1, -1], [-1, -1]];
const CLIFF = 1.2, SLOPE = 1, SEA = .15, STEP = 2;
// Dağın çevresinden başlayıp yürünebilen her yere yayıl; varılan en yüksek yer ve zirve
export function climb(m) {
  const c = vnorm(m.at), [E, Z] = frameEZ(c), N = 2 * Math.ceil(m.reach * 1.1 / STEP) + 1, half = (N - 1) / 2 * STEP, h = new Float32Array(N * N), steep = new Float32Array(N * N);
  const dir = (x, z) => vnorm([0, 1, 2].map(k => c[k] * R + E[k] * x + Z[k] * z));
  for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) { const x = i * STEP - half, z = j * STEP - half, v = sampleH(...dir(x, z)); h[j * N + i] = v; steep[j * N + i] = Math.hypot(sampleH(...dir(x + .5, z)) - sampleH(...dir(x - .5, z)), sampleH(...dir(x, z + .5)) - sampleH(...dir(x, z - .5))); }
  const seen = new Uint8Array(N * N), queue = [];
  for (let q = 0; q < N; q++) for (const k of [q, (N - 1) * N + q, q * N, q * N + N - 1]) if (h[k] > SEA && steep[k] <= CLIFF && !seen[k]) { seen[k] = 1; queue.push(k); }
  for (let q = 0; q < queue.length; q++) { const k = queue[q], x = k % N, y = (k - x) / N; for (const [a, b] of WAYS) { const i = x + a, j = y + b; if (i < 0 || j < 0 || i >= N || j >= N) continue; const n = j * N + i, up = h[n] - h[k]; if (seen[n] || h[n] < SEA || up > SLOPE * STEP * Math.hypot(a, b) || (steep[n] > CLIFF && !(steep[k] > CLIFF && up < 0))) continue; seen[n] = 1; queue.push(n); } }
  const local = vnorm(m.top), x = vdot(local, E) / vdot(local, c) * R, z = vdot(local, Z) / vdot(local, c) * R, ring = []; // zirvenin çevresi
  let top = 0, high = 0;
  for (let k = 0; k < N * N; k++) { const a = k % N * STEP - half, b = Math.floor(k / N) * STEP - half; if (Math.hypot(a, b) > m.reach * .9 && h[k] > 1) ring.push(h[k]); if (Math.hypot(a - x, b - z) < 30) { top = Math.max(top, h[k]); if (seen[k]) high = Math.max(high, h[k]); } }
  const low = ring.sort((a, b) => a - b)[Math.floor(ring.length * .3)] ?? 0;
  return {part: Math.max(0, (high - low) / (top - low)), top, low};
}
export const right = (m, part, strict = 0) => m.climb ? part > .92 + strict : part < .75 - strict; // strict: üretirken pay bırakılır (sonraki dağ kıyısını biraz değiştirebilir)

// Zemin: dik yer kaya, tepedeki düzlük funda / çimen; patika toprak
function paint(list) {
  const cell = R * Math.PI / 2 / G;
  for (let f = 0; f < 6; f++) for (let j = 0; j < GV; j++) for (let i = 0; i < GV; i++) {
    const ix = j * GV + i, s = STYLE[f][ix]; if (!s) continue;
    const S = STYLES[STYLE_NAMES[s - 1]], h = H[f], t = Ty[f][ix], i0 = Math.max(0, i - 1), i1 = Math.min(G, i + 1), j0 = Math.max(0, j - 1), j1 = Math.min(G, j + 1);
    if (PAVED.has(t)) continue;
    const steep = Math.hypot((h[j * GV + i1] - h[j * GV + i0]) / (i1 - i0), (h[j1 * GV + i] - h[j0 * GV + i]) / (j1 - j0)) / cell;
    if (steep > S.rock) setT(f, ix, GI.r);
    else if (t === GI.r) setT(f, ix, h[ix] > 95 && !S.climb ? GI.r : GI.h);
    else if (h[ix] > 60 && (t === GI.o || t === GI.k)) setT(f, ix, GI.h); // orman yukarıda seyrelir
    SNOWY[f][ix] = Math.round(255 * ease(SNOW[0], SNOW[1], h[ix]) * (1 - .6 * ease(1.2, 2.2, steep)));
  }
  for (let f = 0; f < 6; f++) { // tek başına kalan kaya (ya da kayanın içindeki tek toprak) köşesi komşularına uyar
    const T = Uint8Array.from(Ty[f]);
    for (let j = 1; j < G; j++) for (let i = 1; i < G; i++) {
      const ix = j * GV + i; if (!STYLE[f][ix] || PAVED.has(T[ix])) continue;
      const near = [T[ix - 1], T[ix + 1], T[ix - GV], T[ix + GV], T[ix - GV - 1], T[ix - GV + 1], T[ix + GV - 1], T[ix + GV + 1]], rock = near.filter(t => t === GI.r).length;
      if (T[ix] === GI.r && rock < 3) setT(f, ix, near.find(t => t !== GI.r && !PAVED.has(t)) ?? GI.h);
      else if (T[ix] !== GI.r && rock > 5) setT(f, ix, GI.r);
    }
  }
  for (const m of list) if (m.trail) for (const d of m.trail) forVerts(d, 4.4, (f, ix) => { if (!PAVED.has(Ty[f][ix])) setT(f, ix, GI.d); });
}

export function raiseMountains(seed) {
  const keep = keepers(), r = mulberry32(seed * 31 + 5), list = [], tall = [], lost = [];
  for (let f = 0; f < 6; f++) for (let j = 1; j < G; j += 2) for (let i = 1; i < G; i += 2) { const ix = j * GV + i; if (H[f][ix] > COVER) tall.push([H[f][ix], [DIR[f][ix * 3], DIR[f][ix * 3 + 1], DIR[f][ix * 3 + 2]]]); }
  tall.sort((a, b) => b[0] - a[0]);
  const free = (d) => { let m = 1e9; for (const [q, w] of keep) { const c = meters(q, d) - w; if (c < m) m = c; if (m < 0) break; } return m; };
  // Dağ türünün sözünü tutmuyorsa (dar yerde patika sığmaz, sütun kısa kalır) geri alınır: başka biçimle, sonra başka türle denenir
  const old = [H, STYLE, CLAIM].map(l => l.map(a => a.slice()));
  const add = (d, style, size) => {
    const from = ORDER.indexOf(style);
    for (let t = 0; t < 9; t++) {
      const m = raise(d, ORDER[(from + Math.floor(t / 3)) % ORDER.length], keep, seed * 101 + list.length * 7 + t * 1009, size), ok = right(m, climb(m).part, .04);
      forVerts(d, m.reach * 1.6 + 60, (f, ix) => [H, STYLE, CLAIM].forEach((l, k) => { if (ok) old[k][f][ix] = l[f][ix]; else l[f][ix] = old[k][f][ix]; }));
      if (ok) return list.push(m);
    }
    lost.push(d);
  };
  // 1) Var olan sıradağlar: en yüksekten başlayıp aralarında boşluk kalmayana kadar
  let turn = 0;
  for (const [, d] of tall) {
    if (list.some(m => meters(m.at, d) < m.reach * .92) || lost.some(q => meters(q, d) < 40)) continue;
    const room = free(d); if (room < 20) continue;
    if (room < 42) add(d, 'kubbe', .75); // dar yerde yalnızca yatık tepe
    else add(d, ORDER[turn++ % ORDER.length], clamp(room / 115, .62, 1));
  }
  // 2) Düz yerlere yeni dağlar
  const spots = [], first = list.length;
  for (let k = 0; k < 4000; k++) { const y = 1 - 2 * (k + .5) / 4000, q = Math.sqrt(1 - y * y), a = k * 2.399963, d = [Math.cos(a) * q, y, Math.sin(a) * q], v = sampleH(...d); if (v > 7 && v < 40) spots.push(d); }
  for (let k = spots.length - 1; k > 0; k--) { const i = Math.floor(r() * (k + 1)); [spots[k], spots[i]] = [spots[i], spots[k]]; }
  for (const d of spots) {
    if (list.length - first >= EXTRA) break;
    if (list.some(m => meters(m.at, d) < m.reach + 170) || free(d) < 120) continue;
    add(d, ORDER[turn++ % ORDER.length]);
  }
  paint(list);
  for (const m of list) { m.height = Math.round(sampleH(...m.top)); m.at = m.at.map(v => +v.toFixed(5)); m.top = m.top.map(v => +v.toFixed(5)); m.trail = m.trail ? m.trail.length : 0; }
  return list;
}

// build_planet'in yazdığı araziyi geri oku (build_decor: aynı erozyonu yeniden hesaplamasın)
export function loadTerrain(seed, path = 'godot/planet/planet_terrain.bin') {
  const b = readFileSync(path); let o = 20;
  if (b.readInt32LE(4) !== seed) throw new Error(`${path} başka bir tohumla üretilmiş: önce build_planet.mjs ${seed}`);
  for (let f = 0; f < 6; f++) { const n = GV * GV; H[f].set(new Float32Array(b.buffer.slice(b.byteOffset + o, b.byteOffset + o + n * 4))); o += n * 4; Ty[f].set(b.subarray(o, o + n)); o += n; }
}
