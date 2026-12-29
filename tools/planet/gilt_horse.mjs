// Altın at (Act I; planet/planet_gilt_horse.gd): Yüzbaşı'nın koşarken altına dönmüş atı ve kabuğu kırılınca yükselen ruhu. Yeni bir model değil:
// köz atının (horse.mjs) üstüne kodla altın giydirilir: yüzeyinden SKIN kadar uzaktaki her yer altındır, içi doludur; o hacim tek bir yüzeye çevrilir
// (yüzey ağı: uzay küçük küplere bölünür, altının sınırından geçen küplere birer köşe konur). Yelenin telleri böylece kalın tutamlara döner.
// Çıktılar: godot/assets/horse/altin-kabuk.glb  dörtnalın POSE anında donmuş kabuk; parçalara (CHUNKS) bölünmüştür: her köşenin UV'si kendi parçasının
//           ortası (x, y), UV2'si ortasının z'si ve parçanın kenarına uzaklığı, rengi açıklığı (girintide 0'a iner). planet_gilt_shell.gdshader çatlakları ve dökülmeyi bunlardan yapar.
//           godot/assets/horse/at-ruhu.glb  aynı biçimde, daha dolgun ve yumuşak; atın kemiklerine bağlı: ruh onun hareketleriyle koşar.
// Çalıştırma (proje kökünden, ~10 sn; önce horse.mjs):  node tools/planet/gilt_horse.mjs, sonra godot --headless --path godot --import
import fs from 'fs';

const IN = process.env.AT_SON ?? 'godot/assets/horse/koz-at.glb', SHELL = 'godot/assets/horse/altin-kabuk.glb', SOUL = 'godot/assets/horse/at-ruhu.glb';
const SCALE = 3.2; // planet_horse.gd SCALE: buradaki bütün ölçüler metre
const POSE = ['dortnal', 0.56]; // hangi hareketin neresinde donmuş (0..1)
const CELL = 0.021, SOUL_CELL = 0.028; // küplerin boyu (m)
const SKIN = 0.014, SOUL_SKIN = 0.028; // atın üstündeki altının / ruhun ışığının kalınlığı (m)
const DRIPS = 16; // sarkan altın damlası
const CHUNKS = 150, RAGGED = 0.03; // parça sayısı, kenarlarının girintisi (m)

// --- vektör, dönüş (x, y, z, w) ---
const add = (a, b) => a.map((v, i) => v + b[i]), sub = (a, b) => a.map((v, i) => v - b[i]), mul = (a, k) => a.map(v => v * k), dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]], len = a => Math.hypot(...a), unit = a => mul(a, 1 / (len(a) || 1)), mix = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t);
const qmul = (a, b) => [a[3] * b[0] + a[0] * b[3] + a[1] * b[2] - a[2] * b[1], a[3] * b[1] - a[0] * b[2] + a[1] * b[3] + a[2] * b[0], a[3] * b[2] + a[0] * b[1] - a[1] * b[0] + a[2] * b[3], a[3] * b[3] - a[0] * b[0] - a[1] * b[1] - a[2] * b[2]];
const turn = (q, v) => { const t = mul(cross(q, v), 2); return add(add(v, mul(t, q[3])), cross(q, t)); }, inv = q => [-q[0], -q[1], -q[2], q[3]];
const random = (seed => () => { seed = (seed + 0x6D2B79F5) | 0; let t = Math.imul(seed ^ (seed >>> 15), 1 | seed); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; })(1837);

// --- köz atı ---
const file = fs.readFileSync(IN), size = file.readUInt32LE(12), g = JSON.parse(file.subarray(20, 20 + size)), bin = file.subarray(28 + size);
const read = i => { const a = g.accessors[i], v = g.bufferViews[a.bufferView], c = {SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4, MAT4: 16}[a.type], T = {5126: Float32Array, 5125: Uint32Array, 5123: Uint16Array, 5121: Uint8Array}[a.componentType], o = bin.byteOffset + (v.byteOffset ?? 0) + (a.byteOffset ?? 0); return new T(bin.buffer.slice(o, o + a.count * c * T.BYTES_PER_ELEMENT)); };
const part = g.meshes[0].primitives[0], P = read(part.attributes.POSITION), I = read(part.indices), J = read(part.attributes.JOINTS_0), Wraw = read(part.attributes.WEIGHTS_0), W = Wraw instanceof Float32Array ? Wraw : Float32Array.from(Wraw, v => v / (Wraw instanceof Uint16Array ? 65535 : 255));
const joints = g.skins[0].joints, names = joints.map(n => g.nodes[n].name), B = read(g.skins[0].inverseBindMatrices), POINTS = P.length / 3;
const point = i => [P[i * 3] * SCALE, P[i * 3 + 1] * SCALE, P[i * 3 + 2] * SCALE];

// --- 1) donduğu an: kemiklerin o andaki yeri, köşeler onlarla taşınır ---
const clip = g.animations.find(a => a.name === POSE[0]), T = joints.map(n => g.nodes[n].translation ?? [0, 0, 0]), Q = joints.map(n => g.nodes[n].rotation ?? [0, 0, 0, 1]);
for (const c of clip.channels) { const s = clip.samplers[c.sampler], time = read(s.input), values = read(s.output), f = Math.round(POSE[1] * (time.length - 1)), n = c.target.path === 'rotation' ? 4 : 3, i = joints.indexOf(c.target.node); (n === 4 ? Q : T)[i] = [...values.slice(f * n, f * n + n)]; }
const parent = joints.map(() => -1); joints.forEach((n, i) => (g.nodes[n].children ?? []).forEach(c => { parent[joints.indexOf(c)] = i; }));
const posed = [], go = i => posed[i] ??= parent[i] < 0 ? {t: T[i], q: Q[i]} : (p => ({t: add(p.t, turn(p.q, T[i])), q: qmul(p.q, Q[i])}))(go(parent[i])); joints.forEach((_, i) => go(i));
const inBone = (j, v) => [0, 1, 2].map(r => B[j * 16 + r] * v[0] + B[j * 16 + 4 + r] * v[1] + B[j * 16 + 8 + r] * v[2] + B[j * 16 + 12 + r]);
const still = Array.from({length: POINTS}, (_, i) => point(i)), frozenBody = still.map((_, i) => { const v = [P[i * 3], P[i * 3 + 1], P[i * 3 + 2]]; let sum = [0, 0, 0]; for (let k = 0; k < 4; k++) { const j = J[i * 4 + k], w = W[i * 4 + k]; if (w) sum = add(sum, mul(add(posed[j].t, turn(posed[j].q, inBone(j, v))), w * SCALE)); } return sum; });

const soft = (a, b, k) => { const h = Math.max(k - Math.abs(a - b), 0) / k; return Math.min(a, b) - h * h * k / 4; };
const nearest = (p, a, b, c) => { // noktanın üçgene uzaklığı (Ericson)
  const ab = sub(b, a), ac = sub(c, a), ap = sub(p, a), d1 = dot(ab, ap), d2 = dot(ac, ap); if (d1 <= 0 && d2 <= 0) return len(ap);
  const bp = sub(p, b), d3 = dot(ab, bp), d4 = dot(ac, bp); if (d3 >= 0 && d4 <= d3) return len(bp);
  const vc = d1 * d4 - d3 * d2; if (vc <= 0 && d1 >= 0 && d3 <= 0) return len(sub(ap, mul(ab, d1 / (d1 - d3))));
  const cp = sub(p, c), d5 = dot(ab, cp), d6 = dot(ac, cp); if (d6 >= 0 && d5 <= d6) return len(cp);
  const vb = d5 * d2 - d1 * d6; if (vb <= 0 && d2 >= 0 && d6 <= 0) return len(sub(ap, mul(ac, d2 / (d2 - d6))));
  const va = d3 * d6 - d5 * d4; if (va <= 0 && d4 - d3 >= 0 && d5 - d6 >= 0) return len(sub(bp, mul(sub(c, b), (d4 - d3) / (d4 - d3 + d5 - d6))));
  return Math.abs(dot(ap, unit(cross(ab, ac))));
};
/** Gövdenin skin kadar şişmiş hâli: her küpün köşesinde yüzeye uzaklık (eksi: içeride); dışarıdan ulaşılamayan her yer doludur */
function swell(body, skin, cell) {
  const near = skin + cell * 1.8, lo = [0, 1, 2].map(k => Math.min(...body.map(p => p[k])) - near - cell * 2), N = [0, 1, 2].map(k => Math.ceil((Math.max(...body.map(p => p[k])) + near + cell * 2 - lo[k]) / cell)), at = (x, y, z) => (z * N[1] + y) * N[0] + x, count = N[0] * N[1] * N[2], field = new Float32Array(count).fill(9);
  for (let t = 0; t < I.length; t += 3) {
    const a = body[I[t]], b = body[I[t + 1]], c = body[I[t + 2]], from = [0, 1, 2].map(k => Math.floor((Math.min(a[k], b[k], c[k]) - near - lo[k]) / cell)), to = [0, 1, 2].map(k => Math.ceil((Math.max(a[k], b[k], c[k]) + near - lo[k]) / cell));
    for (let z = from[2]; z <= to[2]; z++) for (let y = from[1]; y <= to[1]; y++) for (let x = from[0]; x <= to[0]; x++) { const o = at(x, y, z), d = nearest([lo[0] + x * cell, lo[1] + y * cell, lo[2] + z * cell], a, b, c) - skin; if (d < field[o]) field[o] = d; }
  }
  const out = new Uint8Array(count), stack = [0], steps = [1, -1, N[0], -N[0], N[0] * N[1], -N[0] * N[1]]; out[0] = 1;
  while (stack.length) { const o = stack.pop(); for (const step of steps) { const q = o + step; if (q >= 0 && q < count && !out[q] && field[q] > 0) { out[q] = 1; stack.push(q); } } }
  for (let i = 0; i < count; i++) if (field[i] > 0 && !out[i]) field[i] = -skin;
  // Girintiler: yüzeyden dışarı doğru gidince uzaklık ne kadar açılıyor? (önce bütün boşluğun yüzeye uzaklığı, iki geçişte yaklaşık)
  const gap = field.map(v => Math.max(v, 0)), around = []; for (const z of [-1, 0]) for (const y of [-1, 0, 1]) for (const x of [-1, 0, 1]) if (z < 0 || y < 0 || (y === 0 && x < 0)) around.push([(z * N[1] + y) * N[0] + x, Math.hypot(x, y, z) * cell]);
  for (const way of [1, -1]) for (let n = 0; n < count; n++) { const o = way > 0 ? n : count - 1 - n; for (const [step, far] of around) { const q = o + step * way; if (q >= 0 && q < count && gap[q] + far < gap[o]) gap[o] = gap[q] + far; } }
  const open = (p, n) => { let sum = 0; for (const d of [.04, .08, .14]) { const c = [0, 1, 2].map(k => Math.min(N[k] - 1, Math.max(0, Math.round((p[k] + n[k] * d - lo[k]) / cell)))); sum += Math.min(1, gap[at(...c)] / (d * .85)); } return sum / 3; };
  return {...net(field, N, lo, cell), open};
}

// --- 2) yüzey ağı ---
function net(field, N, lo, cell) {
  const at = (x, y, z) => (z * N[1] + y) * N[0] + x, index = new Int32Array(field.length).fill(-1), V = [], tris = [];
  const corners = [[0, 0, 0], [1, 0, 0], [0, 1, 0], [1, 1, 0], [0, 0, 1], [1, 0, 1], [0, 1, 1], [1, 1, 1]], edges = [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]], f = new Float32Array(8);
  for (let z = 0; z < N[2] - 1; z++) for (let y = 0; y < N[1] - 1; y++) for (let x = 0; x < N[0] - 1; x++) {
    let inside = 0; for (let i = 0; i < 8; i++) { const c = corners[i]; f[i] = field[at(x + c[0], y + c[1], z + c[2])]; if (f[i] < 0) inside++; } if (inside === 0 || inside === 8) continue;
    let sum = [0, 0, 0], n = 0; for (const [a, b] of edges) if (f[a] < 0 !== f[b] < 0) { sum = add(sum, mix(corners[a], corners[b], f[a] / (f[a] - f[b]))); n++; }
    index[at(x, y, z)] = V.length; V.push([0, 1, 2].map(k => lo[k] + ([x, y, z][k] + sum[k] / n) * cell));
  }
  for (let z = 1; z < N[2] - 1; z++) for (let y = 1; y < N[1] - 1; y++) for (let x = 1; x < N[0] - 1; x++) for (let k = 0; k < 3; k++) {
    const a = field[at(x, y, z)] < 0, b = field[at(x + (k === 0), y + (k === 1), z + (k === 2))] < 0; if (a === b) continue;
    const u = [0, 0, 0], w = [0, 0, 0]; u[(k + 1) % 3] = 1; w[(k + 2) % 3] = 1;
    const q = [[0, 0], [1, 0], [1, 1], [0, 1]].map(([m, n]) => index[at(x - u[0] * m - w[0] * n, y - u[1] * m - w[1] * n, z - u[2] * m - w[2] * n)]); if (q.includes(-1)) continue;
    if (a) tris.push([q[0], q[1], q[2]], [q[0], q[2], q[3]]); else tris.push([q[0], q[2], q[1]], [q[0], q[3], q[2]]);
  }
  // İki tur yumuşatma: basamak izleri gider
  const ring = V.map(() => new Set()); for (const t of tris) for (let k = 0; k < 3; k++) { ring[t[k]].add(t[(k + 1) % 3]); ring[t[k]].add(t[(k + 2) % 3]); }
  for (const pull of [.5, -.52, .5, -.52]) { const old = V.map(v => [...v]); ring.forEach((r, i) => { let s = [0, 0, 0]; for (const q of r) s = add(s, old[q]); V[i] = mix(old[i], mul(s, 1 / r.size), pull); }); }
  return {V, tris};
}
const normals = (points, tris) => { const n = points.map(() => [0, 0, 0]); for (const t of tris) { const f = cross(sub(points[t[1]], points[t[0]]), sub(points[t[2]], points[t[0]])); for (const i of t) { n[i][0] += f[0]; n[i][1] += f[1]; n[i][2] += f[2]; } } return n.map(unit); };

// --- 3) ruh: atın bağlandığı duruşta şişirilir; her köşesi çevresindeki gövde köşelerinin kemiklerine bağlanır ---
const {V, tris} = swell(still, SOUL_SKIN, SOUL_CELL), BOX = .06, REACH = .05, bins = new Map(), key = (x, y, z) => (x + 64) * 65536 + (y + 64) * 256 + z + 64;
still.forEach((v, i) => { const k = key(...v.map(q => Math.floor(q / BOX))); if (!bins.has(k)) bins.set(k, []); bins.get(k).push(i); });
const skin = V.map(v => {
  const c = v.map(q => Math.floor(q / BOX)), found = []; let least = 9;
  for (let ring = 1; ring < 4 && least > 1; ring++) { found.length = 0; for (let x = -ring; x <= ring; x++) for (let y = -ring; y <= ring; y++) for (let z = -ring; z <= ring; z++) for (const i of bins.get(key(c[0] + x, c[1] + y, c[2] + z)) ?? []) { const d = len(sub(still[i], v)); found.push([i, d]); if (d < least) least = d; } }
  const total = new Map(); for (const [i, d] of found) { const w = Math.max(1 - (d - least) / REACH, 0) ** 2; if (w) for (let k = 0; k < 4; k++) total.set(J[i * 4 + k], (total.get(J[i * 4 + k]) ?? 0) + W[i * 4 + k] * w); }
  const best = [...total].sort((a, b) => b[1] - a[1]).slice(0, 4), sum = best.reduce((s, b) => s + b[1], 0); while (best.length < 4) best.push([0, 0]); return best.map(([j, w]) => [j, w / sum]);
});

// --- 4) altın: donduğu duruşta ---
const {V: frozen, tris: gilt, open} = swell(frozenBody, SKIN, CELL);

// Erimiş altın: karnından ve bacaklarından donmuş damlalar sarkar, basan ayaklarının altında toprağa akıp göllenmiş
const gold = {V: [], tris: []};
{
  const FLOOR = -1.188, body = normals(frozen, gilt), drops = [], pool = [];
  for (let tries = 0; drops.length < DRIPS && tries < 4000; tries++) { const i = Math.floor(random() * frozen.length), v = frozen[i], long = .04 + .11 * random(); if (body[i][1] > -.75 || v[1] < -.8 || v[1] - long < FLOOR + .1 || drops.some(d => len(sub(d[0], v)) < .09)) continue; drops.push([add(v, [0, .012, 0]), long, .012 + .007 * random()]); }
  for (const toe of ['frontToe.L', 'frontToe.R', 'rearToe.L', 'rearToe.R']) { const list = frozenBody.filter((v, i) => v[1] < FLOOR + .05 && names[J[i * 4]] === toe && W[i * 4] > .5); if (!list.length) continue; const m = mul(list.reduce(add, [0, 0, 0]), 1 / list.length); for (let i = 0; i < 16; i++) { const a = random() * 6.283, r = i ? .14 + .3 * random() ** 1.5 : 0; pool.push([m[0] + Math.cos(a) * r, m[2] + Math.sin(a) * r * 1.3, i ? (.03 + .11 * random()) * (1.25 - r) : .17]); } }
  const lo = [-.9, FLOOR - .08, -1.8], N = [1.8, 1.9, 3.4].map(v => Math.ceil(v / CELL)), field = new Float32Array(N[0] * N[1] * N[2]).fill(9), at = (x, y, z) => (z * N[1] + y) * N[0] + x;
  const stamp = (c, reach, distance) => { const from = [0, 1, 2].map(k => Math.max(0, Math.floor((c[k] - reach[k] - lo[k]) / CELL))), to = [0, 1, 2].map(k => Math.min(N[k] - 1, Math.ceil((c[k] + reach[k] - lo[k]) / CELL))); for (let z = from[2]; z <= to[2]; z++) for (let y = from[1]; y <= to[1]; y++) for (let x = from[0]; x <= to[0]; x++) { const o = at(x, y, z), d = distance(lo[0] + x * CELL - c[0], lo[1] + y * CELL - c[1], lo[2] + z * CELL - c[2]); if (d < .1) field[o] = soft(field[o], d, .045); } };
  for (const [v, long, r] of drops) stamp(add(v, [0, -long / 2, 0]), [.08, long / 2 + .08, .08], (x, y, z) => { const t = Math.min(1, Math.max(0, .5 - y / long)), k = r * (1.25 - t * .75 + (t > .9 ? .35 : 0)); return Math.max(Math.hypot(x, y - long * (.5 - t), z) - k, 0) || Math.hypot(x, y - long * (.5 - t), z) - k; });
  for (const [x0, z0, r] of pool) stamp([x0, FLOOR, z0], [r + .1, .12, r + .1], (x, y, z) => (Math.hypot(x / r, y / (.018 + r * .11), z / r) - 1) * (.018 + r * .11));
  Object.assign(gold, net(field, N, lo, CELL));
}
const solid = frozen.length, all = [...gilt, ...gold.tris.map(t => t.map(k => k + solid))]; frozen.push(...gold.V);


// --- 5) parçalar: rastgele tohumlar, her üçgen en yakın tohumun ---
const seeds = []; while (seeds.length < CHUNKS) { const p = frozen[Math.floor(random() * frozen.length)]; if (seeds.every(s => len(sub(s, p)) > .07 + .12 * random())) seeds.push(p); else if (random() < .002) seeds.push(p); }
const owner = all.map(t => { const c = mul(add(add(frozen[t[0]], frozen[t[1]]), frozen[t[2]]), 1 / 3), j = [Math.sin(c[1] * 61 + c[2] * 37), Math.sin(c[2] * 53 + c[0] * 71), Math.sin(c[0] * 47 + c[1] * 59)].map(v => v * RAGGED / 2); let a = 9, o = 0; seeds.forEach((s, i) => { const d = Math.hypot(s[0] - c[0] - j[0], s[1] - c[1] - j[1], s[2] - c[2] - j[2]); if (d < a) { a = d; o = i; } }); return o; });
const middle = seeds.map(() => [0, 0, 0, 0]); all.forEach((t, i) => { for (const k of t) { const m = middle[owner[i]]; m[0] += frozen[k][0]; m[1] += frozen[k][1]; m[2] += frozen[k][2]; m[3]++; } });
const owners = frozen.map(() => new Set()); all.forEach((t, i) => t.forEach(k => owners[k].add(owner[i])));
const edgeOf = frozen.map((_, i) => owners[i].size > 1 ? 0 : 9); for (let round = 0; round < 12; round++) for (const t of all) for (let k = 0; k < 3; k++) { const a = t[k], b = t[(k + 1) % 3], d = len(sub(frozen[a], frozen[b])); if (edgeOf[b] + d < edgeOf[a]) edgeOf[a] = edgeOf[b] + d; if (edgeOf[a] + d < edgeOf[b]) edgeOf[b] = edgeOf[a] + d; }

// --- yaz ---
function write(out, {position, normal, uv, uv2, color, joint, weight, indices, name}) {
  const views = [], accessors = [], pieces = []; let offset = 0;
  const put = (array, type, componentType, target, extra = {}) => { const bytes = Buffer.from(array.buffer, array.byteOffset, array.byteLength), pad = (4 - bytes.length % 4) % 4; views.push({buffer: 0, byteOffset: offset, byteLength: bytes.length, ...(target ? {target} : {})}); pieces.push(bytes, Buffer.alloc(pad)); offset += bytes.length + pad; accessors.push({bufferView: views.length - 1, componentType, count: array.length / {SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4, MAT4: 16}[type], type, ...extra}); return accessors.length - 1; };
  const low = [9, 9, 9], high = [-9, -9, -9]; position.forEach((v, i) => { low[i % 3] = Math.min(low[i % 3], v); high[i % 3] = Math.max(high[i % 3], v); });
  const attributes = {POSITION: put(position, 'VEC3', 5126, 34962, {min: low, max: high}), NORMAL: put(normal, 'VEC3', 5126, 34962)};
  if (uv) { attributes.TEXCOORD_0 = put(uv, 'VEC2', 5126, 34962); attributes.TEXCOORD_1 = put(uv2, 'VEC2', 5126, 34962); }
  if (color) attributes.COLOR_0 = put(color, 'VEC4', 5126, 34962);
  if (joint) { attributes.JOINTS_0 = put(joint, 'VEC4', 5123, 34962); attributes.WEIGHTS_0 = put(weight, 'VEC4', 5126, 34962); }
  const json = {asset: {version: '2.0', generator: 'gilt_horse.mjs'}, scene: 0, meshes: [{name, primitives: [{attributes, indices: put(indices, 'SCALAR', 5125, 34963), material: 0}]}], materials: [{name, pbrMetallicRoughness: {metallicFactor: 0, roughnessFactor: .5}}]};
  if (joint) { const bind = read(g.skins[0].inverseBindMatrices); json.nodes = g.nodes.map(n => n.mesh === undefined ? {...n} : {mesh: 0, skin: 0, name}); json.scenes = g.scenes; json.skins = [{...g.skins[0], inverseBindMatrices: put(bind, 'MAT4', 5126)}]; }
  else { json.nodes = [{mesh: 0, name}]; json.scenes = [{nodes: [0]}]; }
  json.bufferViews = views; json.accessors = accessors; json.buffers = [{byteLength: offset}];
  let text = Buffer.from(JSON.stringify(json)); text = Buffer.concat([text, Buffer.alloc((4 - text.length % 4) % 4, 32)]);
  const head = Buffer.alloc(20), mid = Buffer.alloc(8); head.writeUInt32LE(0x46546c67, 0); head.writeUInt32LE(2, 4); head.writeUInt32LE(28 + text.length + offset, 8); head.writeUInt32LE(text.length, 12); head.writeUInt32LE(0x4e4f534a, 16); mid.writeUInt32LE(offset, 0); mid.writeUInt32LE(0x004e4942, 4);
  fs.writeFileSync(out, Buffer.concat([head, text, mid, ...pieces])); console.log(out, ((28 + text.length + offset) / 1e6).toFixed(1), 'MB', indices.length / 3, 'üçgen');
}
const facing = normals(frozen, all), lookup = new Map(), shade = frozen.map((v, i) => i < solid ? open(v, facing[i]) : 1), pos = [], nor = [], color = [], uv = [], uv2 = [], ind = [];
all.forEach((t, i) => t.forEach(k => { const id = k * CHUNKS * 2 + owner[i]; if (!lookup.has(id)) { const m = middle[owner[i]]; lookup.set(id, pos.length / 3); pos.push(...frozen[k]); nor.push(...facing[k]); color.push(shade[k], shade[k], shade[k], 1); uv.push(m[0] / m[3], m[1] / m[3]); uv2.push(m[2] / m[3], edgeOf[k]); } ind.push(lookup.get(id)); }));
if (!process.env.DENE) {
  write(SHELL, {name: 'kabuk', position: new Float32Array(pos), normal: new Float32Array(nor), uv: new Float32Array(uv), uv2: new Float32Array(uv2), color: new Float32Array(color), indices: new Uint32Array(ind)});
  write(SOUL, {name: 'ruh', position: new Float32Array(V.flat().map(v => v / SCALE)), normal: new Float32Array(normals(V, tris).flat()), joint: new Uint16Array(skin.flatMap(s => s.map(q => q[0]))), weight: new Float32Array(skin.flatMap(s => s.map(q => q[1]))), indices: new Uint32Array(tris.flat())});
}
