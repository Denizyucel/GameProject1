// Altın kurt: Meshy'nin yaptığı kurt (iskelete bağlı) ile yedi hazır hareketi tek dosyada birleşir. Meshy'de siyah kürklüydü, altını azdı:
// burada altın sırtından, alnından ve pençelerinden yayılır (X'in altını onu da sarmış), kürkü tel tel olur, gözleri ışır. Havada asılı kalan
// küçük parçalar silinir. Hareketlerde ayak ve beden yere oturur; koşunun adımı kısaltılır (oyundaki hızında ağır çekim gibi durmasın).
// Çalıştırma (proje kökünden, ~5 sn; ffmpeg ister):
//   node tools/planet/wolf.mjs   → godot/assets/enemies/kurt.glb, sonra godot --headless --path godot --import
// Yazılan "doğal hız" (boy 1 iken, m/sn) planet_wolf.gd PACE'tedir.
import fs from 'fs';
import os from 'os';
import path from 'path';
import {execFileSync} from 'child_process';

const DIR = 'public/models/Characters/Enemy/kurt/', OUT = process.env.KURT_OUT ?? 'godot/assets/enemies/kurt.glb', N = 1024, FPS = 60;
const SCALE = 1.8; // oyundaki boy çarpanı (planet_wolf.tscn)
// duty / reach / middle / lift / fold: pençelerin yolu yeniden çizilir (hazır yürüyüşte bir pençe yere hiç değmiyordu, koşuda kurt havada gidiyordu):
// yerde geçen pay, o sırada gittiği yol (model birimi), basışın ortası (z; ön, arka), havadaki kalkış ve katlanış. Bacak ona göre bükülür (IK).
// still: dört pençe yerde kalır, bacaklar bedeni izler.
// from / to: hareketin alınan yeri (sn). ground: 'her' = her karede en alçak noktası yerde, 'bir' = hepsi aynı kadar kayar. swing: salınımın payı
const CLIPS = [
  {name: 'idle', file: 'hazir', loop: true, ground: 'bir', still: true},
  {name: 'walk', file: 'yuru', loop: true, ground: 'bir', duty: 0.6, reach: 0.4, middle: [0.37, -0.05], lift: [0.075, 0.065], fold: [0.7, 0.35]},
  {name: 'run', file: 'kos', loop: true, ground: 'bir', swing: 0.85, duty: 0.27, reach: 0.38, middle: [0.43, -0.03], lift: [0.13, 0.12], fold: [0.9, 0.5]},
  {name: 'hirla', file: 'ulu', from: 0.3, to: 2.6, loop: true, seam: 0.35, ground: 'bir', still: true}, // başı yerde, dişleri açık
  {name: 'atil', file: 'atil', ground: 'bir'},
  {name: 'isir', file: 'isir', from: 0.72, to: 1.27, ground: 'bir'}, // 3,3 sn'lik hareketin yalnızca ısırığı
  {name: 'olum', file: 'olum', ground: 'her'},
  {name: 'irkil', file: 'olum', from: 0, to: 0.2, back: 0.22, ground: 'bir'}, // vurulunca: ölümün ilk anı, sonra geri
];
const GOLD = [[0, [58, 38, 14]], [0.3, [128, 88, 34]], [0.6, [204, 154, 74]], [1, [250, 222, 150]]];
const FUR = [[0, [15, 15, 17]], [0.5, [40, 38, 39]], [1, [96, 88, 82]]];
const EYE = [255, 196, 84];
const AXIS = [[-0.4, -0.04], [-0.25, -0.03], [0, 0], [0.3, 0.01], [0.42, 0.045]]; // model yana hafif eğri duruyor: bedenin ortası (z, x)

const smooth = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); }, clamp = x => Math.min(1, Math.max(0, x));
const add = (a, b) => a.map((v, i) => v + b[i]), sub = (a, b) => a.map((v, i) => v - b[i]), mul = (a, k) => a.map(v => v * k);
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const qmul = (a, b) => [a[3] * b[0] + a[0] * b[3] + a[1] * b[2] - a[2] * b[1], a[3] * b[1] - a[0] * b[2] + a[1] * b[3] + a[2] * b[0], a[3] * b[2] + a[0] * b[1] - a[1] * b[0] + a[2] * b[3], a[3] * b[3] - a[0] * b[0] - a[1] * b[1] - a[2] * b[2]];
const turn = (q, v) => { const u = [q[0], q[1], q[2]], t = mul(cross(u, v), 2); return add(add(v, mul(t, q[3])), cross(u, t)); }, inv = q => [-q[0], -q[1], -q[2], q[3]];
const norm = q => { const l = Math.hypot(...q); return q.map(v => v / l); };
const slerp = (a, b, t) => { let d = a.reduce((s, v, i) => s + v * b[i], 0); if (d < 0) { b = b.map(v => -v); d = -d; } if (d > 0.9995) return norm(a.map((v, i) => v + (b[i] - v) * t)); const o = Math.acos(d); return a.map((v, i) => (v * Math.sin((1 - t) * o) + b[i] * Math.sin(t * o)) / Math.sin(o)); };
const ramp = (list, t) => { let k = 0; while (k < list.length - 2 && t > list[k + 1][0]) k++; const [a, b] = [list[k], list[k + 1]], w = clamp((t - a[0]) / (b[0] - a[0])); return a[1].map((q, i) => q + (b[1][i] - q) * w); };
const hash = (x, y, z) => { let h = (x * 374761393 + y * 668265263 + z * 1440662683) | 0; h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967295; };
const noise = (x, y, z) => { const X = Math.floor(x), Y = Math.floor(y), Z = Math.floor(z), s = v => v * v * (3 - 2 * v), u = s(x - X), v = s(y - Y), w = s(z - Z), m = (a, b, t) => a + (b - a) * t; return m(m(m(hash(X, Y, Z), hash(X + 1, Y, Z), u), m(hash(X, Y + 1, Z), hash(X + 1, Y + 1, Z), u), v), m(m(hash(X, Y, Z + 1), hash(X + 1, Y, Z + 1), u), m(hash(X, Y + 1, Z + 1), hash(X + 1, Y + 1, Z + 1), u), v), w); };
const middle = z => { let k = 0; while (k < AXIS.length - 2 && z > AXIS[k + 1][0]) k++; const [a, b] = [AXIS[k], AXIS[k + 1]]; return a[1] + (b[1] - a[1]) * clamp((z - a[0]) / (b[0] - a[0])); };
const cloud = (x, y, z) => noise(x, y, z) * 0.55 + noise(x * 2.1 + 9, y * 2.1, z * 2.1) * 0.28 + noise(x * 4.3, y * 4.3 + 5, z * 4.3) * 0.17;

const run = (bytes, before, after, ext) => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'kurt-')), from = path.join(dir, 'a'), to = path.join(dir, 'b.' + ext); fs.writeFileSync(from, bytes);
  execFileSync('ffmpeg', ['-nostdin', '-v', 'error', ...before, '-i', from, ...after, to], {timeout: 30000}); const out = fs.readFileSync(to); fs.rmSync(dir, {recursive: true}); return out;
};
const decode = bytes => run(bytes, [], ['-vf', `scale=${N}:${N}:flags=area`, '-f', 'rawvideo', '-pix_fmt', 'rgb24'], 'raw');
const jpeg = raw => run(raw, ['-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', `${N}x${N}`], ['-q:v', '2', '-pix_fmt', 'yuvj444p'], 'jpg');
function open(file) {
  const f = fs.readFileSync(file), n = f.readUInt32LE(12), g = JSON.parse(f.subarray(20, 20 + n)), bin = f.subarray(28 + n);
  const view = i => { const v = g.bufferViews[i]; return bin.subarray(v.byteOffset ?? 0, (v.byteOffset ?? 0) + v.byteLength); };
  const read = i => { const a = g.accessors[i], v = g.bufferViews[a.bufferView], c = {SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4, MAT4: 16}[a.type], T = {5126: Float32Array, 5125: Uint32Array, 5123: Uint16Array, 5121: Uint8Array}[a.componentType]; if (v.byteStride && v.byteStride !== c * T.BYTES_PER_ELEMENT) throw Error('aralıklı veri'); const o = bin.byteOffset + (v.byteOffset ?? 0) + (a.byteOffset ?? 0); return new T(bin.buffer.slice(o, o + a.count * c * T.BYTES_PER_ELEMENT)); };
  return {g, view, read};
}

// --- model: havadaki parçalar silinir ---
const base = open(DIR + 'kurt.glb'), g = base.g, part = g.meshes[0].primitives[0], attr = part.attributes, P = base.read(attr.POSITION), UV = base.read(attr.TEXCOORD_0), J = base.read(attr.JOINTS_0), W = base.read(attr.WEIGHTS_0), I = base.read(part.indices), count = P.length / 3;
for (let i = 0; i < count; i++) if (P[i * 3 + 1] < 0.055 && P[i * 3 + 1] > -0.15 && P[i * 3 + 2] > 0.33) P[i * 3 + 1] = 0.055 - (0.055 - P[i * 3 + 1]) * 0.15; // çenenin altından sarkan tutam sakal gibi duruyordu
const boss = Int32Array.from({length: count}, (_, i) => i), find = i => { while (boss[i] !== i) i = boss[i] = boss[boss[i]]; return i; }, join = (a, b) => { a = find(a); b = find(b); if (a !== b) boss[a] = b; };
{ const seen = new Map(); for (let i = 0; i < count; i++) { const k = [0, 1, 2].map(c => Math.round(P[i * 3 + c] * 1e4)).join(); if (seen.has(k)) join(i, seen.get(k)); else seen.set(k, i); } }
for (let t = 0; t < I.length; t += 3) { join(I[t], I[t + 1]); join(I[t], I[t + 2]); }
const pieces = new Map(); for (let i = 0; i < count; i++) { const r = find(i); if (!pieces.has(r)) pieces.set(r, []); pieces.get(r).push(i); }
const sorted = [...pieces.values()].sort((a, b) => b.length - a.length), body = sorted[0], cells = new Map(), CELL = 0.02, key = p => p.map(v => Math.floor(v / CELL)).join();
const at = i => [P[i * 3], P[i * 3 + 1], P[i * 3 + 2]];
for (const i of body) { const k = key(at(i)); if (!cells.has(k)) cells.set(k, []); cells.get(k).push(i); }
const far = p => { let best = 1; const c = p.map(v => Math.floor(v / CELL)); for (let x = -1; x < 2; x++) for (let y = -1; y < 2; y++) for (let z = -1; z < 2; z++) for (const i of cells.get([c[0] + x, c[1] + y, c[2] + z].join()) ?? []) best = Math.min(best, Math.hypot(...sub(at(i), p))); return best; };
const loose = new Set(); let report = [];
for (const list of sorted.slice(1)) { const gap = Math.min(...list.map(i => far(at(i)))); const mid = mul(list.reduce((s, i) => add(s, at(i)), [0, 0, 0]), 1 / list.length); if (process.env.KURT_PARCA) report.push(`${list.length} köşe, bedene ${(gap * 1000).toFixed(1)} mm, yeri ${mid.map(v => v.toFixed(2))}`); if (gap > 0.006) list.forEach(i => loose.add(i)); }
const index = []; for (let t = 0; t < I.length; t += 3) if (!loose.has(I[t])) index.push(I[t], I[t + 1], I[t + 2]);
console.log(`${sorted.length} parça, havada duran ${loose.size} köşe silindi, ${index.length / 3} üçgen`); if (report.length) console.log(report.join('\n'));

// --- doku: her noktanın bedendeki yeri (altın nerede yayılacak) ---
const material = g.materials[part.material], image = t => g.textures[t.index].source, pick = t => base.view(g.images[image(t)].bufferView);
const color = decode(pick(material.pbrMetallicRoughness.baseColorTexture)), metal = decode(pick(material.pbrMetallicRoughness.metallicRoughnessTexture)), bump = decode(pick(material.normalTexture)), glow = Buffer.alloc(N * N * 3);
const place = new Float32Array(N * N * 3), known = new Uint8Array(N * N);
for (let t = 0; t < index.length; t += 3) {
  const v = [index[t], index[t + 1], index[t + 2]], p = v.map(at), w = v.map(i => [UV[i * 2] * N, UV[i * 2 + 1] * N]), area = (w[1][0] - w[0][0]) * (w[2][1] - w[0][1]) - (w[2][0] - w[0][0]) * (w[1][1] - w[0][1]); if (Math.abs(area) < 1e-9) continue;
  const lo = [0, 1].map(k => Math.floor(Math.min(...w.map(q => q[k])) - 1)), hi = [0, 1].map(k => Math.ceil(Math.max(...w.map(q => q[k])) + 1));
  for (let y = Math.max(0, lo[1]); y <= Math.min(N - 1, hi[1]); y++) for (let x = Math.max(0, lo[0]); x <= Math.min(N - 1, hi[0]); x++) {
    const X = x + 0.5, Y = y + 0.5, b = ((X - w[0][0]) * (w[2][1] - w[0][1]) - (w[2][0] - w[0][0]) * (Y - w[0][1])) / area, c = ((w[1][0] - w[0][0]) * (Y - w[0][1]) - (X - w[0][0]) * (w[1][1] - w[0][1])) / area, a = 1 - b - c, o = y * N + x, inside = a >= 0 && b >= 0 && c >= 0;
    const edge = Math.sqrt(Math.abs(area)), slack = -1.5 / Math.max(edge, 1); if (!inside && (known[o] || a < slack || b < slack || c < slack)) continue;
    for (let k = 0; k < 3; k++) place[o * 3 + k] = a * p[0][k] + b * p[1][k] + c * p[2][k]; known[o] = inside ? 2 : 1;
  }
}
let golden = 0, eyes = [];
for (let o = 0; o < N * N; o++) {
  if (!known[o]) continue;
  const [r, gr, b] = [color[o * 3], color[o * 3 + 1], color[o * 3 + 2]], [x, y, z] = [place[o * 3], place[o * 3 + 1], place[o * 3 + 2]], light = (0.3 * r + 0.59 * gr + 0.11 * b) / 255;
  const old = smooth(14, 40, r - b) * smooth(0.12, 0.24, light); // Meshy'nin koyduğu altın
  // Yayılan altın: sırt çizgisi, alın ve burun, pençeler; kenarı girintili
  const back = smooth(0.1, 0.24, y) * (1 - smooth(0.04, 0.12, Math.abs(x - middle(z)))) * (1 - smooth(0.2, 0.34, z)), face = smooth(0.33, 0.44, z) * smooth(-0.02, 0.04, x - middle(z)) * 0.9, paw = 1 - smooth(-0.31, -0.13, y);
  const spread = Math.max(back * 0.86, face, paw), grain = cloud(x * 26, y * 26, z * 20), edge = grain + spread * 0.75 - 0.86;
  const fresh = spread > 0.02 ? smooth(-0.015, 0.03, edge) : 0, rim = fresh > 0 && fresh < 1 || Math.abs(edge - 0.045) < 0.02 && spread > 0.02 ? 0.45 : 1, gold = Math.max(old, fresh);
  const crack = smooth(0.0, 0.05, Math.abs(noise(x * 60 + 3, y * 60, z * 46) - 0.5)); // altının içindeki kılcal çatlaklar
  const strand = noise(x * 420, y * 170 + z * 60, z * 95) * 0.6 + noise(x * 900, y * 300, z * 210) * 0.4; // kürk: tel tel, burundan kuyruğa
  const fur = ramp(FUR, clamp(light * 2.2 + (strand - 0.5) * 0.95 + 0.12)), shine = ramp(GOLD, clamp((old > fresh ? light * 1.25 : 0.34 + grain * 0.62) * (0.62 + 0.38 * crack) * rim + (strand - 0.5) * 0.12));
  const eye = r > 200 && r - b > 95 && z > 0.3 ? 1 : 0; if (eye) eyes.push([x, y, z]);
  for (let k = 0; k < 3; k++) { color[o * 3 + k] = Math.round(Math.min(255, fur[k] + (shine[k] - fur[k]) * gold)); glow[o * 3 + k] = Math.round(shine[k] * gold * 0.16); }
  metal[o * 3] = 255; metal[o * 3 + 1] = Math.round(205 + (78 + 60 * (1 - crack) - 205) * gold); metal[o * 3 + 2] = Math.round(235 * gold); if (gold > 0.5) golden++;
}
// Gözler: modelin sarı noktaları iki yanda; çevreleri ışır
const side = s => { const l = eyes.filter(e => Math.sign(e[0] - eyes.reduce((m, q) => m + q[0], 0) / eyes.length) === s); return l.length ? mul(l.reduce(add, [0, 0, 0]), 1 / l.length) : null; };
const pair = [side(-1), side(1)].filter(Boolean); console.log('altın payı', (golden / known.reduce((s, v) => s + (v ? 1 : 0), 0)).toFixed(2), 'göz', eyes.length, pair.map(p => p.map(v => v.toFixed(3)).join(' ')).join(' | '));
for (let o = 0; o < N * N; o++) if (known[o]) for (const e of pair) { const d = Math.hypot(place[o * 3] - e[0], place[o * 3 + 1] - e[1], place[o * 3 + 2] - e[2]), k = 1 - smooth(0.006, 0.011, d); if (k > 0) for (let c = 0; c < 3; c++) { glow[o * 3 + c] = Math.max(glow[o * 3 + c], Math.round(EYE[c] * k)); color[o * 3 + c] = Math.round(color[o * 3 + c] * (1 - k) + EYE[c] * k); } }

// --- hareketler ---
const nodes = g.nodes, up = nodes.map(() => -1); nodes.forEach((n, i) => (n.children ?? []).forEach(c => { up[c] = i; }));
const order = []; { const visit = i => { order.push(i); (nodes[i].children ?? []).forEach(visit); }; nodes.forEach((_, i) => { if (up[i] === -1) visit(i); }); }
for (const n of nodes) { if (n.matrix && n.matrix.some((v, i) => Math.abs(v - (i % 5 ? 0 : 1)) > 1e-5)) throw Error('matrisli düğüm ' + n.name); delete n.matrix; }
const restT = nodes.map(n => n.translation ?? [0, 0, 0]), restR = nodes.map(n => n.rotation ?? [0, 0, 0, 1]), byName = n => nodes.findIndex(q => q.name === n), root = byName('root');
const joints = g.skins[0].joints, bind = base.read(g.skins[0].inverseBindMatrices), few = []; for (let i = 0; i < count; i += 3) if (!loose.has(i)) few.push(i);
const forward = p => { const G = []; for (const i of order) G[i] = up[i] === -1 ? {t: p.t[i], r: p.r[i]} : {t: add(G[up[i]].t, turn(G[up[i]].r, p.t[i])), r: qmul(G[up[i]].r, p.r[i])}; return G; };
const local = few.map(i => [0, 1, 2, 3].map(k => { const w = W[i * 4 + k] / (W.BYTES_PER_ELEMENT === 4 ? 1 : W.BYTES_PER_ELEMENT === 2 ? 65535 : 255); if (w < 0.02) return null; const j = J[i * 4 + k], M = bind.subarray(j * 16, j * 16 + 16), q = at(i); return {w, n: joints[j], p: [0, 1, 2].map(c => M[c] * q[0] + M[4 + c] * q[1] + M[8 + c] * q[2] + M[12 + c])}; }).filter(Boolean));
const lowest = G => { let low = Infinity; for (const v of local) { let y = 0, s = 0; for (const {w, n, p} of v) { y += w * (G[n].t[1] + turn(G[n].r, p)[1]); s += w; } low = Math.min(low, y / s); } return low; };
// Bacaklar: [kalça / omuz, diz / dirsek, bilek, pençe]; bilekten aşağısı tek parça taşınır
const LEGS = [['clavicle.L', 'frontUpr.L', 'frontLeg.L_03', 'frontToe.L'], ['clavicle.R', 'frontUpr.R', 'frontLwr.R', 'frontToe.R'], ['rearUpr.L', 'rearLwr.L', 'rearHorselink.L', 'rearToe.L'], ['rearUpr.R', 'rearLwr.R', 'rearHorselink.R', 'rearToe.R']].map(l => l.map(byName));
const rest = forward({t: restT, r: restR}), paws = LEGS.map(l => { const j = joints.indexOf(l[3]), M = bind.subarray(j * 16, j * 16 + 16), list = []; for (let i = 0; i < count; i++) { let w = 0; for (let k = 0; k < 4; k++) if (J[i * 4 + k] === j) w += W[i * 4 + k] / (W.BYTES_PER_ELEMENT === 4 ? 1 : W.BYTES_PER_ELEMENT === 2 ? 65535 : 255); const q = at(i); if (w > 0.5 && !loose.has(i)) list.push([0, 1, 2].map(c => M[c] * q[0] + M[4 + c] * q[1] + M[8 + c] * q[2] + M[12 + c])); } if (!list.length) throw Error('pençe yok ' + nodes[l[3]].name); return list; });
const sole = (leg, q) => Math.min(...paws[leg].map(v => turn(q, v)[1])); // pençenin en alçak noktası, kemiğine göre
const len = a => Math.hypot(...a), unit = a => mul(a, 1 / (len(a) || 1)), dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2], axis = (a, r) => [...mul(a, Math.sin(r / 2)), Math.cos(r / 2)], between = (a, b) => norm([...cross(a, b), 1 + dot(a, b)]), wrap = (x, n) => ((x % n) + n) % n;
function bend(hip, knee, ankle, target) { // bilek hedefe gelir, diz aynı yana bükülür
  const a = len(sub(knee, hip)), b = len(sub(ankle, knee)), old = unit(sub(ankle, hip)), way = unit(sub(target, hip)), pole = unit(turn(between(old, way), sub(sub(knee, hip), mul(old, dot(sub(knee, hip), old)))));
  const d = Math.min((a + b) * 0.999, Math.max(Math.abs(a - b) * 1.001, len(sub(target, hip)))), x = (a * a + d * d - b * b) / (2 * d), k = add(add(hip, mul(way, x)), mul(pole, Math.sqrt(Math.max(0, a * a - x * x)))), e = add(hip, mul(way, d));
  const swing = between(old, way), upper = qmul(between(unit(turn(swing, sub(knee, hip))), unit(sub(k, hip))), swing), lower = qmul(between(unit(turn(swing, sub(ankle, knee))), unit(sub(e, k))), swing);
  return {upper, lower, miss: len(sub(e, target))};
}
function stride(spec, poses, length) {
  const {duty, reach, middle, lift, fold} = spec, T = poses.length - 1, all = poses.slice(0, -1).map(forward);
  const plans = LEGS.map(l => { const z = all.map(G => G[l[3]].t[2]), soft = z.map((_, i) => [-2, -1, 0, 1, 2].reduce((s, d) => s + z[wrap(i + d, T)], 0) / 5), front = soft.indexOf(Math.max(...soft)), back = soft.indexOf(Math.min(...soft)); return {z: z.reduce((s, v) => s + v, 0) / T, when: wrap(front + wrap(back - front, T) / 2, T) / T, x: all.reduce((s, G) => s + G[l[3]].t[0], 0) / T}; });
  const speed = spec.still ? 0 : reach / (duty * length);
  const goal = (k, f) => {
    if (spec.still) return {z: plans[k].z, y: 0, fold: 0, heel: 0}; // dururken dört pençe de yerde
    const pair = k >> 1, phase = wrap(f / T - plans[k].when + duty / 2, 1), zf = middle[pair] + reach / 2, zb = middle[pair] - reach / 2;
    if (phase < duty) return {z: zf - reach * phase / duty, y: 0, fold: 0, heel: smooth(0.72, 1, phase / duty)};
    const s = (phase - duty) / (1 - duty), v = -speed * (1 - duty) * length * 0.4, s2 = s * s, s3 = s2 * s, up = Math.sin(Math.PI * s ** 0.85);
    return {z: (2 * s3 - 3 * s2 + 1) * zb + (s3 - 2 * s2 + s) * v + (3 * s2 - 2 * s3) * zf + (s3 - s2) * v, y: lift[pair] * up ** 1.3, fold: fold[pair] * up ** 2, heel: 1 - smooth(0, 0.3, s)};
  };
  const solve = drop => {
    let miss = 0; const out = poses.map((p, f) => {
      const q = {t: [...p.t], r: [...p.r]}; q.t[root] = add(p.t[root], [0, -drop, 0]); const G = forward(q);
      LEGS.forEach(([hip, knee, ankle, toe], k) => {
        const plan = goal(k, f), low = qmul(axis([1, 0, 0], plan.fold + 0.5 * plan.heel), rest[ankle].r), paw = qmul(low, qmul(inv(rest[ankle].r), rest[toe].r)); // bilekten aşağısı dururkenki gibi, havada geriye katlanır, kalkarken topuk yükselir
        const hang = turn(qmul(low, inv(rest[ankle].r)), sub(rest[toe].t, rest[ankle].t)), end = [plans[k].x, plan.y - sole(k, paw), plan.z], b = bend(G[hip].t, G[knee].t, G[ankle].t, sub(end, hang)); if (plan.y === 0) miss = Math.max(miss, b.miss);
        const upper = qmul(b.upper, G[hip].r), lower = qmul(b.lower, G[knee].r); q.r[hip] = norm(qmul(inv(G[up[hip]].r), upper)); q.r[knee] = norm(qmul(inv(upper), lower)); q.r[ankle] = norm(qmul(inv(lower), low));
        for (let i = toe; i !== ankle; i = up[i]) q.r[i] = [...restR[i]];
      });
      return q;
    });
    return {out, miss};
  };
  let drop = 0, best = solve(0); while (best.miss > 0.003 && drop < 0.2) { drop += 0.004; best = solve(drop); } // pençeler yetişene kadar beden alçalır
  return {poses: best.out, speed, say: `beden ${(drop * SCALE * 100).toFixed(0)} cm alçaldı, yetişmeyen ${(best.miss * SCALE * 100).toFixed(1)} cm, basış sırası ${plans.map(p => p.when.toFixed(2)).join(' ')}`};
}
const clips = [];
for (const spec of CLIPS) {
  const src = open(DIR + spec.file + '.glb'), anim = src.g.animations[0], track = {}; let whole = 0;
  for (const c of anim.channels) { if (c.target.path === 'scale') continue; const s = anim.samplers[c.sampler], i = byName(src.g.nodes[c.target.node].name); if (i < 0) continue; const time = src.read(s.input); whole = Math.max(whole, time.at(-1)); (track[i] ??= {})[c.target.path] = {time, value: src.read(s.output)}; }
  const sample = (tr, t, n) => { let k = 0; while (k < tr.time.length - 2 && tr.time[k + 1] <= t) k++; const u = tr.time.length === 1 ? 0 : clamp((t - tr.time[k]) / (tr.time[k + 1] - tr.time[k])), A = [...tr.value.slice(k * n, k * n + n)], B = tr.time.length === 1 ? A : [...tr.value.slice(k * n + n, k * n + 2 * n)]; return n === 4 ? slerp(A, B, u) : A.map((v, i) => v + (B[i] - v) * u); };
  const pose = t => ({t: nodes.map((_, i) => i === root && track[i]?.translation ? sample(track[i].translation, t, 3) : [...restT[i]]), r: nodes.map((_, i) => track[i]?.rotation ? sample(track[i].rotation, t, 4) : [...restR[i]])});
  const mix = (a, b, k) => ({t: a.t.map((v, i) => i === root ? v.map((q, c) => q + (b.t[i][c] - q) * k) : v), r: a.r.map((q, i) => slerp(q, b.r[i], k))});
  const from = spec.from ?? 0, to = Math.min(spec.to ?? whole, whole); let length = to - from, frames = Math.round(length * FPS), poses = Array.from({length: frames + 1}, (_, f) => pose(from + length * f / frames));
  if (spec.seam) { const m = Math.round(spec.seam * FPS); for (let f = 0; f <= m; f++) poses[frames - m + f] = mix(poses[frames - m + f], pose(from - spec.seam * (1 - f / m) < 0 ? 0 : from - spec.seam * (1 - f / m)), smooth(0, 1, f / m)); }
  if (spec.back) { const m = Math.round(spec.back * FPS), last = poses.at(-1), first = poses[0]; for (let f = 1; f <= m; f++) poses.push(mix(last, first, smooth(0, 1, f / m))); frames += m; length += spec.back; }
  if (spec.swing) { // salınım, hareketin ortalama duruşuna doğru küçülür: adım kısalır
    const mean = nodes.map((_, i) => norm(poses.slice(0, -1).reduce((s, p) => { const q = p.r[i], d = q.reduce((t, v, k) => t + v * s[k], 0); return s.map((v, k) => v + (d < 0 ? -q[k] : q[k])); }, [0, 0, 0, 1e-6])));
    const mid = mul(poses.slice(0, -1).reduce((s, p) => add(s, p.t[root]), [0, 0, 0]), 1 / frames);
    for (const p of poses) { p.r = p.r.map((q, i) => slerp(mean[i], q, spec.swing)); p.t[root] = add(mid, mul(sub(p.t[root], mid), spec.swing)); }
  }
  // Yatay kayma: başı ve sonu bekleme duruşunun yerinde (bedeni oyunun kodu taşır)
  const start = poses[0].t[root], end = poses.at(-1).t[root], home = clips[0]?.home ?? start;
  if (!spec.loop) poses.forEach((p, f) => { const k = f / frames; for (const c of spec.name === 'olum' ? [] : [0, 2]) p.t[root][c] += home[c] - (start[c] + (end[c] - start[c]) * k); });
  const lows = poses.map(p => lowest(forward(p))), ordered = [...lows].sort((a, b) => a - b), one = spec.name === 'run' || !spec.loop ? ordered[Math.floor(lows.length * 0.06)] : lows.reduce((s, v) => s + v, 0) / lows.length;
  poses.forEach((p, f) => { p.t[root][1] -= spec.ground === 'her' ? lows[f] : one; });
  let say = '';
  if (spec.duty || spec.still) { const mid = LEGS.slice(0, 2).map(l => l[3]).concat(LEGS.slice(2).map(l => l[3])), h = poses.map(p => { const G = forward(p); return Math.min(...mid.map((t, k) => G[t].t[1] + sole(k, G[t].r))); }).sort((a, b) => a - b), base = h[Math.floor(h.length * 0.15)]; poses.forEach(p => { p.t[root][1] -= base; }); const done = stride(spec, poses, length); poses = done.poses; say = `doğal hız ${(done.speed * SCALE).toFixed(2)} m/sn, ${done.say}`; }
  if (spec.name === 'atil' || spec.name === 'isir') { const b = byName('spine_18'), z = poses.map(p => forward(p)[b].t); let best = 1, most = 0; for (let f = 1; f < z.length; f++) { const v = z[f][2] - z[f - 1][2]; if (v > most) { most = v; best = f; } } const reach = z.reduce((m, q, f) => q[2] > z[m][2] ? f : m, 0); say = `baş en hızlı ${(best / frames).toFixed(2)}, en ileride ${(reach / frames).toFixed(2)} (${(z[reach][2] * SCALE).toFixed(2)} m), yükselme ${(Math.max(...poses.map(p => p.t[root][1])) * SCALE - poses[0].t[root][1] * SCALE).toFixed(2)} m`; }
  clips.push({name: spec.name, length, poses, home: [...start]});
  console.log(`${spec.name.padEnd(6)} ${length.toFixed(2)} sn  ${say}`);
}

// --- yaz ---
const out = []; let size = 0; const push = bytes => { const gap = (4 - bytes.length % 4) % 4, from = size; out.push(bytes, Buffer.alloc(gap)); size += bytes.length + gap; return from; };
const doc = {asset: g.asset, scene: g.scene, scenes: g.scenes, nodes, meshes: [{name: 'kurt', primitives: [{attributes: {}, material: 0, mode: 4}]}], skins: [{...g.skins[0]}], accessors: [], bufferViews: [], images: [], textures: [], samplers: [{magFilter: 9729, minFilter: 9987, wrapS: 10497, wrapT: 10497}], animations: []};
const bytesOf = a => Buffer.from(a.buffer, a.byteOffset, a.byteLength), viewOf = (bytes, target) => { doc.bufferViews.push({buffer: 0, byteOffset: push(bytes), byteLength: bytes.length, ...(target ? {target} : {})}); return doc.bufferViews.length - 1; };
const accessor = (a, type, target, extra = {}) => { const c = {SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4, MAT4: 16}[type], componentType = {Float32Array: 5126, Uint32Array: 5125, Uint16Array: 5123, Uint8Array: 5121}[a.constructor.name]; doc.accessors.push({bufferView: viewOf(bytesOf(a), target), componentType, count: a.length / c, type, ...extra}); return doc.accessors.length - 1; };
for (const [name, i] of Object.entries(attr)) { const a = g.accessors[i], data = name === 'POSITION' ? P : base.read(i), extra = {}; if (a.normalized) extra.normalized = true; if (name === 'POSITION') { extra.min = a.min; extra.max = a.max; } doc.meshes[0].primitives[0].attributes[name] = accessor(data, a.type, 34962, extra); }
doc.meshes[0].primitives[0].indices = accessor(new (count > 65535 ? Uint32Array : Uint16Array)(index), 'SCALAR', 34963); doc.skins[0].inverseBindMatrices = accessor(bind, 'MAT4');
for (const [name, raw] of [['renk', color], ['metal', metal], ['normal', bump], ['isik', glow]]) { doc.images.push({name, mimeType: 'image/jpeg', bufferView: viewOf(jpeg(raw))}); doc.textures.push({sampler: 0, source: doc.images.length - 1}); }
doc.materials = [{name: 'kurt', doubleSided: true, pbrMetallicRoughness: {baseColorTexture: {index: 0}, metallicRoughnessTexture: {index: 1}, metallicFactor: 1, roughnessFactor: 1}, normalTexture: {index: 2}, emissiveTexture: {index: 3}, emissiveFactor: [1, 1, 1]}];
for (const {name, length, poses} of clips) {
  const time = accessor(Float32Array.from(poses, (_, f) => length * f / (poses.length - 1)), 'SCALAR', undefined, {min: [0], max: [length]}), a = {name, samplers: [], channels: []};
  const channel = (node, way, data, type) => { a.samplers.push({input: time, output: accessor(data, type), interpolation: 'LINEAR'}); a.channels.push({sampler: a.samplers.length - 1, target: {node, path: way}}); };
  channel(root, 'translation', Float32Array.from(poses.flatMap(p => p.t[root])), 'VEC3');
  for (const j of joints) { let last = null; const data = poses.flatMap(p => { let q = p.r[j]; if (last && q.reduce((s, v, k) => s + v * last[k], 0) < 0) q = q.map(v => -v); last = q; return q; }); channel(j, 'rotation', Float32Array.from(data), 'VEC4'); }
  doc.animations.push(a);
}
doc.buffers = [{byteLength: size}];
let json = Buffer.from(JSON.stringify(doc)); json = Buffer.concat([json, Buffer.alloc((4 - json.length % 4) % 4, 32)]);
const head = Buffer.alloc(20), inner = Buffer.alloc(8); head.writeUInt32LE(0x46546c67, 0); head.writeUInt32LE(2, 4); head.writeUInt32LE(28 + json.length + size, 8); head.writeUInt32LE(json.length, 12); head.writeUInt32LE(0x4e4f534a, 16); inner.writeUInt32LE(size, 0); inner.writeUInt32LE(0x004e4942, 4);
fs.writeFileSync(OUT, Buffer.concat([head, json, inner, ...out])); console.log(OUT, ((28 + json.length + size) / 1e6).toFixed(1), 'MB');
