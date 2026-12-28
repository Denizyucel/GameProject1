// Işık Tiranı'nın modeli: Meshy'nin yaptığı zırhlı beden (koyu, düz saçlı çıkmıştı) + X'in asıl modelinin başı (x-asil.glb: sarı,
// kıvırcık saç; açılıştaki ve heykellerdeki yüz; ölçüleri ve kemikleri sadeleştirilmiş eski x.glb'den). Pelerin altına boyanır. Çalıştırma (proje kökünden; ffmpeg ister):
//   node tools/planet/x_head.mjs   → godot/assets/enemies/isik-tirani.glb, sonra godot --headless --path godot --import
// Yüzeyler: 0 zırh, 1 pelerin, 2 baş (yalnızca Head kemiğine bağlı), 3 hale (mühür çatlayınca dağılır). Başın köşe rengi, dinlenme
// halindeki yerini tutar (FACE_FROM'dan FACE_SIZE'a 0..1): planet_x_face.gdshader yaldızı, gözleri ve yaşları buna göre çizer.
import fs from 'fs';
import os from 'os';
import path from 'path';
import {execFileSync} from 'child_process';
import {MeshoptSimplifier} from 'meshoptimizer';

const BODY = 'public/models/Characters/Enemy/isik-tirani.glb', HEAD = 'public/models/Characters/X/x.glb',
  DETAIL = 'public/models/Characters/X/x-asil.glb', OUT = 'godot/assets/enemies/isik-tirani.glb';
const SCALE = 0.95 / 1.7 * 1.0; // baş, bedenin boyuna göre
const SHIFT = [0.003, 0.005, -0.006]; // başın yeri (modelin birimiyle; 1 birim oyunda 2.1 m): yakanın ortasına, biraz yukarıda
const PAINT = [0, 0.002, 0.0]; // köşe renginin (yüzün boyası: göz, yaş, yaldız) dayandığı yer; başı kaydırınca bu DEĞİŞMEZ
// Boyun: eski başın boynundan yalnızca öndeki bir kabuk kalıyordu (kopuk duruyordu). Çenenin altından eğik bir düzlemle kesilir, yerine
// çeneden yakanın içine inen dolu bir boyun kurulur (makeNeck); üstü başla, altı göğüsle döner. Yaka ona yer açsın diye biraz genişler.
const NECK = {x: 0.0, z: 0.001, cut: 0.7345, cutZ: 0.030, slope: 0.85, reach: 0.047, bottom: 0.684, collar: 0.730, gap: 0.0022,
  columns: 56, rows: 18, widen: 0.0045, follow: 0.12};
const CAPE = [0.95, 0.6, 0.2, 1]; // krem kumaşın üstüne altın
const FACE_FROM = [-0.14, 0.68, -0.14], FACE_SIZE = 0.28;
const N = 1024;
// Baş, X'in Meshy'deki ayrıntılı asılından (DETAIL; 1,4 milyon üçgen, iskeletsiz) alınır: x.glb onun sadeleştirilmişi, yüzü birkaç üçgendi, göz
// kapakları boyaydı. TO_OLD: asılın yeri x.glb'nin ölçüsünde (en yakın noktalarla hizalandı, fark 0,02 mm). BUDGET: en çok kaç üçgen kalsın.
const TO_OLD = {scale: 0.89512, move: [0.00087, 0.85088, -0.00577]};
const BUDGET = {eyes: 5000, face: 9000, rest: 15000};

function convert(bytes, options) { // resmi ffmpeg ile çevirir (dosya üzerinden: iki yönlü boruda ara sıra takılıp kalıyordu)
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'x-head-')), from = path.join(dir, 'a'), to = path.join(dir, 'b');
  fs.writeFileSync(from, bytes); execFileSync('ffmpeg', ['-nostdin', '-v', 'error', '-i', from, ...options, to], {timeout: 30000});
  const out = fs.readFileSync(to); fs.rmSync(dir, {recursive: true}); return out;
}

function load(file) {
  const d = fs.readFileSync(file), n = d.readUInt32LE(12);
  const g = JSON.parse(d.subarray(20, 20 + n)), bin = d.subarray(28 + n);
  const acc = i => {
    const a = g.accessors[i], v = g.bufferViews[a.bufferView], c = {SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4, MAT4: 16}[a.type];
    const T = {5126: Float32Array, 5125: Uint32Array, 5123: Uint16Array, 5121: Uint8Array}[a.componentType];
    const o = bin.byteOffset + (v.byteOffset || 0) + (a.byteOffset || 0);
    return new T(bin.buffer.slice(o, o + a.count * c * T.BYTES_PER_ELEMENT));
  };
  const image = t => { const v = g.bufferViews[g.images[g.textures[t].source].bufferView]; return bin.subarray(v.byteOffset, v.byteOffset + v.byteLength); };
  const p = g.meshes[0].primitives[0], m = {g, bin, image, a: {}};
  for (const k in p.attributes) m.a[k] = acc(p.attributes[k]);
  m.index = acc(p.indices);
  if (g.skins) { m.joints = g.skins[0].joints.map(i => g.nodes[i].name.replace('mixamorig:', '')); m.inverse = acc(g.skins[0].inverseBindMatrices); }
  const pbr = g.materials[0].pbrMetallicRoughness;
  const decode = t => convert(image(t.index), ['-vf', `scale=${N}:${N}`, '-f', 'rawvideo', '-pix_fmt', 'rgb24']);
  m.pixels = decode(pbr.baseColorTexture); m.metal = decode(pbr.metallicRoughnessTexture); // metal: mavi kanalı
  return m;
}

const jointAt = (m, name) => { // dinlenme yeri: ters bağlama matrisinin tersi (dönüş + öteleme)
  const o = m.joints.indexOf(name) * 16, q = m.inverse.subarray(o, o + 16);
  return [0, 1, 2].map(r => -(q[r * 4] * q[12] + q[r * 4 + 1] * q[13] + q[r * 4 + 2] * q[14]) / (q[r * 4] ** 2 + q[r * 4 + 1] ** 2 + q[r * 4 + 2] ** 2));
};

function triangles(m) { // her üçgen: köşeler, orta nokta, renk, başa bağlılık
  const {POSITION: P, TEXCOORD_0: U, JOINTS_0: J, WEIGHTS_0: W} = m.a, list = [];
  const head = m.joints.map(n => n === 'Head' || n === 'HeadTop_End' || n === 'headfront');
  for (let t = 0; t < m.index.length; t += 3) {
    const v = [m.index[t], m.index[t + 1], m.index[t + 2]], mid = [0, 0, 0], uv = [0, 0]; let h = 0;
    for (const i of v) {
      for (let a = 0; a < 3; a++) mid[a] += P[i * 3 + a] / 3;
      uv[0] += U[i * 2] / 3; uv[1] += U[i * 2 + 1] / 3;
      for (let k = 0; k < 4; k++) if (head[J[i * 4 + k]]) h += W[i * 4 + k] / 3;
    }
    const x = Math.min(N - 1, Math.floor((uv[0] - Math.floor(uv[0])) * N)), y = Math.min(N - 1, Math.floor((uv[1] - Math.floor(uv[1])) * N));
    list.push({v, mid, uv, h, c: [0, 1, 2].map(a => m.pixels[(y * N + x) * 3 + a])});
  }
  return list;
}

function label(m, list) { // birbirine bağlı parçalar (aynı yerdeki köşeler bir)
  const P = m.a.POSITION, key = new Map(), id = [], par = [];
  for (let i = 0; i < P.length / 3; i++) {
    const k = [0, 1, 2].map(a => Math.round(P[i * 3 + a] * 1e4)).join();
    if (!key.has(k)) { key.set(k, par.length); par.push(par.length); }
    id.push(key.get(k));
  }
  const find = x => { while (par[x] !== x) x = par[x] = par[par[x]]; return x; };
  for (const t of list) { par[find(id[t.v[0]])] = find(id[t.v[1]]); par[find(id[t.v[0]])] = find(id[t.v[2]]); }
  const groups = new Map();
  for (const t of list) { t.part = find(id[t.v[0]]); if (!groups.has(t.part)) groups.set(t.part, []); groups.get(t.part).push(t); }
  return [...groups.values()].sort((a, b) => b.length - a.length);
}

const body = load(BODY), old = load(HEAD);
const [skin, cape, halo, ...rest] = label(body, triangles(body));
const eyes = rest.filter(g => g[0].h > 0.8), cloth = rest.filter(g => g[0].h <= 0.8);
const neckB = jointAt(body, 'Neck'), headB = jointAt(body, 'Head'), headO = jointAt(old, 'Head'), neckO = jointAt(old, 'Neck');
const isSkin = c => c[0] > c[2] + 25 && c[0] > 95 && c[0] - c[1] < 75 && c[2] > 50;
console.log('boyun', neckB, 'baş', headB, '| eski', neckO, headO, '| gözler', eyes.length);
// Bedenin kendi boynu çıkar; yakanın altın kenarı (başa bağlı olsa da) zırhta kalır. edge: artı yakadır, eksi ten (metal olmayan, mavi de
// olmayan yer; yakanın önündeki V'nin içi). Yakayla tenin paylaştığı üçgenler küçük parçalara bölünür ve edge'in 0'ından kesilir.
const SPLIT = 4, RIM_TOP = 0.7375, RIM_LOW = 0.720;
const metalAt = (px, py) => { let m = 0; for (let j = -2; j <= 2; j++) for (let i = -2; i <= 2; i++) m += body.metal[(Math.min(N - 1, Math.max(0, py + j)) * N + Math.min(N - 1, Math.max(0, px + i))) * 3 + 2] / 25; return m; };
let rim = null; // yakanın üst kenarının yüksekliği (açıya göre); aşağıda ölçülür
const edge = (t, w) => {
  const {TEXCOORD_0: U, POSITION: P} = body.a, sum = (A, n, c) => t.v.reduce((o, i, k) => o + A[i * n + c] * w[k], 0);
  const [px, py] = [0, 1].map(c => { const q = sum(U, 2, c); return Math.min(N - 1, Math.floor((q - Math.floor(q)) * N)); }), o = (py * N + px) * 3;
  const [x, y, z] = [0, 1, 2].map(c => sum(P, 3, c));
  let e = y < RIM_LOW ? 60 : Math.max(metalAt(px, py) - (rim ? 40 : 80), (body.pixels[o + 2] + 6 - body.pixels[o]) * 3);
  if (z > 0.015) e = Math.min(e, (Math.abs(x + 0.0018) - 0.0016 - (y - 0.695) * 0.28) * 20000 + (y < 0.695 ? 1000 : 0));
  return Math.min(e, ((rim ? rim(Math.atan2(x, z - 0.001)) : RIM_TOP) - y) * 20000);
};
const flesh = t => { let n = 0, all = 0; for (let a = 0; a <= 5; a++) for (let b = 0; a + b <= 5; b++) { all++; n += edge(t, [a / 5, b / 5, 1 - (a + b) / 5]) < 0; } return n / all; };
const byNeck = t => Math.hypot(t.mid[0] - neckB[0], t.mid[2] - 0.002) < 0.05 && t.mid[1] > 0.685 && t.mid[1] < 0.746;
const added = {POSITION: [], NORMAL: [], TEXCOORD_0: [], JOINTS_0: [], WEIGHTS_0: [], TANGENT: []}, first = body.a.POSITION.length / 3;
function blend(t, w) { // üçgenin içinde yeni köşe
  const one = w.findIndex(q => q > 0.999); if (one >= 0) return t.v[one];
  for (const [k, n] of [['POSITION', 3], ['NORMAL', 3], ['TEXCOORD_0', 2], ['TANGENT', 4]]) if (body.a[k]) for (let c = 0; c < n; c++) added[k].push(t.v.reduce((o, i, q) => o + body.a[k][i * n + c] * w[q], 0));
  const bones = new Map(); t.v.forEach((i, q) => { for (let c = 0; c < 4; c++) { const j = body.a.JOINTS_0[i * 4 + c]; bones.set(j, (bones.get(j) ?? 0) + body.a.WEIGHTS_0[i * 4 + c] * w[q]); } });
  const four = [...bones].sort((a, b) => b[1] - a[1]).slice(0, 4), all = four.reduce((a, b) => a + b[1], 0);
  for (let c = 0; c < 4; c++) { added.JOINTS_0.push(four[c]?.[0] ?? 0); added.WEIGHTS_0.push((four[c]?.[1] ?? 0) / all); }
  return first + added.POSITION.length / 3 - 1;
}
{ // Kenar dokudan tırtıklı okunuyor: 36 yönde yakanın bittiği yükseklik bulunur, yumuşatılır; kesim o düzgün çizgiden
  const bins = Array.from({length: 36}, () => []), P = body.a.POSITION;
  for (const t of skin) if (byNeck(t)) for (let a = 0; a <= 8; a++) for (let b = 0; a + b <= 8; b++) {
    const w = [a / 8, b / 8, 1 - (a + b) / 8], p = [0, 1, 2].map(c => t.v.reduce((o, i, k) => o + P[i * 3 + c] * w[k], 0));
    if (p[1] > RIM_LOW && edge(t, w) > 0) bins[Math.floor((Math.atan2(p[0], p[2] - 0.001) / Math.PI / 2 + 0.5) * 36) % 36].push(p[1]);
  }
  let top = bins.map(q => q.length ? q.sort((a, b) => a - b)[Math.floor(q.length * 0.97)] : RIM_LOW);
  for (let k = 14; k < 22; k++) top[k] = Math.max(top[13], top[22]); // önde V açıklığı var: orada ölçü yanıltır, V'yi edge keser
  for (let k = 0; k < 3; k++) top = top.map((v, i) => (top[(i + 35) % 36] + 2 * v + top[(i + 1) % 36]) / 4);
  console.log('yakanın üstü', top.map(v => v.toFixed(4)).join(' '));
  rim = angle => { const q = (angle / Math.PI / 2 + 0.5) * 36 - 0.5, i = Math.floor(q), f = q - i; return top[(i + 36) % 36] * (1 - f) + top[(i + 37) % 36] * f; };
}
const face = [], armour = [];
for (const t of skin) {
  const share = byNeck(t) ? flesh(t) : t.h > 0.45 ? 1 : 0;
  if (share === 1 || share === 0) { (share > 0.5 ? face : armour).push(t); continue; }
  const made = new Map(), at = w => { const k = w.map(q => q.toFixed(4)).join(); if (!made.has(k)) made.set(k, blend(t, w)); return made.get(k); };
  const piece = (...ab) => {
    const w = ab.map(([a, b]) => [a / SPLIT, b / SPLIT, 1 - (a + b) / SPLIT]), e = w.map(q => edge(t, q)), poly = [];
    for (let k = 0; k < 3; k++) {
      const n = (k + 1) % 3;
      if (e[k] >= 0) poly.push(w[k]);
      if (e[k] >= 0 !== e[n] >= 0) { const f = e[k] / (e[k] - e[n]); poly.push(w[k].map((q, c) => q + (w[n][c] - q) * f)); }
    }
    for (let k = 2; k < poly.length; k++) armour.push({...t, v: [at(poly[0]), at(poly[k - 1]), at(poly[k])]});
  };
  if (share > 0.5) face.push(t); // yalnızca kemik ağırlıkları için
  for (let a = 0; a < SPLIT; a++) for (let b = 0; a + b < SPLIT; b++) { piece([a, b], [a + 1, b], [a, b + 1]); if (a + b < SPLIT - 1) piece([a + 1, b], [a + 1, b + 1], [a, b + 1]); }
}
for (const k in added) if (body.a[k]) { const T = body.a[k].constructor, both = new T(body.a[k].length + added[k].length); both.set(body.a[k]); both.set(added[k], body.a[k].length); body.a[k] = both; }
const teal = c => c[2] > c[0] - 2;
// eski yakanın altın kenarı: boynun çevresinde, çenenin altında, ten rengi olmayan
const jaw = headO[1] + 0.012;
const pale = c => c[0] > 150 && c[2] > 95;
const around = t => Math.hypot(t.mid[0] - neckO[0], t.mid[2] - neckO[2]);
const smooth = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); };
const mix = (a, b, t) => a.map((c, k) => c + (b[k] - c) * t), unit = v => { const l = Math.hypot(...v) || 1; return v.map(c => c / l); };
const fine = detail();
const texel = (pixels, u, v) => { const o = (Math.min(N - 1, Math.max(0, Math.floor((v - Math.floor(v)) * N))) * N + Math.min(N - 1, Math.max(0, Math.floor((u - Math.floor(u)) * N)))) * 3; return [pixels[o], pixels[o + 1], pixels[o + 2]]; };
const brown = c => c[0] - c[2] > 38 && c[2] < 76 && c[0] < 185;
const isHair = t => t.mid[1] > 1.415 && brown(t.c) && texel(fine.metal, ...t.uv)[2] < 60; // zırhın altın işlemeleri de kahverengi, ama metal
softenBags();
const headTris = await simplify(label(fine, triangles(fine).filter(t => t.mid[1] > jaw || isHair(t) || (t.h > 0.45 && !teal(t.c) && !brown(t.c) && (pale(t.c) || around(t) > 0.115) && texel(fine.metal, ...t.uv)[2] < 60)))[0]); // en büyük parça: yakanın kırıntıları kalmasın

// Ayrıntılı model, x.glb'nin ölçüsünde. Kemiği yok: başa bağlılığı (W) en yakın eski köşeden alınır
function detail() {
  const m = load(DETAIL), P = m.a.POSITION, n = P.length / 3;
  for (let i = 0; i < P.length; i++) P[i] = P[i] * TO_OLD.scale + TO_OLD.move[i % 3];
  const cell = 0.03, grid = new Map(), O = old.a.POSITION, key = (p, d = [0, 0, 0]) => p.map((v, a) => Math.floor(v / cell) + d[a]).join(), high = jaw + 0.02;
  for (const t of triangles(old)) for (const i of t.v) { const p = [O[i * 3], O[i * 3 + 1], O[i * 3 + 2]]; if (p[1] < 1.3) continue; const k = key(p); if (!grid.has(k)) grid.set(k, []); grid.get(k).push([p, t.h]); }
  m.joints = ['Head']; m.a.JOINTS_0 = new Uint16Array(n * 4); m.a.WEIGHTS_0 = new Float32Array(n * 4);
  for (let i = 0; i < n; i++) {
    const p = [P[i * 3], P[i * 3 + 1], P[i * 3 + 2]]; if (p[1] < 1.36 || Math.abs(p[0]) > 0.25) continue;
    if (p[1] > high) { m.a.WEIGHTS_0[i * 4] = 1; continue; }
    let best = 1e9, h = 0;
    for (let x = -1; x <= 1; x++) for (let y = -1; y <= 1; y++) for (let z = -1; z <= 1; z++) for (const [q, w] of grid.get(key(p, [x, y, z])) ?? []) { const d = (q[0] - p[0]) ** 2 + (q[1] - p[1]) ** 2 + (q[2] - p[2]) ** 2; if (d < best) { best = d; h = w; } }
    m.a.WEIGHTS_0[i * 4] = h;
  }
  const keep = []; for (let t = 0; t < m.index.length; t += 3) if ([0, 1, 2].every(k => P[m.index[t + k] * 3 + 1] > 1.36 && Math.abs(P[m.index[t + k] * 3]) < 0.25)) keep.push(m.index[t], m.index[t + 1], m.index[t + 2]);
  m.index = Uint32Array.from(keep);
  return m;
}

// Asılda göz altlarının kenarı keskin bir yay: ışıkta parlak çizgi oluyordu. Alt kirpiklerin altı yumuşatılır, kapağa dokunulmaz
function softenBags() {
  const {POSITION: P, NORMAL: Q} = fine.a, spots = new Map(), id = i => [0, 1, 2].map(a => Math.round(P[i * 3 + a] * 1e5)).join();
  const share = p => { const x = Math.abs(Math.abs(p[0] - 0.0008) - 0.027) / 0.026, y = p[1] - 1.557; return p[2] < 0.045 ? 0 : (1 - smooth(0.75, 1, x)) * smooth(-0.022, -0.014, y) * (1 - smooth(-0.0065, -0.0035, y)); };
  const got = new Map(), node = i => { if (!got.has(i)) { const k = id(i); if (!spots.has(k)) spots.set(k, {p: [P[i * 3], P[i * 3 + 1], P[i * 3 + 2]], n: [Q[i * 3], Q[i * 3 + 1], Q[i * 3 + 2]], next: new Set(), all: new Set()}); const o = spots.get(k); o.all.add(i); got.set(i, o); } return got.get(i); };
  for (let t = 0; t < fine.index.length; t += 3) {
    const v = [0, 1, 2].map(k => fine.index[t + k]); if (P[v[0] * 3 + 2] < 0.04 || Math.abs(P[v[0] * 3 + 1] - 1.545) > 0.03 || Math.abs(P[v[0] * 3]) > 0.07) continue;
    const o = v.map(node); for (const a of o) for (const b of o) if (a !== b) a.next.add(b);
  }
  const move = [...spots.values()].map(o => ({o, w: share(o.p)})).filter(q => q.w > 0.001 && q.o.next.size > 2);
  for (let k = 0; k < 40; k++) {
    const to = move.map(({o}) => ['p', 'n'].map(c => [0, 1, 2].map(a => { let sum = 0; for (const q of o.next) sum += q[c][a]; return sum / o.next.size; })));
    move.forEach(({o, w}, i) => { o.p = mix(o.p, to[i][0], w * 0.6); o.n = unit(mix(o.n, to[i][1], w * 0.6)); });
  }
  for (const {o} of move) for (const i of o.all) { P.set(o.p, i * 3); Q.set(o.n, i * 3); }
  console.log('göz altında yumuşayan köşe', move.length);
}

// Üçgenleri azaltır; göz çevresinde sık, yüzde orta, saçta seyrek. Bölgelerin ortak köşeleri yerinde kalır (aralarında çatlak olmasın)
async function simplify(list) {
  await MeshoptSimplifier.ready;
  const {POSITION: P, NORMAL: Q, TEXCOORD_0: U} = fine.a, n = P.length / 3, extra = new Float32Array(n * 5), zone = {eyes: [], face: [], rest: []}, owner = new Map(), locked = new Uint8Array(n);
  for (let i = 0; i < n; i++) extra.set([Q[i * 3], Q[i * 3 + 1], Q[i * 3 + 2], U[i * 2], U[i * 2 + 1]], i * 5);
  const place = i => [0, 1, 2].map(a => Math.round(P[i * 3 + a] * 1e5)).join();
  for (const t of list) {
    const [x, y, z] = t.mid, side = Math.abs(Math.abs(x - 0.0008) - 0.029), eye = z > 0.05 && Math.hypot(side / 0.024, (y - 1.557) / 0.017) < 1, skinny = z > 0.02 && !brown(t.c) && Math.hypot(x, (y - 1.55) / 1.5) < 0.075;
    const name = eye ? 'eyes' : skinny ? 'face' : 'rest'; zone[name].push(...t.v);
    for (const i of t.v) { const k = place(i); if (!owner.has(k)) owner.set(k, {name, all: new Set()}); const o = owner.get(k); o.all.add(i); if (o.name !== name) o.shared = true; }
  }
  for (const o of owner.values()) if (o.shared) for (const i of o.all) locked[i] = 1;
  const out = {};
  for (const name in zone) {
    const [index] = MeshoptSimplifier.simplifyWithAttributes(Uint32Array.from(zone[name]), P, 3, extra, 5, [0.25, 0.25, 0.25, 0.5, 0.5], locked, Math.min(BUDGET[name] * 3, zone[name].length), 0.05, name === 'rest' ? ['Permissive', 'Prune'] : []);
    console.log('sadeleşti', name, zone[name].length / 3, '→', index.length / 3); out[name] = triangles({...fine, index});
  }
  return [...out.eyes, ...out.face, ...remap(out.rest, list)];
}

// Sadeleşen üçgenin köşeleri dokunun ayrı yerlerinde kalabilir: içinden zırhın mavisi geçer. Öyleyse yakınındaki asıl üçgenlerin dokudaki
// düzlemi uzatılır; renk çevresine en çok benzeyen seçilir.
function remap(list, source) {
  const {POSITION: P, NORMAL: Q, TEXCOORD_0: U} = fine.a, at = i => [P[i * 3], P[i * 3 + 1], P[i * 3 + 2]], uvAt = i => [U[i * 2], U[i * 2 + 1]];
  const minus = (a, b) => a.map((v, k) => v - b[k]), dot = (a, b) => a.reduce((o, v, k) => o + v * b[k], 0), length = a => Math.hypot(...a);
  const ratio = t => Math.max(...[0, 1, 2].map(k => length(minus(uvAt(t.v[k]), uvAt(t.v[(k + 1) % 3]))) / (length(minus(at(t.v[k]), at(t.v[(k + 1) % 3]))) + 1e-7)));
  const usual = source.filter((t, k) => k % 50 === 0).map(ratio).sort((a, b) => a - b), most = usual[usual.length >> 1] * 2;
  const cell = 0.004, grid = new Map(), key = (p, d = [0, 0, 0]) => ((Math.floor(p[0] / cell) + d[0] + 512) * 1024 + Math.floor(p[1] / cell) + d[1]) * 1024 + Math.floor(p[2] / cell) + d[2] + 512;
  for (const t of source) { const k = key(t.mid); if (!grid.has(k)) grid.set(k, []); grid.get(k).push(t); }
  const spots = []; for (let a = 0; a <= 4; a++) for (let b = 0; a + b <= 4; b++) spots.push([a / 4, b / 4, 1 - (a + b) / 4]);
  const far = (uv, tone) => spots.reduce((o, w) => { const c = texel(fine.pixels, dot(w, uv.map(q => q[0])), dot(w, uv.map(q => q[1]))); return o + Math.max(0, length(minus(c, tone)) - 40); }, 0);
  const more = {P: [], Q: [], U: []}, first = P.length / 3; let fixed = 0, left = 0;
  for (const t of list) {
    const near = []; for (let x = -1; x <= 1; x++) for (let y = -1; y <= 1; y++) for (let z = -1; z <= 1; z++) for (const q of grid.get(key(t.mid, [x, y, z])) ?? []) { q.away = (q.mid[0] - t.mid[0]) ** 2 + (q.mid[1] - t.mid[1]) ** 2 + (q.mid[2] - t.mid[2]) ** 2; near.push(q); }
    if (!near.length) { left++; continue; }
    near.sort((a, b) => a.away - b.away);
    const middle = c => near.slice(0, 15).map(q => q.c[c]).sort((a, b) => a - b)[Math.min(15, near.length) >> 1], tone = [0, 1, 2].map(middle), own = t.v.map(uvAt), stretched = ratio(t) > most;
    if (!stretched && far(own, tone) < 700) continue;
    let best = {cost: stretched ? 1e9 : far(own, tone), uv: own};
    for (const q of near.slice(0, 60)) {
      const [a, b, c] = q.v.map(at), e = minus(b, a), f = minus(c, a), ee = dot(e, e), ef = dot(e, f), ff = dot(f, f), det = ee * ff - ef * ef; if (det < 1e-16) continue;
      const [ua, ub, uc] = q.v.map(uvAt);
      const uv = t.v.map(i => { const d = minus(at(i), a), de = dot(d, e), df = dot(d, f), s = (de * ff - df * ef) / det, r = (df * ee - de * ef) / det; return [0, 1].map(k => ua[k] + (ub[k] - ua[k]) * s + (uc[k] - ua[k]) * r); });
      if (uv.some(w => w.some(v => v < 0 || v > 1))) continue;
      const cost = far(uv, tone); if (cost < best.cost) best = {cost, uv}; if (cost === 0) break;
    }
    fixed++;
    t.v = t.v.map((i, k) => { more.P.push(...at(i)); more.Q.push(Q[i * 3], Q[i * 3 + 1], Q[i * 3 + 2]); more.U.push(...best.uv[k]); return first + more.P.length / 3 - 1; });
  }
  for (const [name, extra] of [['POSITION', more.P], ['NORMAL', more.Q], ['TEXCOORD_0', more.U]]) { const all = new Float32Array(fine.a[name].length + extra.length); all.set(fine.a[name]); all.set(extra, fine.a[name].length); fine.a[name] = all; }
  console.log('dokusu yeniden eşlenen', fixed, 'eşlenemeyen', left);
  return list;
}
console.log('yüz çıktı', face.length, 'zırh', armour.length, 'yeni baş', headTris.length);

// ---- yaz ----
const g = body.g, chunks = [body.bin.subarray(0, g.buffers[0].byteLength)];
let size = chunks[0].length;
const add = buffer => {
  const pad = (4 - size % 4) % 4; if (pad) { chunks.push(Buffer.alloc(pad)); size += pad; }
  g.bufferViews.push({buffer: 0, byteOffset: size, byteLength: buffer.length}); chunks.push(buffer); size += buffer.length; return g.bufferViews.length - 1;
};
const accessor = (array, type, componentType, extra = {}) => {
  const c = {SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4}[type];
  g.accessors.push({bufferView: add(Buffer.from(array.buffer, array.byteOffset, array.byteLength)), componentType, count: array.length / c, type, ...extra});
  return g.accessors.length - 1;
};
function primitive(m, list, material) {
  const map = new Map(), idx = []; for (const t of list) for (const i of t.v) { if (!map.has(i)) map.set(i, map.size); idx.push(map.get(i)); }
  const from = [...map.keys()], take = (a, n) => { const o = new Float32Array(from.length * n); from.forEach((i, k) => { for (let c = 0; c < n; c++) o[k * n + c] = a[i * n + c]; }); return o; };
  const P = take(m.a.POSITION, 3), joints = new Uint16Array(from.length * 4), W = take(m.a.WEIGHTS_0, 4);
  from.forEach((i, k) => { for (let c = 0; c < 4; c++) joints[k * 4 + c] = m.a.JOINTS_0[i * 4 + c]; });
  const attributes = {POSITION: accessor(P, 'VEC3', 5126, bounds(P)), NORMAL: accessor(take(m.a.NORMAL, 3), 'VEC3', 5126),
    TEXCOORD_0: accessor(take(m.a.TEXCOORD_0, 2), 'VEC2', 5126), JOINTS_0: accessor(joints, 'VEC4', 5123), WEIGHTS_0: accessor(W, 'VEC4', 5126)};
  if (m.a.TANGENT) attributes.TANGENT = accessor(take(m.a.TANGENT, 4), 'VEC4', 5126);
  return {attributes, indices: accessor(new Uint32Array(idx), 'SCALAR', 5125), material};
}

// ---- baş ve boyun ----
const around2 = p => ({a: Math.atan2(p[0] - NECK.x, p[2] - NECK.z), r: Math.hypot(p[0] - NECK.x, p[2] - NECK.z)}); // açı: 0 ön, + sol yanı
const near = (a, b) => Math.abs(Math.atan2(Math.sin(a - b), Math.cos(a - b)));

// Yakanın içi: her açıda en dar yeri (çenenin altından göğse)
function collarInside(y0, y1) {
  const P = body.a.POSITION, out = [];
  for (const t of armour) {
    const v = t.v.map(i => [P[i * 3], P[i * 3 + 1], P[i * 3 + 2]]);
    for (let a = 0; a <= 6; a++) for (let b = 0; a + b <= 6; b++) {
      const p = [0, 1, 2].map(c => (v[0][c] * a + v[1][c] * b + v[2][c] * (6 - a - b)) / 6);
      if (p[1] > y0 && p[1] < y1) out.push(around2(p));
    }
  }
  return angle => out.reduce((m, q) => near(q.a, angle) < 0.16 ? Math.min(m, q.r) : m, 0.034);
}

function makeHead() {
  const vertices = [], faces = [], seam = [], head = body.joints.indexOf('Head'), uvOf = [];
  const put = (p, n, uv, weights) => vertices.push({p, n, uv, weights}) - 1;
  const plane = p => p[1] - (NECK.cut + SHIFT[1] + (NECK.cutZ + SHIFT[2] - p[2]) * NECK.slope); // artı: kalan yan
  const made = new Map();
  const read = i => ({p: [0, 1, 2].map(a => (fine.a.POSITION[i * 3 + a] - headO[a]) * SCALE + headB[a] + SHIFT[a]),
    n: [0, 1, 2].map(a => fine.a.NORMAL[i * 3 + a]), uv: [fine.a.TEXCOORD_0[i * 2], fine.a.TEXCOORD_0[i * 2 + 1]]});
  for (const t of headTris) {
    const v = t.v.map(read), middle = [0, 1, 2].map(a => (v[0].p[a] + v[1].p[a] + v[2].p[a]) / 3), hair = t.c[2] < 62 && t.c[0] > t.c[2] * 1.7;
    const neck = around2(middle).r < NECK.reach && middle[2] > NECK.z - 0.03 && !hair;
    if (!neck || v.every(q => plane(q.p) >= 0)) {
      faces.push(t.v.map((i, k) => { if (!made.has(i)) made.set(i, put(v[k].p, v[k].n, v[k].uv)); return made.get(i); }));
      continue;
    }
    const poly = []; // düzlemin üstünde kalan parça
    for (let k = 0; k < 3; k++) {
      const a = v[k], b = v[(k + 1) % 3], da = plane(a.p), db = plane(b.p);
      if (da >= 0) poly.push(a);
      if (da >= 0 !== db >= 0) {
        const f = da / (da - db), c = {p: mix(a.p, b.p, f), n: unit(mix(a.n, b.n, f)), uv: mix(a.uv, b.uv, f)};
        poly.push(c); if (isSkin(t.c)) seam.push({...around2(c.p), y: c.p[1], n: c.n, uv: c.uv});
      }
    }
    const ids = poly.map(q => put(q.p, q.n, q.uv));
    for (let k = 2; k < ids.length; k++) faces.push([ids[0], ids[k - 1], ids[k]]);
  }
  makeNeck(seam, put, faces);
  const n = vertices.length, P = new Float32Array(n * 3), N3 = new Float32Array(n * 3), U = new Float32Array(n * 2), C = new Float32Array(n * 4), J = new Uint16Array(n * 4), W = new Float32Array(n * 4);
  vertices.forEach((v, k) => {
    P.set(v.p, k * 3); N3.set(v.n, k * 3); U.set(v.uv, k * 2);
    C.set([0, 1, 2].map(a => Math.min(1, Math.max(0, (v.p[a] - SHIFT[a] + PAINT[a] - FACE_FROM[a]) / FACE_SIZE))).concat(1), k * 4);
    (v.weights ?? [[head, 1]]).forEach(([j, w], c) => { J[k * 4 + c] = j; W[k * 4 + c] = w; });
  });
  return {attributes: {POSITION: accessor(P, 'VEC3', 5126, bounds(P)), NORMAL: accessor(N3, 'VEC3', 5126), TEXCOORD_0: accessor(U, 'VEC2', 5126),
    JOINTS_0: accessor(J, 'VEC4', 5123), WEIGHTS_0: accessor(W, 'VEC4', 5126), COLOR_0: accessor(C, 'VEC4', 5126)}, indices: accessor(new Uint32Array(faces.flat()), 'SCALAR', 5125), material: 2};
}

// Kesimden kalan kırıntılar silinir, yakadaki küçük delikler (en çok 5 kenar) kapatılır
function tidyCollar() {
  const P = body.a.POSITION, key = i => [0, 1, 2].map(a => Math.round(P[i * 3 + a] * 2e4)).join();
  const crumbs = new Set(label(body, armour.map(t => t)).filter(g => g.length < 12 && g.every(t => byNeck(t) && P[t.v[0] * 3 + 1] > 0.725)).flat());
  if (crumbs.size) armour.splice(0, armour.length, ...armour.filter(t => !crumbs.has(t)));
  const edges = new Map();
  for (const t of armour) for (let k = 0; k < 3; k++) {
    const a = t.v[k], b = t.v[(k + 1) % 3], id = [key(a), key(b)]; if (id[0] === id[1]) continue;
    const back = id[1] + '|' + id[0]; if (edges.has(back)) edges.delete(back); else edges.set(id.join('|'), {from: id[0], to: id[1], a, b, t});
  }
  const next = new Map([...edges.values()].map(e => [e.from, e])); let filled = 0;
  for (const e of edges.values()) {
    if (!byNeck(e.t) || !next.has(e.from)) continue;
    const loop = [e]; while (loop.length <= 5 && loop.at(-1).to !== e.from && next.has(loop.at(-1).to)) loop.push(next.get(loop.at(-1).to));
    if (loop.length < 3 || loop.length > 5 || loop.at(-1).to !== e.from) continue;
    for (let k = 1; k + 1 < loop.length; k++) armour.push({...e.t, v: [loop[0].a, loop[k + 1].a, loop[k].a]});
    loop.forEach(q => next.delete(q.from)); filled++;
  }
  console.log('yaka: silinen kırıntı', crumbs.size, 'kapanan delik', filled);
}

// Yaka metal: başı değil boynun dibini izler (eskiden kenarı başa bağlıydı, baş eğilince buruşuyordu)
function stiffenCollar() {
  const {JOINTS_0: J, WEIGHTS_0: W} = body.a, head = ['Head', 'HeadTop_End', 'headfront'].map(n => body.joints.indexOf(n)), neck = body.joints.indexOf('Neck');
  for (const i of neckVertices) {
    const bones = new Map();
    for (let k = 0; k < 4; k++) { const w = W[i * 4 + k], up = head.includes(J[i * 4 + k]); for (const [j, q] of up ? [[J[i * 4 + k], w * NECK.follow], [neck, w * (1 - NECK.follow)]] : [[J[i * 4 + k], w]]) bones.set(j, (bones.get(j) ?? 0) + q); }
    const four = [...bones].sort((a, b) => b[1] - a[1]).slice(0, 4), all = four.reduce((a, b) => a + b[1], 0);
    for (let k = 0; k < 4; k++) { J[i * 4 + k] = four[k]?.[0] ?? 0; W[i * 4 + k] = (four[k]?.[1] ?? 0) / all; }
  }
}

// Çevresindeki bedenin (yaka, asıl boyun) kemik ağırlıklarının ortalaması: boyun yakayla birlikte hareket etsin
function weightsAt(p) {
  const {POSITION: P, JOINTS_0: J, WEIGHTS_0: W} = body.a, sum = new Map();
  for (const i of neckVertices) {
    const d = (P[i * 3] - p[0]) ** 2 + (P[i * 3 + 1] - p[1]) ** 2 + (P[i * 3 + 2] - p[2]) ** 2, w = Math.exp(-d / (2 * 0.009 ** 2));
    for (let k = 0; k < 4; k++) sum.set(J[i * 4 + k], (sum.get(J[i * 4 + k]) ?? 0) + W[i * 4 + k] * w);
  }
  const total = [...sum.values()].reduce((a, b) => a + b, 0), up = smooth(0.722, 0.742, p[1]), head = body.joints.indexOf('Head');
  for (const [j, w] of sum) sum.set(j, w / total * (1 - up));
  sum.set(head, (sum.get(head) ?? 0) + up);
  const four = [...sum].sort((a, b) => b[1] - a[1]).slice(0, 4), all = four.reduce((a, b) => a + b[1], 0);
  return four.map(([j, w]) => [j, w / all]);
}

// Dokuda düz ten rengi bir kare: boynun kaplaması (kesik yerin rengine en yakın, en düzgün)
function skinPatch(seam) {
  const at = (u, v) => { const x = Math.min(N - 1, Math.max(0, Math.floor((u - Math.floor(u)) * N))), y = Math.min(N - 1, Math.max(0, Math.floor((v - Math.floor(v)) * N))); return [0, 1, 2].map(a => fine.pixels[(y * N + x) * 3 + a]); };
  const tones = seam.map(q => at(...q.uv)).filter(isSkin), tone = [0, 1, 2].map(a => tones.map(c => c[a]).sort((x, y) => x - y)[tones.length >> 1]);
  let best = {cost: 1e9}; const size = 30;
  for (let y = 0; y + size < N; y += 4) for (let x = 0; x + size < N; x += 4) {
    let cost = 0; for (let j = 0; j <= size && cost < best.cost; j += 2) for (let i = 0; i <= size; i += 2) { const o = ((y + j) * N + x + i) * 3; for (let a = 0; a < 3; a++) cost += Math.abs(fine.pixels[o + a] - tone[a]) ** 3; } // küp: tek bir koyu çizgi bile pahalı
    if (cost < best.cost) best = {cost, x, y};
  }
  console.log('ten', tone, 'kare', best.x, best.y, 'fark', Math.cbrt(best.cost / 16 ** 2 / 3).toFixed(1));
  return (across, down) => { const fold = t => 1 - Math.abs(((t % 2) + 2) % 2 - 1); return [(best.x + 4 + fold(across) * (size - 8)) / N, (best.y + 4 + fold(down) * (size - 8)) / N]; };
}

function makeNeck(seam, put, faces) {
  const inside = collarInside(0.700, NECK.collar + 0.006), patch = skinPatch(seam);
  const columns = [];
  for (let c = 0; c < NECK.columns; c++) {
    const angle = c / NECK.columns * Math.PI * 2 - Math.PI;
    let sum = 0, r = 0, y = 0; let n = [0, 0, 0];
    for (const q of seam) { const w = Math.exp(-((near(q.a, angle) / 0.09) ** 2)); if (w < 1e-4 || q.r > 0.044) continue; sum += w; r += q.r * w; y += q.y * w; n = n.map((v, k) => v + q.n[k] * w); }
    const known = smooth(0.05, 0.6, sum), out = [Math.sin(angle), 0, Math.cos(angle)];
    const back = {r: 0.0275, y: 0.768}; // ensede kesik yok: saçın içine girer
    columns.push({angle, out, r: known ? back.r + (r / sum - back.r) * known : back.r, y: known ? back.y + (y / sum - back.y) * known : back.y,
      n: unit(mix(out, sum ? unit(n) : out, known)), low: inside(angle) + NECK.widen - NECK.gap});
  }
  const even = (key, times) => { for (let k = 0; k < times; k++) { const v = columns.map(q => q[key]); columns.forEach((q, i) => { q[key] = (v[(i + v.length - 1) % v.length] + 2 * v[i] + v[(i + 1) % v.length]) / 4; }); } };
  even('low', 6);
  const grid = columns.map(q => {
    const line = [[q.y + 0.016, q.r - 0.012], [q.y + 0.007, q.r - 0.0035], [q.y, q.r - 0.0003]]; // başın içinde kalan ucu
    for (let k = 1; k <= NECK.rows; k++) {
      const y = q.y + (NECK.bottom - q.y) * k / NECK.rows, t = smooth(q.y, NECK.collar - 0.004, y);
      let r = q.r + (Math.min(q.low, q.r + 0.002) - q.r) * t;
      const tendon = Math.exp(-(((Math.abs(q.angle) - 0.55 - (y - 0.70) * 9) / 0.2) ** 2)), notch = Math.exp(-((q.angle / 0.3) ** 2)); // boyun kasları ve boğaz çukuru
      r += (tendon * 0.0011 - notch * 0.0012) * smooth(0.690, 0.712, y) * (1 - smooth(q.y - 0.016, q.y, y));
      line.push([y, r]);
    }
    return line.map(([y, r]) => [NECK.x + q.out[0] * r, y, NECK.z + q.out[2] * r]);
  });
  const rows = grid[0].length, ids = [];
  for (let c = 0; c <= NECK.columns; c++) {
    const i = c % NECK.columns, q = columns[i], L = grid[(i + NECK.columns - 1) % NECK.columns], R = grid[(i + 1) % NECK.columns];
    ids.push(grid[i].map((p, k) => {
      const up = grid[i][Math.max(0, k - 1)], down = grid[i][Math.min(rows - 1, k + 1)], a = R[k].map((v, j) => v - L[k][j]), b = up.map((v, j) => v - down[j]);
      let normal = unit([b[1] * a[2] - b[2] * a[1], b[2] * a[0] - b[0] * a[2], b[0] * a[1] - b[1] * a[0]]);
      if (normal[0] * q.out[0] + normal[2] * q.out[2] < 0) normal = normal.map(v => -v);
      normal = unit(mix(q.n, normal, smooth(q.y, q.y - 0.018, p[1])));
      return put(p, normal, patch(c / NECK.columns * 4, (q.y - p[1]) / 0.045), weightsAt(p));
    }));
  }
  for (let c = 0; c < NECK.columns; c++) for (let k = 0; k + 1 < rows; k++) faces.push([ids[c][k], ids[c][k + 1], ids[c + 1][k + 1]], [ids[c][k], ids[c + 1][k + 1], ids[c + 1][k]]);
  console.log('boyun:', NECK.columns * (rows - 1) * 2, 'üçgen, kesik yarıçapı', columns.map(q => q.r.toFixed(3)).filter((_, i) => i % 7 === 0).join(' '), '| yaka', columns.map(q => q.low.toFixed(3)).filter((_, i) => i % 7 === 0).join(' '));
}

const bounds = P => { const lo = [9, 9, 9], hi = [-9, -9, -9]; for (let k = 0; k < P.length; k++) { lo[k % 3] = Math.min(lo[k % 3], P[k]); hi[k % 3] = Math.max(hi[k % 3], P[k]); } return {min: lo, max: hi}; };
const neckVertices = [...new Set([...armour, ...face].flatMap(t => t.v))].filter(i => { const p = [0, 1, 2].map(a => body.a.POSITION[i * 3 + a]); return around2(p).r < 0.045 && p[1] > 0.67 && p[1] < 0.75; });
tidyCollar(); stiffenCollar();
const headPrimitive = makeHead();
for (const i of new Set(armour.flatMap(t => t.v))) { // yaka genişler: boyuna yer açılsın (yukarıda en çok, omuzda hiç)
  const p = [0, 1, 2].map(a => body.a.POSITION[i * 3 + a]), {a, r} = around2(p), by = NECK.widen * smooth(0.690, 0.716, p[1]) * (1 - smooth(0.036, 0.056, r));
  body.a.POSITION[i * 3] += Math.sin(a) * by; body.a.POSITION[i * 3 + 2] += Math.cos(a) * by;
}
const texture = (t, name) => {
  const jpg = fine.image(t); // zaten jpg
  g.images.push({bufferView: add(jpg), mimeType: 'image/jpeg', name}); g.textures.push({sampler: 0, source: g.images.length - 1}); return {index: g.textures.length - 1};
};
g.materials[0].name = 'zirh';
g.materials.push({...structuredClone(g.materials[0]), name: 'pelerin', doubleSided: true});
g.materials[1].pbrMetallicRoughness.baseColorFactor = CAPE;
g.materials.push({...structuredClone(g.materials[0]), name: 'hale'}); // sırası aşağıda düzelir
const pbr = fine.g.materials[0].pbrMetallicRoughness;
g.materials.splice(2, 0, {name: 'bas', doubleSided: true, normalTexture: texture(fine.g.materials[0].normalTexture.index, 'bas_normal'),
  pbrMetallicRoughness: {baseColorTexture: texture(pbr.baseColorTexture.index, 'bas_renk'), metallicRoughnessTexture: texture(pbr.metallicRoughnessTexture.index, 'bas_metal')}});
g.meshes[0].primitives = [primitive(body, [...armour, ...cloth.flat()], 0), primitive(body, cape, 1), headPrimitive, primitive(body, halo, 3)];
let bin = Buffer.concat(chunks); if (bin.length % 4) bin = Buffer.concat([bin, Buffer.alloc(4 - bin.length % 4)]);
g.buffers[0].byteLength = bin.length;
let json = Buffer.from(JSON.stringify(g)); json = Buffer.concat([json, Buffer.alloc((4 - json.length % 4) % 4, 32)]);
const top = Buffer.alloc(20); top.write('glTF'); top.writeUInt32LE(2, 4); top.writeUInt32LE(28 + json.length + bin.length, 8); top.writeUInt32LE(json.length, 12); top.write('JSON', 16);
const mid = Buffer.alloc(8); mid.writeUInt32LE(bin.length, 0); mid.write('BIN\0', 4, 'binary');
fs.writeFileSync(OUT, Buffer.concat([top, json, mid, bin]));
console.log(OUT, ((28 + json.length + bin.length) / 1e6).toFixed(1), 'MB');
