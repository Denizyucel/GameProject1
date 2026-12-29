// Köz atı (Ruh Kıran'ın bineği): kullanıcının Meshy topluluğundan indirdiği "Emberbound Warhorse" (CC0; 7,9 milyon üçgen, iskeletsiz) oyuna
// uygun hale gelir. Üç iş: 1) inceltilir, 2) dokusu yeni yüzeye baştan aktarılır (asılın dokusu yüzlerce küçük parçaya bölünmüştü, inceltince
// dikişlerinde benekler çıkıyordu), 3) eski kemik atımızın iskeletine bağlanır. Böylece yürüyüş, tırıs ve dörtnal hazır gelir (horse.mjs).
// Model hafif yan duruyor, başı sola dönük, bacakları birer adım açık: her eklemin modeldeki yeri (BIND) ile iskeletteki düzgün yeri (REST) ayrı
// verilir, bağlanınca at düz durur. Yerler metre: +z baş, +x atın solu, y zeminden yukarı.
// Çalıştırma (proje kökünden, ~1 dk; ffmpeg ister):
//   node --max-old-space-size=8000 tools/planet/ember_horse.mjs   → public/models/Horse/koz-at.glb, sonra node tools/planet/horse.mjs
import fs from 'fs';
import os from 'os';
import path from 'path';
import {execFileSync} from 'child_process';
import {MeshoptSimplifier} from 'meshoptimizer';

const DETAIL = 'public/models/Horse/Dark-horse-glb.glb', BONES = 'public/models/Characters/kemik-at/at.glb', OUT = process.env.AT_OUT ?? 'public/models/Horse/koz-at.glb';
const SCALE = 3.2, FLOOR = -1.188; // planet_horse.gd ile aynı
const TRIANGLES = 46000, SOURCE = 400000; // oyundaki at; dokunun okunduğu ara hal
const PLACE = {turn: 5.244714, side: -0.044, floor: -0.950224, size: 1.34, ahead: 0.085}; // asılı düzgün durdurur
const ATLAS = +(process.env.ATLAS ?? 4096), GAP = 2; // dokunun kenarı (px), parçaların arasındaki boşluk
const DENSE = {head: 1.8, hair: 0.5, rest: 1}; // dokuda kime ne kadar yer

// --- eklemler ---
const Z = PLACE.ahead;
const LEG = { // [x, y, z]: omuz / kalça, dirsek / diz, ön diz / topuk, bilek
  'front.L': [[.17, 1.36, .66], [.2, 1.02, .561], [.18, .62, .553], [.185, .16, .588]], 'front.R': [[-.17, 1.36, .78], [-.2, 1.02, .681], [-.21, .62, .663], [-.222, .16, .705]],
  'rear.L': [[.15, 1.42, -.72], [.2, 1.03, -.56], [.19, .66, -.845], [.215, .16, -.816]], 'rear.R': [[-.15, 1.42, -.70], [-.21, 1.03, -.43], [-.2, .66, -.595], [-.232, .16, -.386]],
};
const LEG_BONES = {'front.L': ['frontLeg.L_01', 'frontLwr.L', 'frontHorselink.L', 'frontToe.L'], 'front.R': ['frontLeg.R_01', 'frontLwr.R', 'frontHorselink.R', 'frontToe.R'], 'rear.L': ['rearUpr.L', 'rearLwr.L', 'rearHorselink.L', 'rearToe.L'], 'rear.R': ['rearUpr.R', 'rearLwr.R', 'rearHorselink.R', 'rearToe.R']};
const NECK = [['head_04', [0, 1.55, .6], 0], ['head_15', [0, 1.72, .66], 3], ['head_26', [.02, 1.95, .71], 8], ['head_25', [.045, 2.15, .82], 13], ['head_24', [.065, 2.18, .93], 17]]; // kemik, yeri, sola dönüklüğü (derece)
const NOSE = [.2, 1.7, 1.3];
const TAIL = [['tail2', [0, 1.47, -.85]], ['tail4', [0, 1.24, -.99]]];

// --- vektör ve dönüş (x, y, z, w) ---
const add = (a, b, k = 1) => [a[0] + b[0] * k, a[1] + b[1] * k, a[2] + b[2] * k], sub = (a, b) => add(a, b, -1), mul = (a, k) => [a[0] * k, a[1] * k, a[2] * k], dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]], len = a => Math.hypot(a[0], a[1], a[2]), unit = a => mul(a, 1 / (len(a) || 1));
const qmul = (a, b) => [a[3] * b[0] + a[0] * b[3] + a[1] * b[2] - a[2] * b[1], a[3] * b[1] - a[0] * b[2] + a[1] * b[3] + a[2] * b[0], a[3] * b[2] + a[0] * b[1] - a[1] * b[0] + a[2] * b[3], a[3] * b[3] - a[0] * b[0] - a[1] * b[1] - a[2] * b[2]];
const inv = q => [-q[0], -q[1], -q[2], q[3]], turn = (q, v) => { const u = [q[0], q[1], q[2]], t = mul(cross(u, v), 2); return add(add(v, t, q[3]), cross(u, t)); };
const between = (a, b) => { const c = cross(a, b), q = [...c, 1 + dot(a, b)], l = Math.hypot(...q); return q.map(v => v / l); };
const smooth = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); };
const began = Date.now(), say = (...words) => console.log(((Date.now() - began) / 1000).toFixed(1).padStart(5) + ' sn', ...words);

function open(file) {
  const f = fs.readFileSync(file), n = f.readUInt32LE(12), g = JSON.parse(f.subarray(20, 20 + n)), bin = f.subarray(28 + n);
  const view = i => { const v = g.bufferViews[i]; return bin.subarray(v.byteOffset ?? 0, (v.byteOffset ?? 0) + v.byteLength); };
  const read = i => { const a = g.accessors[i], v = g.bufferViews[a.bufferView], c = {SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4, MAT4: 16}[a.type], T = {5126: Float32Array, 5125: Uint32Array, 5123: Uint16Array, 5121: Uint8Array}[a.componentType], o = bin.byteOffset + (v.byteOffset ?? 0) + (a.byteOffset ?? 0), size = a.count * c; return o % T.BYTES_PER_ELEMENT ? new T(bin.buffer.slice(o, o + size * T.BYTES_PER_ELEMENT)) : new T(bin.buffer, o, size); };
  return {g, view, read};
}

// --- 1) asıl: dikişleri koruyarak ara hale inceltilir, düzgün durdurulur ---
await MeshoptSimplifier.ready;
const src = open(DETAIL), part = src.g.meshes[0].primitives[0], fine = {P: src.read(part.attributes.POSITION), N: src.read(part.attributes.NORMAL), U: src.read(part.attributes.TEXCOORD_0)};
const [kept] = MeshoptSimplifier.simplify(src.read(part.indices), fine.P, 3, SOURCE * 3, 1, []);
const H = {P: [], N: [], U: [], I: new Uint32Array(kept.length)}; // kaynak
{
  const seen = new Map(), c = Math.cos(PLACE.turn), s = Math.sin(PLACE.turn);
  kept.forEach((v, k) => { let q = seen.get(v); if (q === undefined) { q = seen.size; seen.set(v, q); const [x, y, z] = fine.P.subarray(v * 3, v * 3 + 3), [a, b, d] = fine.N.subarray(v * 3, v * 3 + 3); H.P.push((c * x - s * z - PLACE.side) * PLACE.size, (y - PLACE.floor) * PLACE.size, (s * x + c * z) * PLACE.size); H.N.push(c * a - s * d, b, s * a + c * d); H.U.push(fine.U[v * 2], fine.U[v * 2 + 1]); } H.I[k] = q; });
}
say('kaynak', H.I.length / 3, 'üçgen');

// Aynı yerdeki köşeler birleşir: dikişsiz yüzey
const spot = new Uint32Array(H.P.length / 3), points = [], facing = [];
{ const seen = new Map(); for (let i = 0; i < spot.length; i++) { const p = [H.P[i * 3], H.P[i * 3 + 1], H.P[i * 3 + 2]], k = p.join(); let q = seen.get(k); if (q === undefined) { q = points.length; seen.set(k, q); points.push(p); facing.push([0, 0, 0]); } spot[i] = q; for (let a = 0; a < 3; a++) facing[q][a] += H.N[i * 3 + a]; } facing.forEach((n, i) => { facing[i] = unit(n); }); }
const whole = []; for (let i = 0; i < H.I.length; i += 3) { const [a, b, c] = [0, 1, 2].map(k => spot[H.I[i + k]]); if (a !== b && b !== c && a !== c) whole.push(a, b, c); }
const COUNT = points.length;

// --- 2) her nokta hangi kemiğe ne kadar bağlı ---
const onSegment = (p, a, b) => { const d = sub(b, a), t = Math.min(1, Math.max(0, dot(sub(p, a), d) / dot(d, d))); return len(sub(p, add(a, d, t))); };
const onPath = (p, list) => { let least = 9; for (let i = 0; i + 1 < list.length; i++) least = Math.min(least, onSegment(p, list[i], list[i + 1])); return least; };
const legs = Object.entries(LEG).map(([name, joints]) => ({name, side: name.endsWith('L') ? 1 : -1, front: name.startsWith('front'), joints, bones: LEG_BONES[name], path: [...joints, add(joints[3], [0, -.13, .06])]}));
// Etek, püskül ve kuyruk bacaklara değiyor: yüzeyin üstünden yürüyerek (en kısa yol) kimin parçası oldukları bulunur. 0 gövde ve bacak, 1 kuyruk, 2 sarkan kumaş
const kind = new Uint8Array(COUNT), cloth = new Float32Array(COUNT); // cloth: 0 gövde .. 1 kumaş, arada yumuşak geçer
{
  const near = points.map(() => []); for (let i = 0; i < whole.length; i += 3) for (let k = 0; k < 3; k++) { const a = whole[i + k], b = whole[i + (k + 1) % 3]; near[a].push(b); near[b].push(a); }
  const seed = points.map(p => { const [x, y, z] = p, limb = Math.min(...legs.map(l => onPath(p, l.path))); return z < -1.04 && y > .3 || z < -.98 && y > .55 && Math.abs(x) < .08 ? 1 : (Math.abs(x) > .265 && y > .5 && y < 1.05 && z > -.56 && z < .4 && limb > .13) || (z > .87 && y > .7 && y < 1.15 && Math.abs(x) < .3) ? 2 : limb < .085 && y < 1.05 || y > 1.2 && z > -.86 ? 0 : -1; });
  const reach = [0, 1, 2].map(which => { // o parçanın kesin noktalarından yüzeyin üstünden uzaklık
    const away = new Float64Array(COUNT).fill(Infinity), heap = [], push = (d, i) => { let k = heap.push([d, i]) - 1; while (k) { const up = (k - 1) >> 1; if (heap[up][0] <= heap[k][0]) break; [heap[up], heap[k]] = [heap[k], heap[up]]; k = up; } };
    const pop = () => { const top = heap[0], last = heap.pop(); if (heap.length) { heap[0] = last; let k = 0; for (;;) { let m = k; for (const c of [2 * k + 1, 2 * k + 2]) if (c < heap.length && heap[c][0] < heap[m][0]) m = c; if (m === k) break; [heap[m], heap[k]] = [heap[k], heap[m]]; k = m; } } return top; };
    seed.forEach((s, i) => { if (s === which) { away[i] = 0; push(0, i); } });
    while (heap.length) { const [d, i] = pop(); if (d > away[i]) continue; for (const j of near[i]) { const e = d + len(sub(points[i], points[j])); if (e < away[j]) { away[j] = e; push(e, j); } } }
    return away;
  });
  for (let i = 0; i < COUNT; i++) { const [body, tail, hem] = reach.map(r => r[i]); kind[i] = tail < body && tail < hem ? 1 : hem < body ? 2 : 0; cloth[i] = kind[i] === 1 ? 0 : smooth(.15, .85, body / (body + hem || 1)); }
}
const neckPath = NECK.map(n => n[1]), poll = [.065, 2.2, .95], neckWay = NECK.map((n, i) => unit(sub(neckPath[Math.min(i + 1, 3)], neckPath[Math.max(Math.min(i + 1, 3) - 1, 0)]))); neckWay[0] = unit([0, .95, .3]);
const past = (p, joint, way, soft) => smooth(-soft, soft, dot(sub(p, joint), way)); // eklemin düzleminin ötesinde mi
const loose = new Float32Array(COUNT); // rüzgârda ne kadar oynar (0..1): yele, kuyruk, etek, ayak püskülleri
const skin = points.map((p, i) => {
  const out = new Map(), give = (bone, w) => w > 1e-4 && out.set(bone, (out.get(bone) ?? 0) + w), [x, y, z] = p, hind = smooth(-.3 - .22 * smooth(1.3, 1.6, y), -.68 - .1 * smooth(1.3, 1.6, y), z);
  if (kind[i] === 1) { const d = len(sub(p, TAIL[0][1])), root = 1 - smooth(.02, .24, d), end = smooth(.14, .5, d); give('hips', root); give('tail2', (1 - root) * (1 - end)); give('tail4', (1 - root) * end); loose[i] = smooth(.1, 1.1, d); return out; }
  // Baş ve boyun
  const neck = onPath(p, neckPath.slice(0, 4)) - .17, skull = Math.min(onSegment(p, poll, NOSE), onSegment(p, poll, add(poll, [0, .12, 0]))) - .1, high = past(p, neckPath[0], neckWay[0], .13) * smooth(-.02, .3, z), head = smooth(-.05, .05, neck - skull) * smooth(1.5, 1.62, y);
  let rest = 1;
  if (high > 0 && kind[i] === 0) {
    give('head_24', high * head); let left = high * (1 - head);
    for (let k = 1; k < 4; k++) { const w = past(p, neckPath[k], neckWay[k], .09); give(NECK[k - 1][0], left * (1 - w)); left *= w; } give('head_25', left);
    rest = 1 - high; loose[i] = Math.max(loose[i], high * smooth(.2, .34, z) * (y > 2.05 && skull < neck ? smooth(.03, .14, skull) : z < .62 + (y - 1.6) * .75 ? smooth(-.02, .14, neck) : 0));
  }
  // Bacaklar
  for (const {side, front, joints: [a, b, c, d], bones, path} of legs) {
    if (rest <= 0) break; const down = unit(sub(b, a)), limb = onPath(p, path); if (x * side < -.02 && y > .9 || limb > .5 || Math.abs(x - a[0]) > .3) continue; if (y < .95 && (z > .05) !== front) continue;
    let w = Math.max(smooth(-.04, front ? .3 : .34, dot(sub(p, a), down)), 1 - smooth(.85, 1, y)) * smooth(0, .1, x * side) * (1 - smooth(...(y < .6 ? [2, 3] : [0, 1].map(k => (k ? .22 : .14) + ((k ? (front ? .36 : .46) : front ? .16 : .2) - (k ? .22 : .14)) * smooth(.9, 1.1, y))), limb));
    w *= 1 - cloth[i];
    const first = past(p, b, unit(add(unit(sub(b, a)), unit(sub(c, b)))), .1), second = past(p, c, unit(add(unit(sub(c, b)), unit(sub(d, c)))), .055), third = past(p, d, unit(sub(d, c)), .035);
    give(bones[0], rest * w * (1 - first)); give(bones[1], rest * w * first * (1 - second)); give(bones[2], rest * w * first * second * (1 - third)); give(bones[3], rest * w * first * second * third); rest *= 1 - w;
    if (kind[i] === 0 && y < .6) loose[i] = Math.max(loose[i], .6 * smooth(.1, .19, limb) * smooth(.12, .2, y));
  }
  if (kind[i] === 2) loose[i] = Math.abs(x) > .28 && z > -.06 && z < .26 && y > .85 ? 0 : smooth(1.25, .65, y); // üzengi sallanmaz
  give('hips', rest * hind); give('chest', rest * (1 - hind)); return out;
});
say('bağlandı: kuyruk', kind.filter(k => k === 1).length, 'kumaş', kind.filter(k => k === 2).length, 'toplam', COUNT);

// --- 3) oyundaki hali: kemik ağırlıkları da korunur (eklemlerde yeterince köşe kalsın) ---
const used = [...new Set(skin.flatMap(s => [...s.keys()]))].sort(), flat = Float32Array.from(points.flat()), traits = new Float32Array(COUNT * used.length);
skin.forEach((s, i) => s.forEach((w, b) => { traits[i * used.length + used.indexOf(b)] = w; }));
const [index, error] = MeshoptSimplifier.simplifyWithAttributes(Uint32Array.from(whole), flat, 3, traits, used.length, used.map(() => .06), null, TRIANGLES * 3, .05, []);
const faces = index.length / 3, corner = (t, k) => points[index[t * 3 + k]];
say('oyundaki', faces, 'üçgen, hata', (error * 2.7 * 1000).toFixed(1), 'mm, kemik', used.length);

// --- 4) yeni doku: yüzey, yönü yakın komşu üçgenlerden düz parçalara ayrılır, parçalar kareye dizilir ---
const flatNormal = Array.from({length: faces}, (_, t) => cross(sub(corner(t, 1), corner(t, 0)), sub(corner(t, 2), corner(t, 0)))), size = flatNormal.map(n => len(n) / 2), way = flatNormal.map(unit);
const chart = new Int32Array(faces).fill(-1), charts = [];
{
  const edge = new Map(); for (let t = 0; t < faces; t++) for (let k = 0; k < 3; k++) { const a = index[t * 3 + k], b = index[t * 3 + (k + 1) % 3], key = Math.min(a, b) * COUNT + Math.max(a, b); if (!edge.has(key)) edge.set(key, []); edge.get(key).push(t); }
  const next = Array.from({length: faces}, () => []); for (const list of edge.values()) for (const a of list) for (const b of list) if (a !== b) next[a].push(b);
  for (const start of [...Array(faces).keys()].sort((a, b) => size[b] - size[a])) {
    if (chart[start] >= 0) continue; const id = charts.length, list = [start]; let sum = mul(way[start], size[start] + 1e-9); chart[start] = id;
    for (let k = 0; k < list.length; k++) for (const t of next[list[k]]) { if (chart[t] >= 0) continue; const mean = unit(sum); if (dot(way[t], mean) < .62 || dot(way[t], way[start]) < .35) continue; chart[t] = id; list.push(t); sum = add(sum, way[t], size[t]); }
    charts.push({list, normal: unit(sum)});
  }
}
for (const c of charts) {
  const first = c.list[0], n = c.normal, base = unit(cross(Math.abs(n[1]) < .9 ? [0, 1, 0] : [1, 0, 0], n)), up = cross(n, base), ids = [...new Set(c.list.flatMap(t => [0, 1, 2].map(k => index[t * 3 + k])))], here = ids.map(i => [dot(points[i], base), dot(points[i], up)]);
  let best = null; for (let k = 0; k < 24; k++) { const a = k * Math.PI / 48, s = Math.sin(a), o = Math.cos(a), X = here.map(q => q[0] * o + q[1] * s), Y = here.map(q => q[1] * o - q[0] * s), low = [Math.min(...X), Math.min(...Y)], w = Math.max(...X) - low[0], h = Math.max(...Y) - low[1]; if (!best || w * h + (w + h) * .004 < best.cost) best = {cost: w * h + (w + h) * .004, w, h, low, X, Y, u: add(mul(base, o), up, s), v: add(mul(up, o), base, -s)}; }
  const share = f => ids.reduce((s, i) => s + f(i), 0) / ids.length, isHead = share(i => skin[i].get('head_24') ?? 0) > .5 && share(i => loose[i]) < .4, hair = share(i => loose[i] > .25 && kind[i] !== 2 ? 1 : 0) > .5;
  Object.assign(c, best, {ids, scale: isHead ? DENSE.head : hair ? DENSE.hair : DENSE.rest, head: isHead, hair}); if (c.h > c.w) { [c.w, c.h] = [c.h, c.w]; [c.X, c.Y] = [c.Y, c.X.map(x => -x)]; c.low = [c.low[1], -(c.low[0] + c.h)]; [c.u, c.v] = [c.v, mul(c.u, -1)]; }
}
const tall = [...charts].sort((a, b) => b.h * b.scale - a.h * a.scale);
const lay = pixels => { let x = 0, y = 0, row = 0; for (const c of tall) { const w = Math.ceil(c.w * c.scale * pixels) + GAP * 2, h = Math.ceil(c.h * c.scale * pixels) + GAP * 2; if (w > ATLAS) return false; if (x + w > ATLAS) { x = 0; y += row; row = 0; } if (y + h > ATLAS) return false; c.at = [x + GAP, y + GAP]; x += w; row = Math.max(row, h); } return true; };
let low = 10, high = 8000; while (high - low > 1) { const mid = (low + high) / 2; if (lay(mid)) low = mid; else high = mid; } lay(low);
say('doku', charts.length, 'parça, metrede', low.toFixed(0), 'nokta, yüzey', size.reduce((a, b) => a + b, 0).toFixed(1), 'm²');

// Köşeler parça parça çoğalır; dokudaki yerleri (px)
const V = {spot: [], u: [], v: [], tangent: [], sign: []}, tri = new Uint32Array(index.length);
for (const c of charts) { const local = new Map(); c.ids.forEach((i, k) => { local.set(i, V.spot.length); V.spot.push(i); V.u.push(c.at[0] + .5 + (c.X[k] - c.low[0]) * c.scale * low); V.v.push(c.at[1] + .5 + (c.Y[k] - c.low[1]) * c.scale * low); const n = facing[i], t = unit(add(c.u, n, -dot(c.u, n))); V.tangent.push(t); V.sign.push(dot(cross(n, t), c.v) > 0 ? -1 : 1); }); for (const t of c.list) for (let k = 0; k < 3; k++) tri[t * 3 + k] = local.get(index[t * 3 + k]); }

// --- 5) aktarma: yeni dokunun her noktası, asıl yüzeydeki en yakın yerin rengini alır ---
const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'koz-'));
const pixels = (i, side) => { const file = path.join(temp, 'k' + i), im = src.g.images[src.g.textures[i].source]; fs.writeFileSync(file, src.view(im.bufferView)); return {side, px: execFileSync('ffmpeg', ['-nostdin', '-v', 'error', '-i', file, '-vf', `scale=${side}:${side}`, '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'], {maxBuffer: 1 << 28, timeout: 60000})}; };
const mat = src.g.materials[part.material], [paint, rough, bump] = [pixels(mat.pbrMetallicRoughness.baseColorTexture.index, 4096), pixels(mat.pbrMetallicRoughness.metallicRoughnessTexture.index, 2048), pixels(mat.normalTexture.index, 4096)];
const sample = ({side, px}, u, v, out) => { const x = Math.min(side - 1.001, Math.max(0, u * side - .5)), y = Math.min(side - 1.001, Math.max(0, v * side - .5)), a = Math.floor(x), b = Math.floor(y), s = x - a, t = y - b, o = (b * side + a) * 3, r = side * 3; for (let k = 0; k < 3; k++) out[k] = (px[o + k] * (1 - s) + px[o + 3 + k] * s) * (1 - t) + (px[o + r + k] * (1 - s) + px[o + r + 3 + k] * s) * t; };
const CELL = .01, LOW = [-.6, -.05, -1.6], GRID = [120, 280, 310], cellOf = (v, k) => Math.min(GRID[k] - 1, Math.max(0, Math.floor((v - LOW[k]) / CELL))), HP = Float64Array.from(H.P), HI = H.I, sources = HI.length / 3;
const startAt = new Uint32Array(GRID[0] * GRID[1] * GRID[2] + 1); let bin;
{ const each = f => { for (let t = 0; t < sources; t++) { const c = [0, 1, 2].map(k => [HP[HI[t * 3] * 3 + k], HP[HI[t * 3 + 1] * 3 + k], HP[HI[t * 3 + 2] * 3 + k]]), a = c.map((v, k) => cellOf(Math.min(...v), k)), b = c.map((v, k) => cellOf(Math.max(...v), k)); for (let z = a[2]; z <= b[2]; z++) for (let y = a[1]; y <= b[1]; y++) for (let x = a[0]; x <= b[0]; x++) f((z * GRID[1] + y) * GRID[0] + x, t); } }; each(o => startAt[o + 1]++); for (let i = 1; i < startAt.length; i++) startAt[i] += startAt[i - 1]; bin = new Uint32Array(startAt.at(-1)); const fill = startAt.slice(); each((o, t) => { bin[fill[o]++] = t; }); }
const hit = {t: -1, v: 0, w: 0, d: 9}, seenBy = new Uint32Array(sources); let stamp = 0;
function closest(px, py, pz, nx, ny, nz) { // en yakın asıl üçgen (yüzü aynı yana bakan)
  hit.t = -1; hit.d = 9; stamp++; const cx = cellOf(px, 0), cy = cellOf(py, 1), cz = cellOf(pz, 2), inside = (v, k, c) => { const q = v - LOW[k] - c * CELL; return Math.min(q, CELL - q); }, edge = Math.max(0, Math.min(inside(px, 0, cx), inside(py, 1, cy), inside(pz, 2, cz)));
  for (let ring = 0; ring < 7; ring++) {
    if (hit.t >= 0 && hit.d < ((ring - 1) * CELL + edge) ** 2) break; // bakılan kutunun dışında daha yakını olamaz
    for (let z = Math.max(0, cz - ring); z <= Math.min(GRID[2] - 1, cz + ring); z++) for (let y = Math.max(0, cy - ring); y <= Math.min(GRID[1] - 1, cy + ring); y++) { const shell = Math.abs(z - cz) === ring || Math.abs(y - cy) === ring; for (let x = cx - ring; x <= cx + ring; x += shell || !ring ? 1 : ring * 2) { if (x < 0 || x >= GRID[0]) continue; const o = (z * GRID[1] + y) * GRID[0] + x; for (let q = startAt[o]; q < startAt[o + 1]; q++) {
      const t = bin[q]; if (seenBy[t] === stamp) continue; seenBy[t] = stamp; const A = HI[t * 3] * 3, B = HI[t * 3 + 1] * 3, C = HI[t * 3 + 2] * 3, ax = HP[A], ay = HP[A + 1], az = HP[A + 2], ux = HP[B] - ax, uy = HP[B + 1] - ay, uz = HP[B + 2] - az, wx = HP[C] - ax, wy = HP[C + 1] - ay, wz = HP[C + 2] - az, X = px - ax, Y = py - ay, Zz = pz - az;
      const gx = uy * wz - uz * wy, gy = uz * wx - ux * wz, gz = ux * wy - uy * wx, wrong = gx * nx + gy * ny + gz * nz < 0, d1 = ux * X + uy * Y + uz * Zz, d2 = wx * X + wy * Y + wz * Zz, uu = ux * ux + uy * uy + uz * uz, ww = wx * wx + wy * wy + wz * wz, uw = ux * wx + uy * wy + uz * wz, det = uu * ww - uw * uw || 1e-20;
      let v = (d1 * ww - d2 * uw) / det, w = (d2 * uu - d1 * uw) / det; if (v < 0 || w < 0 || v + w > 1) { let best = 9e9, bv = 0, bw = 0; const test = (v, w) => { const e = (X - ux * v - wx * w) ** 2 + (Y - uy * v - wy * w) ** 2 + (Zz - uz * v - wz * w) ** 2; if (e < best) { best = e; bv = v; bw = w; } }; test(Math.min(1, Math.max(0, d1 / uu)), 0); test(0, Math.min(1, Math.max(0, d2 / ww))); const k = Math.min(1, Math.max(0, (d2 - d1 + uu - uw) / (uu + ww - 2 * uw || 1e-20))); test(1 - k, k); v = bv; w = bw; }
      const d = (X - ux * v - wx * w) ** 2 + (Y - uy * v - wy * w) ** 2 + (Zz - uz * v - wz * w) ** 2 + (wrong ? 4e-4 : 0); if (d < hit.d) { hit.d = d; hit.t = t; hit.v = v; hit.w = w; }
    } } }
  }
}
const made = {color: Buffer.alloc(ATLAS * ATLAS * 3), rough: Buffer.alloc(ATLAS * ATLAS * 3), normal: Buffer.alloc(ATLAS * ATLAS * 3, 128)}, full = new Uint8Array(ATLAS * ATLAS), rgb = [0, 0, 0]; let clash = 0, far = 0, done = 0;
for (let t = 0; t < faces; t++) {
  const c = [0, 1, 2].map(k => tri[t * 3 + k]), [ax, bx, cx] = c.map(i => V.u[i]), [ay, by, cy] = c.map(i => V.v[i]), d = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax); if (Math.abs(d) < 1e-9) continue;
  const p = c.map(i => points[V.spot[i]]), n = c.map(i => facing[V.spot[i]]), tan = c.map(i => V.tangent[i]), sign = V.sign[c[0]], pad = 1.2 / Math.sqrt(Math.abs(d)), dark = c.every(i => { const q = V.spot[i]; return loose[q] > .5 && kind[q] !== 2 && points[q][2] < .8 && points[q][1] > .6; }); // yelenin ucu asılda yanlışlıkla beyaz boyanmış
  for (let y = Math.max(0, Math.floor(Math.min(ay, by, cy) - 1)); y <= Math.min(ATLAS - 1, Math.ceil(Math.max(ay, by, cy) + 1)); y++) for (let x = Math.max(0, Math.floor(Math.min(ax, bx, cx) - 1)); x <= Math.min(ATLAS - 1, Math.ceil(Math.max(ax, bx, cx) + 1)); x++) {
    const X = x + .5 - ax, Y = y + .5 - ay; let v = (X * (cy - ay) - Y * (cx - ax)) / d, w = ((bx - ax) * Y - (by - ay) * X) / d; const inside = v >= -1e-4 && w >= -1e-4 && v + w <= 1.0001, o = y * ATLAS + x; if (!inside && (full[o] || v < -pad || w < -pad || v + w > 1 + pad)) continue; if (inside && full[o] === 2) { clash++; continue; }
    v = Math.min(1, Math.max(0, v)); w = Math.min(1 - v, Math.max(0, w)); const u = 1 - v - w, at = k => p[0][k] * u + p[1][k] * v + p[2][k] * w, N = unit([0, 1, 2].map(k => n[0][k] * u + n[1][k] * v + n[2][k] * w));
    closest(at(0), at(1), at(2), N[0], N[1], N[2]); if (hit.t < 0) { far++; continue; } full[o] = inside ? 2 : 1; done++;
    const [A, B, C] = [0, 1, 2].map(k => HI[hit.t * 3 + k]), r = 1 - hit.v - hit.w, su = H.U[A * 2] * r + H.U[B * 2] * hit.v + H.U[C * 2] * hit.w, sv = H.U[A * 2 + 1] * r + H.U[B * 2 + 1] * hit.v + H.U[C * 2 + 1] * hit.w;
    sample(paint, su, sv, rgb); if (dark && rgb[2] > 60) rgb[0] = rgb[1] = rgb[2] = 14; for (let k = 0; k < 3; k++) made.color[o * 3 + k] = rgb[k]; sample(rough, su, sv, rgb); for (let k = 0; k < 3; k++) made.rough[o * 3 + k] = rgb[k];
    // Kabartma: asıl yüzeyin yönü, yeni yüzeyin eksenlerinde
    sample(bump, su, sv, rgb); const m = rgb.map(q => q / 127.5 - 1), P = i => [HP[i * 3], HP[i * 3 + 1], HP[i * 3 + 2]], e1 = sub(P(B), P(A)), e2 = sub(P(C), P(A)), u1 = H.U[B * 2] - H.U[A * 2], v1 = H.U[B * 2 + 1] - H.U[A * 2 + 1], u2 = H.U[C * 2] - H.U[A * 2], v2 = H.U[C * 2 + 1] - H.U[A * 2 + 1], turned = u1 * v2 - u2 * v1 < 0 ? -1 : 1;
    const HN = unit([0, 1, 2].map(k => H.N[A * 3 + k] * r + H.N[B * 3 + k] * hit.v + H.N[C * 3 + k] * hit.w)), T0 = mul(add(mul(e1, v2), e2, -v1), turned), ST = unit(add(T0, HN, -dot(T0, HN))), B0 = mul(add(mul(e2, u1), e1, -u2), -turned), SB = unit(add(B0, HN, -dot(B0, HN)));
    const world = unit(add(add(mul(ST, m[0]), SB, m[1]), HN, Math.max(m[2], .05))), T = unit([0, 1, 2].map(k => tan[0][k] * u + tan[1][k] * v + tan[2][k] * w)), LT = unit(add(T, N, -dot(T, N))), LB = mul(cross(N, LT), sign), q = [dot(world, LT), dot(world, LB), Math.max(dot(world, N), .15)], l = Math.hypot(...q);
    for (let k = 0; k < 3; k++) made.normal[o * 3 + k] = Math.round((q[k] / l * .5 + .5) * 255);
  }
}
say('aktarıldı', done, 'nokta; üst üste', clash, 'bulunamayan', far);
// Parçaların arası komşusunun rengiyle dolar: uzaktan bakınca (küçük doku) kenarlardan siyah sızmasın
for (let round = 0, edge = []; round < 40; round++) { const list = round ? edge : full.reduce((a, f, i) => (f && a.push(i), a), []), next = []; for (const o of list) for (const s of [1, -1, ATLAS, -ATLAS]) { const q = o + s; if (q < 0 || q >= full.length || full[q]) continue; full[q] = 1; for (const b of Object.values(made)) b.copy(b, q * 3, o * 3, o * 3 + 3); next.push(q); } edge = next; if (!edge.length) break; }
const jpeg = (buffer, side, q) => { const from = path.join(temp, 'ham'), to = path.join(temp, 'b.jpg'); fs.writeFileSync(from, buffer); execFileSync('ffmpeg', ['-nostdin', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', `${ATLAS}x${ATLAS}`, '-i', from, '-vf', `scale=${side}:${side}:flags=area`, '-q:v', q, '-pix_fmt', 'yuvj444p', to], {timeout: 60000}); return fs.readFileSync(to); };
const images = [['renk', jpeg(made.color, ATLAS, '2')], ['puruz', jpeg(made.rough, ATLAS / 2, '3')], ['normal', jpeg(made.normal, ATLAS / 2, '2')]]; fs.rmSync(temp, {recursive: true});

// --- 6) iskelet: eski atın kemikleri, eklemleri bu atın ölçülerine kayar ---
const old = open(BONES), g = old.g, joints = g.skins[0].joints, names = joints.map(j => g.nodes[j].name), at = n => names.indexOf(n), parent = joints.map(() => -1); joints.forEach((n, i) => (g.nodes[n].children ?? []).forEach(c => { parent[joints.indexOf(c)] = i; }));
const turnOf = joints.map(n => g.nodes[n].rotation ?? [0, 0, 0, 1]), moveOf = joints.map(n => g.nodes[n].translation ?? [0, 0, 0]), pose = [], poseOf = i => pose[i] ??= parent[i] < 0 ? {t: moveOf[i], r: turnOf[i]} : (p => ({t: add(p.t, turn(p.r, moveOf[i])), r: qmul(p.r, turnOf[i])}))(poseOf(parent[i])); joints.forEach((_, i) => poseOf(i));
const model = p => mul(add(p, [0, FLOOR, Z]), 1 / SCALE), REST = new Map(), BIND = new Map();
for (const kind of ['front', 'rear']) for (let k = 0; k < 4; k++) { const a = LEG[kind + '.L'][k], b = LEG[kind + '.R'][k], mean = [(a[0] - b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2]; for (const s of ['L', 'R']) { REST.set(LEG_BONES[`${kind}.${s}`][k], model([mean[0] * (s === 'L' ? 1 : -1), mean[1], mean[2]])); BIND.set(LEG_BONES[`${kind}.${s}`][k], {t: model(LEG[`${kind}.${s}`][k])}); } }
for (const [bone, p] of [...NECK, ...TAIL]) { REST.set(bone, model([0, p[1], p[2]])); BIND.set(bone, {t: model(p)}); }
joints.forEach((_, i) => { if (!REST.has(names[i])) REST.set(names[i], null); });
const restAt = [], place = i => restAt[i] ??= REST.get(names[i]) ?? (parent[i] < 0 ? pose[i].t : add(place(parent[i]), sub(pose[i].t, pose[parent[i]].t))); joints.forEach((_, i) => place(i));
joints.forEach((n, i) => { const p = parent[i]; g.nodes[n].translation = p < 0 ? restAt[i] : turn(inv(pose[p].r), sub(restAt[i], restAt[p])); });
// Bağlanma duruşu: kemik, modeldeki eklemden bir sonrakine bakacak kadar döner
for (const bones of Object.values(LEG_BONES)) bones.forEach((b, k) => { const n = bones[k + 1]; BIND.get(b).r = n ? qmul(between(unit(sub(restAt[at(n)], restAt[at(b)])), unit(sub(BIND.get(n).t, BIND.get(b).t))), pose[at(b)].r) : pose[at(b)].r; });
for (const [b, , degrees] of NECK) { const a = degrees * Math.PI / 360; BIND.get(b).r = qmul([0, Math.sin(a), 0, Math.cos(a)], pose[at(b)].r); }
const inverse = joints.flatMap((_, i) => { const b = BIND.get(names[i]) ?? {t: restAt[i]}, r = inv(b.r ?? pose[i].r), t = mul(turn(r, b.t), -1), c = [[1, 0, 0], [0, 1, 0], [0, 0, 1]].map(e => turn(r, e)); return [...c[0], 0, ...c[1], 0, ...c[2], 0, ...t, 1]; });

// --- yaz ---
const pieces = [], views = [], accessors = []; let offset = 0;
const put = bytes => { const gap = (4 - bytes.length % 4) % 4; views.push({buffer: 0, byteOffset: offset, byteLength: bytes.length}); pieces.push(bytes, Buffer.alloc(gap)); offset += bytes.length + gap; return views.length - 1; };
const accessor = (array, type, componentType, extra = {}) => { accessors.push({bufferView: put(Buffer.from(array.buffer, array.byteOffset, array.byteLength)), componentType, count: array.length / {SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4, MAT4: 16}[type], type, ...extra}); return accessors.length - 1; };
const placed = V.spot.map(i => model(points[i])), bound = V.spot.map(i => { const list = [...skin[i]].sort((a, b) => b[1] - a[1]).slice(0, 4), sum = list.reduce((s, q) => s + q[1], 0); while (list.length < 4) list.push(['chest', 0]); return list.map(([b, w]) => [at(b), w / sum]); });
const attributes = {
  POSITION: accessor(Float32Array.from(placed.flat()), 'VEC3', 5126, {min: [0, 1, 2].map(k => Math.min(...placed.map(p => p[k]))), max: [0, 1, 2].map(k => Math.max(...placed.map(p => p[k])))}),
  NORMAL: accessor(Float32Array.from(V.spot.flatMap(i => facing[i])), 'VEC3', 5126), TANGENT: accessor(Float32Array.from(V.tangent.flatMap((t, i) => [...t, V.sign[i]])), 'VEC4', 5126),
  TEXCOORD_0: accessor(Float32Array.from(V.u.flatMap((u, i) => [u / ATLAS, V.v[i] / ATLAS])), 'VEC2', 5126), COLOR_0: accessor(Float32Array.from(V.spot.flatMap(i => [loose[i], loose[i], loose[i], 1])), 'VEC4', 5126),
  JOINTS_0: accessor(Uint16Array.from(bound.flatMap(b => b.map(q => q[0]))), 'VEC4', 5123), WEIGHTS_0: accessor(Float32Array.from(bound.flatMap(b => b.map(q => q[1]))), 'VEC4', 5126),
};
const holder = g.nodes.findIndex(n => n.mesh !== undefined);
g.meshes = [{name: 'at', primitives: [{attributes, indices: accessor(tri, 'SCALAR', 5125), material: 0}]}]; g.nodes[holder].mesh = 0; g.nodes[holder].skin = 0; delete g.animations; g.skins = [{...g.skins[0], inverseBindMatrices: accessor(Float32Array.from(inverse), 'MAT4', 5126)}];
g.images = images.map(([name, bytes]) => ({name, mimeType: 'image/jpeg', bufferView: put(bytes)})); g.textures = images.map((_, i) => ({source: i})); delete g.samplers; delete g.extensionsUsed; delete g.extensionsRequired;
g.materials = [{name: 'koz', pbrMetallicRoughness: {baseColorTexture: {index: 0}, metallicRoughnessTexture: {index: 1}}, normalTexture: {index: 2}}]; g.bufferViews = views; g.accessors = accessors; g.buffers = [{byteLength: offset}]; g.asset = {version: '2.0', generator: 'ember_horse.mjs'};
let json = Buffer.from(JSON.stringify(g)); json = Buffer.concat([json, Buffer.alloc((4 - json.length % 4) % 4, 32)]);
const head = Buffer.alloc(20), middle = Buffer.alloc(8); head.writeUInt32LE(0x46546c67, 0); head.writeUInt32LE(2, 4); head.writeUInt32LE(28 + json.length + offset, 8); head.writeUInt32LE(json.length, 12); head.writeUInt32LE(0x4e4f534a, 16); middle.writeUInt32LE(offset, 0); middle.writeUInt32LE(0x004e4942, 4);
fs.writeFileSync(OUT, Buffer.concat([head, json, middle, ...pieces]));
say(OUT, ((28 + json.length + offset) / 1e6).toFixed(1), 'MB', faces, 'üçgen', V.spot.length, 'köşe');
