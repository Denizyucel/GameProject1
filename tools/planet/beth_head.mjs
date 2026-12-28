// Beth'in (Ruh Kıran) oyundaki modeli: bedeni, zırhı, iskeleti ve hareketleri eskisi (Necromencer-kadin.glb), başı Meshy'deki ayrıntılı
// asılından (beth-asil.glb, "Hooded Shadow Priestess"; 1,6 milyon üçgen). Oyundaki model onun sadeleştirilmişiydi: yüzü birkaç üçgendi, göz
// kapakları boyaydı. Çalıştırma (proje kökünden; ffmpeg ister):
//   node tools/planet/beth_head.mjs   → godot/assets/character/necromancer-kadin.glb, sonra godot --headless --path godot --import
// Yüzeyler: 0 beden, 1 kapüşon / boyun / örgünün başı (asılın kendi dokusu), 2 yüz (yeni, sık doku: asılın dokusunda göze 22 nokta düşüyordu;
// gözler burada yeniden boyanır, dokunun yüzden geçen ek yeri kapatılır).
import fs from 'fs';
import os from 'os';
import path from 'path';
import {execFileSync} from 'child_process';
import {MeshoptSimplifier} from 'meshoptimizer';

const DIR = 'public/models/Characters/Necromencer/', BODY = DIR + 'Necromencer-kadin.glb', DETAIL = DIR + 'beth-asil.glb';
const OUT = process.env.BETH_OUT ?? 'godot/assets/character/necromancer-kadin.glb';
const TO_GAME = {scale: 0.89455275, move: [-0.00059587, 0.85046208, -0.00212195]}; // asılı oyundaki modelin üstüne oturtur (köşeleri birebir aynı)
const BUDGET = {eyes: 3500, face: 6000, rest: 24000}; // en çok kaç üçgen kalsın
const CENTER = [-0.0005, 1.545, -0.005], WIDE = 80; // yüzün dokusu: başın içindeki bu noktadan her yöne açılır, kenarı WIDE derece
const smooth = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); };
const add3 = (a, b, k = 1) => [a[0] + b[0] * k, a[1] + b[1] * k, a[2] + b[2] * k], minus = (a, b) => add3(a, b, -1);
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2], length = a => Math.hypot(a[0], a[1], a[2]);
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const unit = a => { const l = length(a) || 1; return [a[0] / l, a[1] / l, a[2] / l]; };

function load(file) {
  const d = fs.readFileSync(file), n = d.readUInt32LE(12), g = JSON.parse(d.subarray(20, 20 + n)), bin = d.subarray(28 + n);
  const acc = i => {
    const a = g.accessors[i], v = g.bufferViews[a.bufferView], c = {SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4, MAT4: 16}[a.type];
    const T = {5126: Float32Array, 5125: Uint32Array, 5123: Uint16Array, 5121: Uint8Array}[a.componentType], o = bin.byteOffset + (v.byteOffset || 0) + (a.byteOffset || 0);
    return new T(bin.buffer.slice(o, o + a.count * c * T.BYTES_PER_ELEMENT));
  };
  const p = g.meshes[0].primitives[0], m = {g, bin, index: acc(p.indices)};
  for (const k in p.attributes) m[k] = acc(p.attributes[k]);
  m.image = t => { const v = g.bufferViews[g.images[g.textures[t].source].bufferView]; return bin.subarray(v.byteOffset || 0, (v.byteOffset || 0) + v.byteLength); };
  m.at = i => [m.POSITION[i * 3], m.POSITION[i * 3 + 1], m.POSITION[i * 3 + 2]];
  m.normal = i => [m.NORMAL[i * 3], m.NORMAL[i * 3 + 1], m.NORMAL[i * 3 + 2]];
  return m;
}

// Aynı yerdeki köşeleri bir sayar: spot[köşe] → nokta; points → noktanın ilk köşesi
function weld(m, vertices) {
  const spot = new Int32Array(m.POSITION.length / 3).fill(-1), points = [], seen = new Map();
  const key = (p, d = [0, 0, 0]) => ((Math.round(p[0] * 5e4) + d[0] + 65536) * 131072 + Math.round(p[1] * 5e4) + d[1]) * 131072 + Math.round(p[2] * 5e4) + d[2] + 65536;
  const find = p => { for (let x = -1; x <= 1; x++) for (let y = -1; y <= 1; y++) for (let z = -1; z <= 1; z++) { const s = seen.get(key(p, [x, y, z])); if (s !== undefined && length(minus(m.at(points[s]), p)) < 1.2e-5) return s; } return -1; };
  for (const i of vertices) {
    if (spot[i] >= 0) continue;
    const p = m.at(i); let s = seen.get(key(p));
    if (s === undefined) { s = find(p); if (s < 0) { s = points.length; points.push(i); seen.set(key(p), s); } }
    spot[i] = s;
  }
  return {spot, points, find};
}

// ---- 1. Eski modelde başın sınırı: baştan gövdeye en ucuz kesim (en çok akış / en az kesim). Kıvrımın dibinden geçen kenar ucuzdur, ek görünmez
const old = load(BODY), fine = load(DETAIL);
for (let i = 0; i < fine.POSITION.length; i++) fine.POSITION[i] = fine.POSITION[i] * TO_GAME.scale + TO_GAME.move[i % 3];
const oldWeld = weld(old, old.index), oldTris = [];
for (let t = 0; t < old.index.length; t += 3) {
  const v = [old.index[t], old.index[t + 1], old.index[t + 2]], p = v.map(old.at), n = cross(minus(p[1], p[0]), minus(p[2], p[0]));
  oldTris.push({v, s: v.map(i => oldWeld.spot[i]), p, n: unit(n), mid: p.reduce((a, b) => add3(a, b, 1 / 3), [0, 0, 0])});
}
const edgeKey = (a, b) => a < b ? a * 4194304 + b : b * 4194304 + a;
function edgesOf(tris) { const e = new Map(); tris.forEach((t, i) => { for (let k = 0; k < 3; k++) { const q = edgeKey(t.s[k], t.s[(k + 1) % 3]); if (!e.has(q)) e.set(q, []); e.get(q).push(i); } }); return e; }
const oldEdges = edgesOf(oldTris);
{
  const isHead = t => t.mid[1] > 1.5 && Math.abs(t.mid[0]) < 0.115, isBody = t => t.mid[1] < 1.31 || Math.abs(t.mid[0]) > 0.17;
  const S = oldTris.length, T = S + 1, graph = Array.from({length: S + 2}, () => []);
  const link = (a, b, c, d = 0) => { graph[a].push({to: b, cap: c, back: graph[b].length}); graph[b].push({to: a, cap: d, back: graph[a].length - 1}); };
  oldTris.forEach((t, i) => { if (isHead(t)) link(S, i, 1e6); else if (isBody(t)) link(i, T, 1e6); });
  for (const [q, [a, b, ...more]] of oldEdges) {
    if (b === undefined) continue;
    const A = oldTris[a], B = oldTris[b], far = length(minus(old.at(oldWeld.points[Math.floor(q / 4194304)]), old.at(oldWeld.points[q % 4194304])));
    const angle = Math.acos(Math.min(1, Math.max(-1, dot(A.n, B.n)))) * 57.3, inward = dot(A.n, minus(B.mid, A.mid)) > 0;
    link(a, b, far * (inward ? 1 - 0.92 * smooth(15, 60, angle) : 1) + 1e-5, far * (inward ? 1 - 0.92 * smooth(15, 60, angle) : 1) + 1e-5);
    for (const c of more) link(a, c, 1, 1);
  }
  let total = 0;
  for (;;) { // Dinic
    const level = new Int32Array(S + 2).fill(-1), queue = [S]; level[S] = 0;
    for (const a of queue) for (const e of graph[a]) if (e.cap > 1e-9 && level[e.to] < 0) { level[e.to] = level[a] + 1; queue.push(e.to); }
    if (level[T] < 0) { oldTris.forEach((t, i) => { t.head = level[i] >= 0; }); break; }
    const next = new Int32Array(S + 2), trail = [];
    for (let a = S; ;) {
      if (a === T) { const f = Math.min(...trail.map(e => e.cap)); total += f; for (const e of trail) { e.cap -= f; graph[e.to][e.back].cap += f; } trail.length = 0; a = S; continue; }
      let e = null; while (next[a] < graph[a].length) { const q = graph[a][next[a]]; if (q.cap > 1e-9 && level[q.to] === level[a] + 1) { e = q; break; } next[a]++; }
      if (e) { trail.push(e); a = e.to; } else if (a === S) break; else { level[a] = -1; const q = trail.pop(); a = graph[q.to][q.back].to; next[a]++; }
    }
  }
  console.log('kesim', total.toFixed(3), '| başta kalan eski üçgen', oldTris.filter(t => t.head).length, '/', oldTris.length);
}
const seam = [...oldEdges].filter(([, l]) => new Set(l.map(i => oldTris[i].head)).size === 2).map(([q, l]) => ({a: Math.floor(q / 4194304), b: q % 4194304, tris: l}));
console.log('sınır kenarı', seam.length);

// ---- 2. Asılda aynı sınır: her eski kenarın yerine, iki ucu arasında asılın köşelerinden geçen en kısa yol. Sonra içi doldurulur
const near = i => fine.POSITION[i * 3 + 1] > 1.22 && Math.abs(fine.POSITION[i * 3]) < 0.33;
const kept = []; for (let t = 0; t < fine.index.length; t += 3) if (near(fine.index[t]) && near(fine.index[t + 1]) && near(fine.index[t + 2])) kept.push(fine.index[t], fine.index[t + 1], fine.index[t + 2]);
const fineWeld = weld(fine, kept), place = s => fine.at(fineWeld.points[s]);
const beside = Array.from({length: fineWeld.points.length}, () => []), fineEdges = new Map();
for (let t = 0; t < kept.length; t += 3) for (let k = 0; k < 3; k++) {
  const a = fineWeld.spot[kept[t + k]], b = fineWeld.spot[kept[t + (k + 1) % 3]], q = edgeKey(a, b); if (a === b) continue;
  if (!fineEdges.has(q)) { fineEdges.set(q, []); beside[a].push(b); beside[b].push(a); }
  fineEdges.get(q).push(t / 3);
}
const wall = new Set(), twin = new Map(); // twin: sınırdaki eski nokta → asıldaki noktası (birkaçı birebir yok: en yakınına oturur)
let farthest = 0;
for (const s of new Set(seam.flatMap(e => [e.a, e.b]))) {
  const p = old.at(oldWeld.points[s]); let q = fineWeld.find(p), d = 0;
  if (q < 0) { d = 9; for (let k = 0; k < fineWeld.points.length; k++) { const far = length(minus(place(k), p)); if (far < d) { d = far; q = k; } } }
  if (d > 0.002) throw new Error('eski köşe asılda yok'); twin.set(s, q);
  for (let i = 0; i < oldWeld.spot.length; i++) if (oldWeld.spot[i] === s) old.POSITION.set(place(q), i * 3);
}
for (const e of seam) {
  const from = twin.get(e.a), to = twin.get(e.b), A = place(from), B = place(to), along = minus(B, A), size = length(along);
  const off = p => { const k = Math.min(1, Math.max(0, dot(minus(p, A), along) / size / size)); return length(minus(p, add3(A, along, k))); };
  const cost = new Map([[from, 0]]), back = new Map(), open = new Map([[from, 0]]), done = new Set();
  while (open.size) {
    let best = -1, low = Infinity; for (const [s, c] of open) if (c < low) { low = c; best = s; }
    open.delete(best); done.add(best); if (best === to) break;
    for (const s of beside[best]) { if (done.has(s)) continue; const p = place(s), c = cost.get(best) + length(minus(p, place(best))) * (1 + off(p) / size * 20); if (!(cost.get(s) <= c) && off(p) < size + 0.003) { cost.set(s, c); back.set(s, best); open.set(s, c); } }
  }
  if (!done.has(to)) throw new Error('sınırda yol yok');
  e.line = [to]; while (e.line[0] !== from) e.line.unshift(back.get(e.line[0]));
  for (let k = 1; k < e.line.length; k++) wall.add(edgeKey(e.line[k - 1], e.line[k]));
  e.off = Math.max(...e.line.map(s => off(place(s)))); farthest = Math.max(farthest, e.off);
  if (process.env.SIZMA && e.off > 0.002) console.log('sapan', A.map(v => v.toFixed(3)).join(' '), '→', B.map(v => v.toFixed(3)).join(' '), (e.off * 1000).toFixed(1), e.line.length);
}
console.log('sınırın asıldaki köşesi', wall.size, '| eski kenardan en çok', (farthest * 1000).toFixed(1), 'binde birim');
let nose = 0; { let z = -9; for (let t = 0; t < kept.length; t += 3) { const p = fine.at(kept[t]); if (Math.abs(p[0]) < 0.01 && Math.abs(p[1] - 1.53) < 0.03 && p[2] > z) { z = p[2]; nose = t / 3; } } }
const inside = new Uint8Array(kept.length / 3), wave = [nose]; inside[nose] = 1;
for (const t of wave) for (let k = 0; k < 3; k++) {
  const q = edgeKey(fineWeld.spot[kept[t * 3 + k]], fineWeld.spot[kept[t * 3 + (k + 1) % 3]]); if (wall.has(q)) continue;
  for (const n of fineEdges.get(q) ?? []) if (!inside[n]) { inside[n] = 1; wave.push(n); }
}
{ // denetim: içeride kalan eski köşeler yalnızca başınkiler olmalı
  const got = new Set(); for (const t of wave) for (let k = 0; k < 3; k++) got.add(fineWeld.spot[kept[t * 3 + k]]);
  const head = new Set(), body = new Set(); for (const t of oldTris) for (const s of t.s) (t.head ? head : body).add(s);
  let missing = 0, leaked = 0; for (const s of head) if (!body.has(s)) { const q = fineWeld.find(old.at(oldWeld.points[s])); if (q >= 0 && !got.has(q)) missing++; } // kıvrımlardaki birkaç eski köşe asılda birebir yok
  for (const s of body) if (!head.has(s)) { const p = old.at(oldWeld.points[s]); if (p[1] > 1.22 && got.has(fineWeld.find(p))) leaked++; }
  console.log('asılın baş üçgeni', wave.length, '| eksik', missing, 'taşan', leaked);
  if (missing > 5 || leaked > 5) throw new Error('sınır sızdırıyor');
}

// ---- 3. Kemikler: yeni köşenin bağları, eski yüzeyin ona en yakın yerinden (yüzü aynı yana bakan) alınır
const cell = 0.04, grid = new Map(), cellKey = (x, y, z) => (x + 512) * 1048576 + (y + 512) * 1024 + z + 512;
oldTris.forEach(t => {
  if (t.mid[1] < 1.15 || Math.abs(t.mid[0]) > 0.4) return;
  const lo = [0, 1, 2].map(k => Math.floor(Math.min(...t.p.map(p => p[k])) / cell)), hi = [0, 1, 2].map(k => Math.floor(Math.max(...t.p.map(p => p[k])) / cell));
  for (let x = lo[0]; x <= hi[0]; x++) for (let y = lo[1]; y <= hi[1]; y++) for (let z = lo[2]; z <= hi[2]; z++) { const q = cellKey(x, y, z); if (!grid.has(q)) grid.set(q, []); grid.get(q).push(t); }
});
function closest(p, [a, b, c]) { // üçgenin p'ye en yakın noktası (köşe payları)
  const ab = minus(b, a), ac = minus(c, a), ap = minus(p, a), d1 = dot(ab, ap), d2 = dot(ac, ap); if (d1 <= 0 && d2 <= 0) return [1, 0, 0];
  const bp = minus(p, b), d3 = dot(ab, bp), d4 = dot(ac, bp); if (d3 >= 0 && d4 <= d3) return [0, 1, 0];
  const vc = d1 * d4 - d3 * d2; if (vc <= 0 && d1 >= 0 && d3 <= 0) { const v = d1 / (d1 - d3); return [1 - v, v, 0]; }
  const cp = minus(p, c), d5 = dot(ab, cp), d6 = dot(ac, cp); if (d6 >= 0 && d5 <= d6) return [0, 0, 1];
  const vb = d5 * d2 - d1 * d6; if (vb <= 0 && d2 >= 0 && d6 <= 0) { const w = d2 / (d2 - d6); return [1 - w, 0, w]; }
  const va = d3 * d6 - d5 * d4; if (va <= 0 && d4 - d3 >= 0 && d5 - d6 >= 0) { const w = (d4 - d3) / (d4 - d3 + d5 - d6); return [0, 1 - w, w]; }
  const all = 1 / (va + vb + vc); return [1 - (vb + vc) * all, vb * all, vc * all];
}
const mixBones = parts => { // [[köşe, pay], ...] → dört kemik
  const sum = new Map(); for (const [i, w] of parts) for (let k = 0; k < 4; k++) { const s = old.WEIGHTS_0[i * 4 + k] * w; if (s > 0) sum.set(old.JOINTS_0[i * 4 + k], (sum.get(old.JOINTS_0[i * 4 + k]) ?? 0) + s); }
  const four = [...sum].sort((a, b) => b[1] - a[1]).slice(0, 4), all = four.reduce((o, q) => o + q[1], 0);
  return {joints: [0, 1, 2, 3].map(k => four[k]?.[0] ?? 0), weights: [0, 1, 2, 3].map(k => (four[k]?.[1] ?? 0) / all)};
};
const bonesAt = new Map(); // sınırdaki noktada iki yüzey de aynı kemiklere bağlı olsun
for (const [s, q] of twin) bonesAt.set(q, mixBones([[oldWeld.points[s], 1]]));
for (const e of seam) { const far = [0]; for (let k = 1; k < e.line.length; k++) far.push(far[k - 1] + length(minus(place(e.line[k]), place(e.line[k - 1])))); e.far = far.map(f => f / far.at(-1)); e.line.forEach((s, k) => { if (!bonesAt.has(s)) bonesAt.set(s, mixBones([[oldWeld.points[e.a], 1 - e.far[k]], [oldWeld.points[e.b], e.far[k]]])); }); }
function bones(p, n, s) {
  if (bonesAt.has(s)) return bonesAt.get(s);
  const c = p.map(v => Math.floor(v / cell)); let best = null, low = Infinity;
  for (let r = 1; r <= 3 && !best; r++) for (let x = -r; x <= r; x++) for (let y = -r; y <= r; y++) for (let z = -r; z <= r; z++) for (const t of grid.get(cellKey(c[0] + x, c[1] + y, c[2] + z)) ?? []) {
    const w = closest(p, t.p), q = t.p.reduce((o, v, k) => add3(o, v, w[k]), [0, 0, 0]), far = length(minus(p, q)) + (dot(n, t.n) < 0.1 ? 0.02 : 0);
    if (far < low) { low = far; best = [t, w]; }
  }
  const out = mixBones(best[0].v.map((i, k) => [i, best[1][k]])); bonesAt.set(s, out); return out;
}

// ---- 4. Bölgeler: yüz (başın içinden dışa bakınca ilk görülen yüzey), içinde gözler; gerisi asılın kendi dokusuyla
const LIMIT = WIDE / 57.29578, toDisc = p => { const d = unit(minus(p, CENTER)), a = Math.acos(Math.min(1, Math.max(-1, d[2]))), r = Math.hypot(d[0], d[1]) || 1; return [0.5 + a / LIMIT * 0.485 * d[0] / r, 0.5 - a / LIMIT * 0.485 * d[1] / r, a]; };
const triAt = t => [kept[t * 3], kept[t * 3 + 1], kept[t * 3 + 2]];
function raster(size, tri, uv, each) { // uv: üç köşenin 0..1 yeri; each(nokta, paylar)
  const q = uv.map(a => [a[0] * size, a[1] * size]), A = (q[1][0] - q[0][0]) * (q[2][1] - q[0][1]) - (q[2][0] - q[0][0]) * (q[1][1] - q[0][1]); if (Math.abs(A) < 1e-9) return;
  const x0 = Math.max(0, Math.floor(Math.min(q[0][0], q[1][0], q[2][0]))), x1 = Math.min(size - 1, Math.ceil(Math.max(q[0][0], q[1][0], q[2][0]))), y0 = Math.max(0, Math.floor(Math.min(q[0][1], q[1][1], q[2][1]))), y1 = Math.min(size - 1, Math.ceil(Math.max(q[0][1], q[1][1], q[2][1])));
  for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) {
    const px = x + 0.5, py = y + 0.5, a = ((q[1][0] - px) * (q[2][1] - py) - (q[2][0] - px) * (q[1][1] - py)) / A, b = ((q[2][0] - px) * (q[0][1] - py) - (q[0][0] - px) * (q[2][1] - py)) / A, c = 1 - a - b;
    if (a >= -1e-3 && b >= -1e-3 && c >= -1e-3) each(y * size + x, a, b, c, tri);
  }
}
const FIRST = 700, depth = new Float32Array(FIRST * FIRST).fill(9), facing = [];
for (const t of wave) {
  const p = triAt(t).map(fine.at), uv = p.map(toDisc), n = unit(cross(minus(p[1], p[0]), minus(p[2], p[0]))), mid = p.reduce((a, b) => add3(a, b, 1 / 3), [0, 0, 0]);
  if (uv.some(q => q[2] > LIMIT * 1.02) || dot(n, minus(mid, CENTER)) <= 0) continue;
  const r = p.map(q => length(minus(q, CENTER))); facing.push({t, p, uv, r, mid, n});
  raster(FIRST, t, uv, (o, a, b, c) => { depth[o] = Math.min(depth[o], a * r[0] + b * r[1] + c * r[2]); });
}
const zone = new Map();
const isNeck = p => p[1] < 1.4605 && p[2] < 0.066 || p[1] < 1.455; // boyun ve yaka kendi dokusunda kalır
for (const f of facing) { const uv = toDisc(f.mid); if (uv[2] < LIMIT && !isNeck(f.mid) && length(minus(f.mid, CENTER)) < depth[Math.floor(uv[1] * FIRST) * FIRST + Math.floor(uv[0] * FIRST)] + 0.0025) zone.set(f.t, 'face'); }
{ // tek parça: burundan yayılır; içindeki küçük delikler (burun deliği, dudak arası) de yüzden sayılır
  const got = new Set([nose]), list = [nose], next = t => [0, 1, 2].flatMap(k => fineEdges.get(edgeKey(fineWeld.spot[kept[t * 3 + k]], fineWeld.spot[kept[t * 3 + (k + 1) % 3]])) ?? []);
  for (const t of list) for (const n of next(t)) if (zone.has(n) && !got.has(n)) { got.add(n); list.push(n); }
  for (const t of [...zone.keys()]) if (!got.has(t)) zone.delete(t);
  const seen = new Set(); for (const t of list) for (const n of next(t)) if (!zone.has(n) && !seen.has(n) && inside[n]) {
    const hole = [n]; seen.add(n); for (const h of hole) { if (hole.length > 4000) break; for (const m of next(h)) if (!zone.has(m) && !seen.has(m) && inside[m]) { seen.add(m); hole.push(m); } }
    if (hole.length <= 4000) for (const h of hole) zone.set(h, 'face');
  }
}
const eyeAt = p => Math.hypot((Math.abs(p[0] - CENTER[0]) - 0.0315) / 0.021, (p[1] - 1.5655) / 0.014) < 1;
for (const t of zone.keys()) if (eyeAt(triAt(t).map(fine.at).reduce((a, b) => add3(a, b, 1 / 3), [0, 0, 0]))) zone.set(t, 'eyes');

// ---- 5. Sadeleştirme. Yüzün köşeleri yeni dokuya göre (dikişsiz); bölgelerin ve gövdenin sınırı yerinde kalır
await MeshoptSimplifier.ready;
const points = fineWeld.points.length, faceP = new Float32Array(points * 3), faceN = new Float32Array(points * 3), faceU = new Float32Array(points * 2);
for (let s = 0; s < points; s++) { const p = place(s), uv = toDisc(p); faceP.set(p, s * 3); faceU[s * 2] = uv[0]; faceU[s * 2 + 1] = uv[1]; }
for (const t of zone.keys()) for (const i of triAt(t)) { const s = fineWeld.spot[i]; for (let k = 0; k < 3; k++) faceN[s * 3 + k] += fine.NORMAL[i * 3 + k]; }
for (let s = 0; s < points; s++) { const n = unit([faceN[s * 3], faceN[s * 3 + 1], faceN[s * 3 + 2]]); faceN.set(n, s * 3); }
const thin = (line, low = 0.0004) => { // sınır yolunun gerekli köşeleri
  const keep = new Set([0, line.length - 1]), split = (a, b) => { let best = 0, k = -1; const A = place(line[a]), d = minus(place(line[b]), A), l = dot(d, d) || 1; for (let i = a + 1; i < b; i++) { const p = minus(place(line[i]), A), q = length(minus(p, [d[0], d[1], d[2]].map(v => v * dot(p, d) / l))); if (q > best) { best = q; k = i; } } if (best > low) { keep.add(k); split(a, k); split(k, b); } };
  split(0, line.length - 1); return [...keep].sort((a, b) => a - b).map(k => line[k]);
};
const fixed = new Set(seam.flatMap(e => thin(e.line))), zoneOf = new Int8Array(points).fill(-1), NAMES = ['eyes', 'face', 'rest'];
for (const t of wave) { const z = NAMES.indexOf(zone.get(t) ?? 'rest'); for (const i of triAt(t)) { const s = fineWeld.spot[i]; if (zoneOf[s] >= 0 && zoneOf[s] !== z) fixed.add(s); zoneOf[s] = z; } }
function simplify(name) {
  const face = name !== 'rest', P = face ? faceP : fine.POSITION, N = face ? faceN : fine.NORMAL, U = face ? faceU : fine.TEXCOORD_0, n = P.length / 3, extra = new Float32Array(n * 5), lock = new Uint8Array(n), list = [];
  for (let i = 0; i < n; i++) extra.set([N[i * 3], N[i * 3 + 1], N[i * 3 + 2], U[i * 2], U[i * 2 + 1]], i * 5);
  for (const t of wave) if ((zone.get(t) ?? 'rest') === name) for (const i of triAt(t)) { const s = fineWeld.spot[i], v = face ? s : i; list.push(v); if (fixed.has(s)) lock[v] = 1; }
  const [index, error] = MeshoptSimplifier.simplifyWithAttributes(Uint32Array.from(list), P, 3, extra, 5, [0.3, 0.3, 0.3, 0.3, 0.3], lock, Math.min(BUDGET[name] * 3, list.length), 0.05, []);
  console.log('sadeleşti', name, list.length / 3, '→', index.length / 3, 'hata', error.toFixed(5)); return index;
}
let eyesIndex, faceIndex, restIndex;

// ---- 6. Gövdede başın yeri açılır; sınırdaki üçgenler yeni köşelere göre yeniden örülür (arada çatlak kalmaz)
for (let round = 0; ; round++) {
  eyesIndex = simplify('eyes'); faceIndex = simplify('face'); restIndex = simplify('rest');
  const rim = new Map(), count = new Map(), put = (a, b) => { const q = edgeKey(a, b); count.set(q, (count.get(q) ?? 0) + 1); };
  for (const [index, spot] of [[eyesIndex, s => s], [faceIndex, s => s], [restIndex, i => fineWeld.spot[i]]]) for (let t = 0; t < index.length; t += 3) for (let k = 0; k < 3; k++) put(spot(index[t + k]), spot(index[t + (k + 1) % 3]));
  for (const [q, c] of count) if (c === 1) { const a = Math.floor(q / 4194304), b = q % 4194304; for (const [x, y] of [[a, b], [b, a]]) { if (!rim.has(x)) rim.set(x, []); rim.get(x).push(y); } }
  let broken = 0;
  for (const e of seam) { // sınırın sadeleşmiş hali: iki uç arasında, yalnızca bu yolun köşelerinden
    const own = new Set(e.line), from = e.line[0], to = e.line.at(-1), back = new Map([[from, -1]]), queue = [from];
    for (const s of queue) for (const n of rim.get(s) ?? []) if (own.has(n) && !back.has(n)) { back.set(n, s); queue.push(n); }
    if (!back.has(to)) { broken++; e.short = e.line; for (const s of e.line) fixed.add(s); continue; } // iki yol çakışıyor: köşelerin hepsi yerinde kalsın
    e.short = [to]; while (e.short[0] !== from) e.short.unshift(back.get(e.short[0]));
  }
  if (!broken || round) break; // ikinci turda kalanlar, iki sınır yolunun üst üste geçtiği yerler: boşluk değil
}
console.log('sınır köşesi', seam.reduce((o, e) => o + e.short.length - 1, 0));
const lines = new Map(seam.map(e => [edgeKey(e.a, e.b), e])), bodyIndex = [], added = {POSITION: [], NORMAL: [], TEXCOORD_0: [], JOINTS_0: [], WEIGHTS_0: []}, firstNew = old.POSITION.length / 3;
const bodyVertex = (p, n, uv, b) => { added.POSITION.push(...p); added.NORMAL.push(...n); added.TEXCOORD_0.push(...uv); added.JOINTS_0.push(...b.joints); added.WEIGHTS_0.push(...b.weights); return firstNew + added.POSITION.length / 3 - 1; };
for (const t of oldTris) {
  if (t.head) continue;
  if (![0, 1, 2].some(k => lines.has(edgeKey(t.s[k], t.s[(k + 1) % 3])))) { bodyIndex.push(...t.v); continue; }
  const ring = [], uvOf = i => [old.TEXCOORD_0[i * 2], old.TEXCOORD_0[i * 2 + 1]];
  for (let k = 0; k < 3; k++) {
    const a = t.v[k], b = t.v[(k + 1) % 3], e = lines.get(edgeKey(t.s[k], t.s[(k + 1) % 3])); ring.push({i: a});
    if (!e) continue;
    const line = e.a === t.s[k] ? e.short : [...e.short].reverse(), whole = e.a === t.s[k] ? e.line : [...e.line].reverse();
    for (const s of line.slice(1, -1)) { const f = whole.indexOf(s) / (whole.length - 1), ua = uvOf(a), ub = uvOf(b); ring.push({i: bodyVertex(place(s), unit(add3(old.normal(a).map(v => v * (1 - f)), old.normal(b), f)), [0, 1].map(c => ua[c] * (1 - f) + ub[c] * f), bonesAt.get(s))}); }
  }
  const all = i => i < firstNew ? {p: old.at(i), n: old.normal(i), uv: uvOf(i)} : {p: added.POSITION.slice((i - firstNew) * 3, (i - firstNew) * 3 + 3), n: added.NORMAL.slice((i - firstNew) * 3, (i - firstNew) * 3 + 3), uv: added.TEXCOORD_0.slice((i - firstNew) * 2, (i - firstNew) * 2 + 2)};
  const corners = t.v.map(all), third = c => corners.reduce((o, q) => o.map((v, k) => v + q[c][k] / 3), corners[0][c].map(() => 0));
  const mid = bodyVertex(third('p'), unit(third('n')), third('uv'), mixBones(t.v.map(i => [i, 1 / 3])));
  for (let k = 0; k < ring.length; k++) bodyIndex.push(ring[k].i, ring[(k + 1) % ring.length].i, mid);
}
for (const k in added) { const T = old[k].constructor, both = new T(old[k].length + added[k].length); both.set(old[k]); both.set(added[k], old[k].length); old[k] = both; }
console.log('gövde üçgeni', bodyIndex.length / 3, '| toplam', (bodyIndex.length + eyesIndex.length + faceIndex.length + restIndex.length) / 3);

// ---- 7. Yüzün dokusu: asılın boyası SIZE'lık sık bir dokuya dökülür. Yüzün sağından geçen ek yeri, öteki yarının aynasıyla kapatılır; kareli
// kenarlar yumuşatılır (renk yalnızca çizgi boyunca akar, çizgiler bulanmaz)
const SIZE = 1024, FINE = 2048;
const ffmpeg = (bytes, options, name = 'a') => { const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'beth-')), from = path.join(dir, name), to = path.join(dir, 'b.' + (options.at(-1) === 'rgb24' ? 'raw' : 'jpg')); fs.writeFileSync(from, bytes); const before = options.before ?? []; execFileSync('ffmpeg', ['-nostdin', '-v', 'error', ...before, '-i', from, ...options, to], {timeout: 60000}); const out = fs.readFileSync(to); fs.rmSync(dir, {recursive: true}); return out; };
const decode = t => ffmpeg(fine.image(t), ['-vf', 'scale=2048:2048', '-f', 'rawvideo', '-pix_fmt', 'rgb24']);
const jpeg = (raw, w) => { const o = ['-q:v', '2', '-pix_fmt', 'yuvj444p']; o.before = ['-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', `${w}x${w}`]; return ffmpeg(raw, o); };
const source = fine.g.materials[0].pbrMetallicRoughness, paint = decode(source.baseColorTexture.index), gloss = decode(source.metallicRoughnessTexture.index);
const read = (pixels, u, v, c) => { const x = Math.min(2046.999, Math.max(0, u * 2048 - 0.5)), y = Math.min(2046.999, Math.max(0, v * 2048 - 0.5)), i = Math.floor(x), j = Math.floor(y), a = x - i, b = y - j, o = (j * 2048 + i) * 3 + c; return (pixels[o] * (1 - a) + pixels[o + 3] * a) * (1 - b) + (pixels[o + 6144] * (1 - a) + pixels[o + 6147] * a) * b; };
const layer = (n = 3, size = SIZE) => Array.from({length: n}, () => new Float32Array(size * size));
let color = layer(); const shine = layer(1), spotAt = layer(3), bump = layer(3), from = layer(2), full = new Uint8Array(SIZE * SIZE), high = new Float32Array(SIZE * SIZE).fill(-9);
for (const f of facing) {
  if (!zone.has(f.t)) continue; const v = triAt(f.t);
  raster(SIZE, f.t, f.uv, (o, ...rest) => { const w = rest.slice(0, 3);
    const r = w[0] * f.r[0] + w[1] * f.r[1] + w[2] * f.r[2]; if (r < high[o]) return; high[o] = r; full[o] = 1;
    const u = w.reduce((q, k, i) => q + k * fine.TEXCOORD_0[v[i] * 2], 0), t = w.reduce((q, k, i) => q + k * fine.TEXCOORD_0[v[i] * 2 + 1], 0); from[0][o] = u; from[1][o] = t;
    for (let c = 0; c < 3; c++) { color[c][o] = read(paint, u, t, c); spotAt[c][o] = w.reduce((q, k, i) => q + k * f.p[i][c], 0); bump[c][o] = w.reduce((q, k, i) => q + k * faceN[fineWeld.spot[v[i]] * 3 + c], 0); }
    shine[0][o] = read(gloss, u, t, 1);
  });
}
function spread(fields, mask, times) { // boş noktaları komşularından doldurur (kenarda siyahlık kalmasın)
  let edge = []; const has = Uint8Array.from(mask);
  for (let n = 0; n < times; n++) {
    const fresh = []; for (let y = 1; y < SIZE - 1; y++) for (let x = 1; x < SIZE - 1; x++) { const o = y * SIZE + x; if (has[o]) continue; let c = 0; const s = fields.map(() => 0); for (const d of [-1, 1, -SIZE, SIZE]) if (has[o + d]) { c++; fields.forEach((f, k) => { s[k] += f[o + d]; }); } if (c) fresh.push([o, s.map(q => q / c)]); }
    if (!fresh.length) break; for (const [o, s] of fresh) { fields.forEach((f, k) => { f[o] = s[k]; }); has[o] = 1; }
  }
}
spread([...color, ...shine, ...spotAt, ...bump], full, 40);
function blur(field, r, mask = null) { // kutu bulanıklığı x 3 (mask: yalnızca bu noktalar sayılır)
  let a = Float32Array.from(field), w = mask ? Float32Array.from(mask) : new Float32Array(field.length).fill(1); if (mask) for (let o = 0; o < a.length; o++) a[o] *= w[o];
  const pass = (f, step, line) => { const out = new Float32Array(f.length); for (let l = 0; l < SIZE; l++) { let s = 0; const at = k => f[l * line + Math.min(SIZE - 1, Math.max(0, k)) * step]; for (let k = -r; k <= r; k++) s += at(k); for (let k = 0; k < SIZE; k++) { out[l * line + k * step] = s / (2 * r + 1); s += at(k + r + 1) - at(k - r); } } return out; };
  for (let n = 0; n < 3; n++) { a = pass(pass(a, 1, SIZE), SIZE, 1); w = pass(pass(w, 1, SIZE), SIZE, 1); }
  for (let o = 0; o < a.length; o++) a[o] /= w[o] || 1; return a;
}
const mirror = f => { const out = new Float32Array(f.length); for (let y = 0; y < SIZE; y++) for (let x = 0; x < SIZE; x++) out[y * SIZE + x] = f[y * SIZE + SIZE - 1 - x]; return out; };
{ // ek yerleri: dokunun yeri komşu noktada sıçrıyor
  const cut = new Float32Array(SIZE * SIZE);
  for (let y = 0; y < SIZE - 1; y++) for (let x = 0; x < SIZE - 1; x++) { const o = y * SIZE + x; for (const d of [1, SIZE]) if (full[o] && full[o + d] && Math.hypot(from[0][o] - from[0][o + d], from[1][o] - from[1][o + d]) * 2048 > 5) cut[o] = cut[o + d] = 1; }
  let wide = blur(cut, 5), near = wide.map(v => Math.min(1, v * 14)); near = blur(near, 2);
  for (let o = 0; o < near.length; o++) { const p = [spotAt[0][o], spotAt[1][o], spotAt[2][o]]; near[o] *= (1 - smooth(0.052, 0.06, Math.abs(p[0]))) * Math.max(smooth(1.466, 1.472, p[1]), smooth(0.066, 0.074, p[2])); } // yanlardaki saça dokunma
  const other = mirror(near), clean = Float32Array.from(near, v => v < 0.05 ? 1 : 0), cleanOther = mirror(clean);
  const heal = f => {
    const m = mirror(f), low = blur(f, 9, clean), lowOther = blur(m, 9, cleanOther), out = Float32Array.from(f);
    for (let o = 0; o < f.length; o++) { const k = near[o]; if (k < 0.004) continue; const q = Math.min(1, other[o] * 1.5), patch = (m[o] + low[o] - lowOther[o]) * (1 - q) + low[o] * q; out[o] = f[o] * (1 - k) + patch * k; }
    return out;
  };
  color = color.map(heal); shine[0] = heal(shine[0]);
}
for (let n = 0; n < 45; n++) color = color.map(f => { // eğrilik akışı
  const out = Float32Array.from(f);
  for (let y = 1; y < SIZE - 1; y++) for (let x = 1; x < SIZE - 1; x++) {
    const o = y * SIZE + x; if (!full[o]) continue;
    const dx = (f[o + 1] - f[o - 1]) / 2, dy = (f[o + SIZE] - f[o - SIZE]) / 2, xx = f[o + 1] + f[o - 1] - 2 * f[o], yy = f[o + SIZE] + f[o - SIZE] - 2 * f[o], xy = (f[o + SIZE + 1] + f[o - SIZE - 1] - f[o + SIZE - 1] - f[o - SIZE + 1]) / 4;
    out[o] = f[o] + 0.24 * (xx * dy * dy - 2 * dx * dy * xy + yy * dx * dx) / (dx * dx + dy * dy + 0.05);
  }
  return out;
});
// Gözler, kaşlar ve dudaklar yeniden çizilir. Yerler SIZE dokusunun noktasıyla, burundan dışa doğru (iki yan birbirinin aynası): [dışa, aşağı]
const MOUTH = {'-1': [[0, 643], [22, 642.4], [38, 647], [60, 658], [85, 672.5]], 1: [[0, 643], [24, 642.4], [42, 648], [62, 655], [85, 666]]}; // dudakların arası (modeldeki kıvrım; iki yanı az farklı)
const LIP_TOP = [[0, 625.5], [9, 623.8], [20, 624.2], [34, 630], [48, 640], [64, 652], [85, 667]], LIP_LOW = [[0, 678.5], [16, 677.5], [32, 672.5], [48, 667], [64, 664], [85, 668]];
{ // eski ruj silinir: yeri çevresindeki tenle dolar
  const keep = new Float32Array(SIZE * SIZE).fill(1), soft = new Float32Array(SIZE * SIZE);
  for (let y = 590; y < 720; y++) for (let x = 390; x < 634; x++) { const d = Math.hypot((x - 512) / 104, (y - 653) / (y < 653 ? 40 : 42)), o = y * SIZE + x; if (d < 1) keep[o] = 0; soft[o] = 1 - smooth(0.82, 1.02, d); }
  color = color.map(f => { const skin = blur(f, 14, keep), wide = blur(f, 30, keep), out = Float32Array.from(f); for (let o = 0; o < f.length; o++) if (soft[o] > 0) { const q = Number.isFinite(skin[o]) && skin[o] > 60 ? skin[o] : wide[o]; out[o] += (q - f[o]) * soft[o]; } return out; });
}
const LID = [[60, 450], [68, 444.5], [80, 439.5], [95, 435], [113, 431.8], [132, 429], [150, 427], [168, 425.5]]; // üst kapağın kenarı
const LOW = [[60, 450], [68, 453], [80, 455.5], [95, 457.2], [113, 457.2], [130, 453], [148, 444], [168, 425.5]]; // alt kapağın kenarı
const IRIS = {at: [113, 442.8], size: 17, pupil: 0.34}, BROW = [[36, 422], [60, 413], [90, 399], [118, 387], [138, 383]];
const curve = (list, u) => { // noktalardan geçen yumuşak çizgi
  let k = 0; while (k < list.length - 2 && u > list[k + 1][0]) k++;
  const slope = i => i <= 0 ? (list[1][1] - list[0][1]) / (list[1][0] - list[0][0]) : i >= list.length - 1 ? (list.at(-1)[1] - list.at(-2)[1]) / (list.at(-1)[0] - list.at(-2)[0]) : (list[i + 1][1] - list[i - 1][1]) / (list[i + 1][0] - list[i - 1][0]);
  const [a, b] = [list[k], list[k + 1]], w = b[0] - a[0], t = Math.min(1, Math.max(0, (u - a[0]) / w)), t2 = t * t, t3 = t2 * t;
  return (2 * t3 - 3 * t2 + 1) * a[1] + (t3 - 2 * t2 + t) * w * slope(k) + (3 * t2 - 2 * t3) * b[1] + (t3 - t2) * w * slope(k + 1);
};
let dice = 7; const random = () => { dice = (dice * 1103515245 + 12345) % 2147483648; return dice / 2147483648; };
const grain = Array.from({length: 128 * 128}, random), noise = (x, y) => { const i = Math.floor(x), j = Math.floor(y), a = smooth(0, 1, x - i), b = smooth(0, 1, y - j), q = (m, n) => grain[(n & 127) * 128 + (m & 127)]; return (q(i, j) * (1 - a) + q(i + 1, j) * a) * (1 - b) + (q(i, j + 1) * (1 - a) + q(i + 1, j + 1) * a) * b; };
const grow = f => { const out = new Float32Array(FINE * FINE); for (let y = 0; y < FINE; y++) for (let x = 0; x < FINE; x++) { const q = Math.min(SIZE - 1.001, Math.max(0, x / 2 - 0.25)), r = Math.min(SIZE - 1.001, Math.max(0, y / 2 - 0.25)), i = Math.floor(q), j = Math.floor(r), a = q - i, b = r - j, o = j * SIZE + i; out[y * FINE + x] = (f[o] * (1 - a) + f[o + 1] * a) * (1 - b) + (f[o + SIZE] * (1 - a) + f[o + SIZE + 1] * a) * b; } return out; };
const big = color.map(grow), rough = Float32Array.from(shine[0]), lift = new Float32Array(SIZE * SIZE), ball = new Float32Array(SIZE * SIZE);
const lay = (o, c, k) => { if (k > 0) for (let q = 0; q < 3; q++) big[q][o] += (c[q] - big[q][o]) * Math.min(1, k); };
const eachPixel = (side, u0, u1, v0, v1, size, draw) => { const s = size / SIZE; for (let y = Math.floor(v0 * s); y <= v1 * s; y++) for (let x = Math.floor((512 + (side > 0 ? u0 : -u1)) * s); x <= (512 + (side > 0 ? u1 : -u0)) * s; x++) draw(y * size + x, ((x + 0.5) / s - 512) * side, (y + 0.5) / s); };
function stroke(side, line, wide, narrow, tone, alpha) { // incelen kıl: [u, v] noktaları
  const us = line.map(p => p[0]), vs = line.map(p => p[1]);
  eachPixel(side, Math.min(...us) - 2, Math.max(...us) + 2, Math.min(...vs) - 2, Math.max(...vs) + 2, FINE, (o, u, v) => {
    let best = 9, at = 0; for (let k = 0; k + 1 < line.length; k++) { const [a, b] = [line[k], line[k + 1]], dx = b[0] - a[0], dy = b[1] - a[1], t = Math.min(1, Math.max(0, ((u - a[0]) * dx + (v - a[1]) * dy) / (dx * dx + dy * dy))), d = Math.hypot(u - a[0] - dx * t, v - a[1] - dy * t); if (d < best) { best = d; at = (k + t) / (line.length - 1); } }
    const w = wide + (narrow - wide) * at; lay(o, tone, alpha * (1 - smooth(w - 0.35, w + 0.35, best)) * (1 - 0.6 * at));
  });
}
for (const side of [-1, 1]) {
  for (let k = 0; k < 150; k++) { // kaş kılları: içte dik, dışa doğru yatık
    const u = 36 + 100 * random(), v = curve(BROW, u), t = (u - 36) / 100, half = 4.6 * smooth(-0.06, 0.18, t) * (1 - 0.55 * smooth(0.55, 1, t)), start = v + (random() * 1.7 - 0.7) * half, turn = -1.15 + 0.75 * smooth(0, 0.4, t) + (random() - 0.5) * 0.3, long = 6 + 5 * random();
    stroke(side, [[u, start], [u + Math.cos(turn) * long * 0.5, start + Math.sin(turn) * long * 0.5], [u + Math.cos(turn + 0.25) * long, start + Math.sin(turn + 0.25) * long * 0.85]], 0.55, 0.2, [38, 28, 28], 0.5);
  }
  eachPixel(side, 50, 184, 408, 474, FINE, (o, u, v) => {
    const up = v - curve(LID, u), low = curve(LOW, u) - v, ends = smooth(58.5, 61.5, u) * (1 - smooth(166, 169, u));
    const liner = 3.4 * smooth(60, 120, u) + 1.6; // üst çizgi dışa doğru kalınlaşır, dış köşede yukarı kuyruk yapar
    const tail = u > 160 ? 1 - smooth(168, 180, u) : 1, reach = u > 168 ? 425.5 - (u - 168) * 0.45 - v : -up;
    lay(o, [26, 18, 20], 0.94 * smooth(56, 66, u) * tail * smooth(-1.2, 0.2, reach) * (1 - smooth(liner * (u > 168 ? 0.5 : 1) * 0.55, liner * (u > 168 ? 0.6 : 1) * 1.9, reach)));
    if (u > 58 && u < 170) lay(o, [34, 25, 26], 0.8 * smooth(62, 80, u) * smooth(-1.2, 0, -low) * (1 - smooth(0.4, 3.2 + 1.5 * smooth(120, 160, u), -low)));
    const open = smooth(-0.45, 0.45, up) * smooth(-0.45, 0.45, low) * ends; if (open <= 0) return;
    const shade = (0.3 + 0.7 * smooth(-0.5, 10, up)) * (0.72 + 0.28 * smooth(0, 4, low)) * (0.62 + 0.38 * smooth(60, 78, u)) * (0.6 + 0.4 * (1 - smooth(146, 168, u)));
    const pink = 1 - smooth(60, 74, u); let c = [168 - 4 * pink, 163 - 26 * pink, 161 - 28 * pink];
    if (u < 69) { const k = 1 - smooth(64, 69, u); c = c.map((q, n) => q + ([172, 112, 108][n] - q) * k); } // gözyaşı eti
    c = c.map(q => q * shade);
    const dx = u - IRIS.at[0], dy = v - IRIS.at[1], r = Math.hypot(dx, dy) / IRIS.size, turn = Math.atan2(dy, dx * side);
    if (r < 1.1) {
      const thread = 0.55 * noise(turn * 13 + 40, r * 2.2) + 0.45 * noise(turn * 29 + 90, r * 3.5 + 7), ring = Math.exp(-(((r - 0.52) / 0.1) ** 2)), glow = smooth(-0.7, 0.9, dy / IRIS.size);
      let i = [128, 136, 140].map((q, n) => q * (0.62 + 0.62 * thread) * (0.78 + 0.5 * glow) + ring * [26, 24, 18][n]);
      const edge = smooth(0.7, 0.98, r); i = i.map((q, n) => q + ([27, 30, 35][n] - q) * edge * 0.95);
      const hole = 1 - smooth(IRIS.pupil - 0.05, IRIS.pupil + 0.05, r); i = i.map((q, n) => q + ([7, 7, 9][n] - q) * hole);
      const under = 0.34 + 0.66 * smooth(-0.5, 8.5, up), k = 1 - smooth(0.95, 1.06, r); c = c.map((q, n) => q + (i[n] * under - q) * k);
    }
    const wet = 1 - smooth(0.9, 1.5, low); c = c.map((q, n) => q + ([176, 146, 142][n] * (0.55 + 0.45 * shade) - q) * wet * 0.55); // alt kapağın ıslak kenarı
    const spark = 1 - smooth(1.5, 2.5, Math.hypot((dx * side + 5) * 0.9, dy + 4.2)), small = 1 - smooth(0.7, 1.6, Math.hypot(dx * side - 5.2, dy - 5.6));
    c = c.map(q => q + (238 - q) * spark * 0.92 + 46 * small);
    lay(o, c, open);
  });
  for (let k = 0; k < 26; k++) { // üst kirpikler
    const t = (k + random() * 0.6) / 26, u = 78 + 92 * t, v = curve(LID, Math.min(168, u)) - 0.6, long = (4 + 8 * t) * (0.8 + 0.4 * random()), turn = -1.75 + 1.25 * t + (random() - 0.5) * 0.2;
    stroke(side, [[u, v], [u + Math.cos(turn + 0.35) * long * 0.55, v + Math.sin(turn + 0.35) * long * 0.55], [u + Math.cos(turn) * long, v + Math.sin(turn) * long]], 0.75, 0.15, [20, 14, 16], 0.85);
  }
  for (let k = 0; k < 15; k++) { // alt kirpikler
    const t = (k + random() * 0.7) / 15, u = 96 + 62 * t, v = curve(LOW, u) + 0.5, long = 2.4 + 2.6 * random(), turn = 1.75 - 0.9 * t;
    stroke(side, [[u, v], [u + Math.cos(turn) * long, v + Math.sin(turn) * long]], 0.45, 0.12, [30, 22, 23], 0.6);
  }
  eachPixel(side, 50, 184, 408, 474, SIZE, (o, u, v) => { // parlaklık ve kabartma: göz küresi ıslak ve yuvarlak, kapakların kenarı kalın
    const up = v - curve(LID, u), low = curve(LOW, u) - v, open = u > 60 && u < 168 ? smooth(-0.6, 0.6, up) * smooth(-0.6, 0.6, low) : 0;
    rough[o] += (30 - rough[o]) * open; ball[o] = open; lift[o] = -2.2 * (u > 58 && u < 170 ? smooth(-1.6, 1.4, up) * smooth(-1.4, 1.2, low) * smooth(58, 64, u) * (1 - smooth(162, 169, u)) : 0);
  });
}
for (const side of [-1, 1]) {
  const at = (u, v) => { const m = curve(MOUTH[side], u), corner = smooth(60, 85, u), top = curve(LIP_TOP, u) * (1 - corner) + (m - 0.5) * corner, low = curve(LIP_LOW, u) * (1 - corner) + (m + 1) * corner; return {m, top, low, lip: smooth(-2, 2.4, v - top) * smooth(-3.4, 3, low - v) * (1 - smooth(68, 82, u))}; };
  eachPixel(side, 0, 92, 606, 698, FINE, (o, u, v) => {
    const {m, top, low, lip} = at(u, v), over = v < m, crease = noise(u * side * 0.55 + 60, v * 0.06) * 0.6 + noise(u * side * 1.3 + 20, v * 0.1) * 0.4, plump = over ? smooth(0, 1, (v - top) / (m - top || 1)) : 1 - Math.abs((v - m) / (low - m || 1) - 0.42) * 1.1;
    const tone = over ? [136 - 28 * plump, 100 - 26 * plump, 99 - 24 * plump] : [142 + 20 * plump, 104 + 18 * plump, 102 + 17 * plump];
    lay(o, tone.map(q => q * (0.9 + 0.2 * crease)), lip * 0.74);
    const line = Math.abs(v - m), fade = 1 - smooth(62, 82, u); lay(o, [70, 36, 40], 0.5 * fade * (1 - smooth(1, 5.5, line))); lay(o, [40, 17, 21], 0.9 * fade * (1 - smooth(0.5, 1.9, line)));
  });
  eachPixel(side, 0, 92, 606, 698, SIZE, (o, u, v) => { rough[o] += (88 - rough[o]) * at(u, v).lip; });
}
for (let y = 0; y < FINE; y++) for (let x = 0; x < FINE; x++) { const o = y * FINE + x, k = 1 + 0.035 * (noise(x * 0.21, y * 0.21) + noise(x * 0.47 + 9, y * 0.47) - 1); for (let c = 0; c < 3; c++) big[c][o] *= k; } // tenin ince dokusu

// Kabartma: ayrıntılı yüzeyin yönü, sadeleşen yüzeye göre
const wayAt = uv => { const x = (uv[0] - 0.5) / 0.485, y = -(uv[1] - 0.5) / 0.485, r = Math.hypot(x, y), a = r * LIMIT, k = r > 1e-6 ? Math.sin(a) / r : LIMIT; return [x * k, y * k, Math.cos(a)]; };
const tangentAt = (uv, n) => { const d = wayAt(uv), e = minus(wayAt([uv[0] + 1e-3, uv[1]]), wayAt([uv[0] - 1e-3, uv[1]])), t = add3(e, d, -dot(n, e) / (Math.abs(dot(n, d)) > 0.05 ? dot(n, d) : 0.05)); return unit(add3(t, n, -dot(t, n))); };
const relief = Buffer.alloc(SIZE * SIZE * 3); for (let o = 0; o < SIZE * SIZE; o++) relief.set([128, 128, 255], o * 3);
const lowIndex = [...eyesIndex, ...faceIndex], vn = s => [faceN[s * 3], faceN[s * 3 + 1], faceN[s * 3 + 2]], vuv = s => [faceU[s * 2], faceU[s * 2 + 1]], step = LIMIT / 0.485 / SIZE * 0.092; // step: göz hizasında bir noktanın boyu
for (let t = 0; t < lowIndex.length; t += 3) {
  const v = [lowIndex[t], lowIndex[t + 1], lowIndex[t + 2]], N = v.map(vn), T = v.map((s, k) => tangentAt(vuv(s), N[k]));
  raster(SIZE, t, v.map(vuv), (o, a, b, c) => {
    const w = [a, b, c], n = unit(N.reduce((q, m, k) => add3(q, m, w[k]), [0, 0, 0])), tan = T.reduce((q, m, k) => add3(q, m, w[k]), [0, 0, 0]), bit = cross(n, tan);
    let h = unit([bump[0][o], bump[1][o], bump[2][o]]);
    const x = o % SIZE, y = Math.floor(o / SIZE);
    if (ball[o] > 0) { const u = Math.abs(x + 0.5 - 512) - IRIS.at[0], q = unit([(x > 512 ? 1 : -1) * u * step / 0.019 + 0.12 * (x > 512 ? 1 : -1), -(y + 0.5 - IRIS.at[1]) * step / 0.019 - 0.02, 1]); h = unit(add3(h.map(m => m * (1 - ball[o])), q, ball[o])); }
    const l = [dot(h, tan), dot(h, bit), dot(h, n)];
    if (x > 0 && x < SIZE - 1 && y > 0 && y < SIZE - 1) { l[0] -= (lift[o + 1] - lift[o - 1]) / 2 * 0.55; l[1] += (lift[o + SIZE] - lift[o - SIZE]) / 2 * 0.55; }
    const z = unit(l); for (let k = 0; k < 3; k++) relief[o * 3 + k] = Math.round(Math.min(1, Math.max(0, z[k] * 0.5 + 0.5)) * 255);
  });
}
const raw = (fields, size) => { const out = Buffer.alloc(size * size * 3); for (let o = 0; o < size * size; o++) for (let c = 0; c < 3; c++) out[o * 3 + c] = Math.round(Math.min(255, Math.max(0, fields[c][o]))); return out; };
const none = new Float32Array(SIZE * SIZE), faceMaps = {renk: jpeg(raw(big, FINE), FINE), normal: jpeg(relief, SIZE), metal: jpeg(raw([none, rough, none], SIZE), SIZE)};

// ---- 8. Dosya: eski model + yeni yüzeyler
const g = structuredClone(old.g), chunks = [old.bin.subarray(0, old.g.buffers[0].byteLength)]; let size = chunks[0].length;
const add = data => { const b = Buffer.from(data.buffer ? new Uint8Array(data.buffer, data.byteOffset, data.byteLength) : data), pad = (4 - size % 4) % 4; if (pad) { chunks.push(Buffer.alloc(pad)); size += pad; } g.bufferViews.push({buffer: 0, byteOffset: size, byteLength: b.length}); chunks.push(b); size += b.length; return g.bufferViews.length - 1; };
const accessor = (data, type, componentType, more = {}) => { const c = {SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4}[type]; g.accessors.push({bufferView: add(data), componentType, count: data.length / c, type, ...more}); return g.accessors.length - 1; };
const bounds = P => { const lo = [9, 9, 9], hi = [-9, -9, -9]; for (let k = 0; k < P.length; k++) { lo[k % 3] = Math.min(lo[k % 3], P[k]); hi[k % 3] = Math.max(hi[k % 3], P[k]); } return {min: lo, max: hi}; };
function surface(index, make, material) { // make(köşe) → {p, n, uv, b, t?}
  const seen = new Map(), out = {p: [], n: [], uv: [], t: [], j: [], w: []}, idx = [];
  for (const i of index) { if (!seen.has(i)) { const v = make(i); seen.set(i, seen.size); out.p.push(...v.p); out.n.push(...v.n); out.uv.push(...v.uv); if (v.t) out.t.push(...v.t); out.j.push(...v.b.joints); out.w.push(...v.b.weights); } idx.push(seen.get(i)); }
  const P = Float32Array.from(out.p), attributes = {POSITION: accessor(P, 'VEC3', 5126, bounds(P)), NORMAL: accessor(Float32Array.from(out.n), 'VEC3', 5126), TEXCOORD_0: accessor(Float32Array.from(out.uv), 'VEC2', 5126), JOINTS_0: accessor(Uint8Array.from(out.j), 'VEC4', 5121), WEIGHTS_0: accessor(Float32Array.from(out.w), 'VEC4', 5126)};
  if (out.t.length) attributes.TANGENT = accessor(Float32Array.from(out.t), 'VEC4', 5126);
  return {attributes, indices: accessor(seen.size > 65535 ? Uint32Array.from(idx) : Uint16Array.from(idx), 'SCALAR', seen.size > 65535 ? 5125 : 5123), material, mode: 4};
}
const texture = (bytes, name) => { g.images.push({bufferView: add(bytes), mimeType: 'image/jpeg', name}); g.textures.push({sampler: 0, source: g.images.length - 1}); return {index: g.textures.length - 1}; };
const pbr = fine.g.materials[0].pbrMetallicRoughness;
g.materials[0].name = 'beden';
const cloth = decode(pbr.baseColorTexture.index), sheen = decode(pbr.metallicRoughnessTexture.index); // kumaş matlaşır, gümüş işleme parlak kalır (pürüzsüz kapüşon lateks gibi parlıyordu)
for (let o = 0; o < cloth.length; o += 3) sheen[o + 1] += (205 - sheen[o + 1]) * (1 - smooth(45, 120, (cloth[o] + cloth[o + 1] + cloth[o + 2]) / 3));
g.materials.push({name: 'kapuson', doubleSided: true, normalTexture: texture(fine.image(fine.g.materials[0].normalTexture.index), 'kapuson_normal'),
  pbrMetallicRoughness: {baseColorTexture: texture(fine.image(pbr.baseColorTexture.index), 'kapuson_renk'), metallicRoughnessTexture: texture(jpeg(sheen, 2048), 'kapuson_metal')}});
g.materials.push({name: 'yuz', doubleSided: true, normalTexture: texture(faceMaps.normal, 'yuz_normal'),
  pbrMetallicRoughness: {metallicFactor: 0, baseColorTexture: texture(faceMaps.renk, 'yuz_renk'), metallicRoughnessTexture: texture(faceMaps.metal, 'yuz_metal')}});
const faceVertex = s => { const p = place(s), n = vn(s); return {p, n, uv: vuv(s), t: [...tangentAt(vuv(s), n), 1], b: bones(p, n, s)}; };
g.meshes[0].primitives = [
  surface(bodyIndex, i => ({p: old.at(i), n: old.normal(i), uv: [old.TEXCOORD_0[i * 2], old.TEXCOORD_0[i * 2 + 1]], b: {joints: old.JOINTS_0.subarray(i * 4, i * 4 + 4), weights: old.WEIGHTS_0.subarray(i * 4, i * 4 + 4)}}), 0),
  surface(restIndex, i => { const p = fine.at(i), n = fine.normal(i); return {p, n, uv: [fine.TEXCOORD_0[i * 2], fine.TEXCOORD_0[i * 2 + 1]], b: bones(p, n, fineWeld.spot[i])}; }, 1),
  surface([...eyesIndex, ...faceIndex], faceVertex, 2)];
let bin = Buffer.concat(chunks); if (bin.length % 4) bin = Buffer.concat([bin, Buffer.alloc(4 - bin.length % 4)]);
g.buffers[0].byteLength = bin.length;
let json = Buffer.from(JSON.stringify(g)); json = Buffer.concat([json, Buffer.alloc((4 - json.length % 4) % 4, 32)]);
const top = Buffer.alloc(20); top.write('glTF'); top.writeUInt32LE(2, 4); top.writeUInt32LE(28 + json.length + bin.length, 8); top.writeUInt32LE(json.length, 12); top.write('JSON', 16);
const mid = Buffer.alloc(8); mid.writeUInt32LE(bin.length, 0); mid.write('BIN\0', 4, 'binary');
fs.writeFileSync(OUT, Buffer.concat([top, json, mid, bin]));
console.log(OUT, ((28 + json.length + bin.length) / 1e6).toFixed(1), 'MB');
