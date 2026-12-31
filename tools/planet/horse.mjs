// Köz atının hareketleri: iskelete bağlanmış model (ember_horse.mjs) ile Meshy'nin dört hareketi (bekleme, yürüyüş, dörtnal, koşu; depar da koşudan) tek dosyada
// birleşir. Hareketler başka bir ata göre yapılmış: gövde eğik duruyor, toynaklar kayıyor, havada kalıyor ya da yere giriyordu. Burada her
// harekette gövde, baş, kuyruk ve bacakların sırası (hangi toynak ne zaman) olduğu gibi kalır; gövde düzeltilir, toynakların yolu yeniden çizilir:
// yerdeyken tam zeminde, düz ve sabit hızla geriye gider, sonra kalkıp öne savrulur. Bacak ona göre bükülür (IK: toynağın yeri belli, üstteki iki
// kemiğin açısı hesaplanır). Yazılan "doğal hız" (m/sn) planet_horse.gd GAITS'tedir: burada bir ayar değişirse oraya da yaz.
// Çalıştırma (proje kökünden, ~3 sn; önce ember_horse.mjs):
//   node tools/planet/horse.mjs   → godot/assets/horse/koz-at.glb, sonra godot --headless --path godot --import
import fs from 'fs';
import path from 'path';

const MODEL = process.env.AT_OUT ?? 'public/models/Horse/koz-at.glb', DIR = 'public/models/Characters/kemik-at/', OUT = process.env.AT_SON ?? 'godot/assets/horse/koz-at.glb';
const SCALE = 3.2; // oyundaki boy çarpanı (planet_horse.gd SCALE ile aynı)
// duty: toynağın yerde geçirdiği pay; reach: yerdeyken gittiği yol (model birimi, x SCALE = m); lift: ön / arka toynağın kalkışı; fold: havadaki ayağın dizden
// geriye katlanması (radyan); tail: kuyruğun arkaya kalkması ve sallanması (radyan)
const CLIPS = [
  {name: 'bekleme', file: 'bekleme.glb', still: true, tail: [0, 0.04]},
  {name: 'yuruyus', file: 'yuruyus.glb', duty: 0.62, reach: 0.24, lift: [0.045, 0.04], fold: [0.5, 0.2], tail: [0.1, 0.05]},
  {name: 'tiris', file: 'dortnal.glb', duty: 0.33, reach: 0.27, lift: [0.09, 0.07], fold: [0.6, 0.25], tail: [0.45, 0.07]}, // Meshy adı "Canter" ama ayaklar çapraz ikişerli: tırıs
  {name: 'dortnal', file: 'kosu.glb', duty: 0.27, reach: 0.3, lift: [0.1, 0.09], fold: [1.0, 0.3], tail: [0.95, 0.1], glide: 0.13, tip: 0.7},
  // Shift'li depar: dörtnalla aynı ayak sırası ve süre (planet_horse.gd birinden ötekine adımı bozmadan geçer), adımı daha uzun, gövdesi daha çok yaylanır.
  // stretch: boyun öne uzanır (boynun iki eklemi aşağı), baş yola bakar (radyan)
  {name: 'depar', file: 'kosu.glb', duty: 0.24, reach: 0.34, lift: [0.12, 0.11], fold: [1.15, 0.42], tail: [1.15, 0.13], sway: 0.85, stretch: [0.3, 0.22, -0.3], glide: 0.15, tip: 0.8},
];
const SWAY = 0.55; // gövdenin öne arkaya yaylanması, hazır hareketinkinin bu kadarı: ağır at, uzun bacaklı kemik at gibi sallanmaz
const ARM = [0.6, 0.42]; // ön bacağın üstü (omuz - dirsek) toynağın gidişine ne kadar uyar, en çok (radyan): dirsek gövdeye yakın kalır, bilek kırılır
// tip: ön toynağın kalkarken ucuna devrilmesi (radyan)
const GLIDE = 0.075; // bacak yetişmezse omuz en çok bu kadar aşağı kayar (m; atın omzu gövdeye kasla asılıdır, kemikle bağlı değildir). Dörtnalda glide: az gelince bacak bir karede dümdüz geriliyordu
const NECK = [['head_04', 0.45], ['head_15', 0.45]]; // gövde düzelince boyun aşağı iner: düzeltmenin bu kadarı geri kaldırılır
// Baş ve boyun: hazır harekette ikisi tek parçaydı, omzun dibinden 40° sallanıyordu (dörtnalda başı 60 cm inip kalkıyordu). Burada boynun kökü gövdeden bağımsız
// dengede durur, sallanmanın kalanı boyna yayılır, baş tersine döner ki hep ileri baksın. [kökte kalan pay, boynun iki ekleminde, başın tersine dönüşü]
const NOD = {yuruyus: [0.6, 0.15, 0.4], tiris: [0.4, 0.1, 0.4], dortnal: [0.14, 0.09, 0.42], depar: [0.2, 0.1, 0.45]};
const MIDDLE = [0.215, -0.15]; // basışın ortası (z): ön ayakta omzun, arka ayakta kalçanın altı
const LEGS = [['frontLeg.L_01', 'frontLwr.L', 'frontHorselink.L', 'frontToe.L'], ['frontLeg.R_01', 'frontLwr.R', 'frontHorselink.R', 'frontToe.R'], ['rearUpr.L', 'rearLwr.L', 'rearHorselink.L', 'rearToe.L'], ['rearUpr.R', 'rearLwr.R', 'rearHorselink.R', 'rearToe.R']];
const FPS = 120; // içe aktarma da (koz-at.glb.import animation/fps) 120: 30 iken dörtnalda toynak kayıyordu

// --- vektör ve dönüş (kuaterniyon: x, y, z, w) ---
const add = (a, b) => a.map((v, i) => v + b[i]), sub = (a, b) => a.map((v, i) => v - b[i]), mul = (a, k) => a.map(v => v * k), dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]], len = a => Math.sqrt(dot(a, a)), unit = a => mul(a, 1 / (len(a) || 1));
const qmul = (a, b) => [a[3] * b[0] + a[0] * b[3] + a[1] * b[2] - a[2] * b[1], a[3] * b[1] - a[0] * b[2] + a[1] * b[3] + a[2] * b[0], a[3] * b[2] + a[0] * b[1] - a[1] * b[0] + a[2] * b[3], a[3] * b[3] - a[0] * b[0] - a[1] * b[1] - a[2] * b[2]];
const inv = q => [-q[0], -q[1], -q[2], q[3]], turn = (q, v) => { const u = [q[0], q[1], q[2]], t = mul(cross(u, v), 2); return add(add(v, mul(t, q[3])), cross(u, t)); };
const norm = q => { const l = Math.hypot(...q); return q.map(v => v / l); }, axis = (a, r) => [...mul(a, Math.sin(r / 2)), Math.cos(r / 2)];
const between = (a, b) => { const c = cross(a, b), d = dot(a, b); return norm([...c, 1 + d]); };
const slerp = (a, b, t) => { let d = a.reduce((s, v, i) => s + v * b[i], 0); if (d < 0) { b = b.map(v => -v); d = -d; } if (d > 0.9995) return norm(a.map((v, i) => v + (b[i] - v) * t)); const o = Math.acos(d); return a.map((v, i) => (v * Math.sin((1 - t) * o) + b[i] * Math.sin(t * o)) / Math.sin(o)); };
const smooth = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); }, wrap = (x, n) => ((x % n) + n) % n;

function open(file) {
  const f = fs.readFileSync(file), n = f.readUInt32LE(12), g = JSON.parse(f.subarray(20, 20 + n)), bin = f.subarray(28 + n);
  const view = i => { const v = g.bufferViews[i]; return bin.subarray(v.byteOffset ?? 0, (v.byteOffset ?? 0) + v.byteLength); };
  const read = i => { const a = g.accessors[i], v = g.bufferViews[a.bufferView], c = {SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4, MAT4: 16}[a.type], T = {5126: Float32Array, 5125: Uint32Array, 5123: Uint16Array, 5121: Uint8Array}[a.componentType], o = bin.byteOffset + (v.byteOffset ?? 0) + (a.byteOffset ?? 0); return new T(bin.buffer.slice(o, o + a.count * c * T.BYTES_PER_ELEMENT)); };
  return {g, view, read};
}

const base = open(MODEL), g = base.g, joints = g.skins[0].joints, names = joints.map(i => g.nodes[i].name), at = n => names.indexOf(n);
const parent = joints.map(() => -1); joints.forEach((n, i) => (g.nodes[n].children ?? []).forEach(c => { parent[joints.indexOf(c)] = i; }));
const order = []; { const visit = i => { order.push(i); joints.forEach((_, c) => { if (parent[c] === i) visit(c); }); }; joints.forEach((_, i) => { if (parent[i] === -1) visit(i); }); }
const restT = joints.map(n => g.nodes[n].translation ?? [0, 0, 0]), restR = joints.map(n => g.nodes[n].rotation ?? [0, 0, 0, 1]);
const forward = pose => { const G = []; for (const i of order) { const p = parent[i]; G[i] = p === -1 ? {t: pose.t[i], r: pose.r[i]} : {t: add(G[p].t, turn(G[p].r, pose.t[i])), r: qmul(G[p].r, pose.r[i])}; } return G; };
const rest = forward({t: restT, r: restR});

// Toynağın köşeleri (en çok toe kemiğine bağlı olanlar), kemiğe göre
const floor = -1.188 / SCALE, part = g.meshes[0].primitives[0], P = base.read(part.attributes.POSITION), J = base.read(part.attributes.JOINTS_0), W = base.read(part.attributes.WEIGHTS_0), bind = base.read(g.skins[0].inverseBindMatrices);
const hooves = LEGS.map(l => { const b = at(l[3]), M = bind.subarray(b * 16, b * 16 + 16), list = []; for (let i = 0; i < P.length / 3; i++) { let w = 0; for (let k = 0; k < 4; k++) if (J[i * 4 + k] === b) w += W[i * 4 + k]; const [x, y, z] = P.subarray(i * 3, i * 3 + 3); if (w > 0.6) list.push([0, 1, 2].map(k => M[k] * x + M[4 + k] * y + M[8 + k] * z + M[12 + k])); } if (!list.length) throw Error('toynak yok ' + l[3]); return list; });
const sole = (leg, t, r) => Math.min(...hooves[leg].map(v => t[1] + turn(r, v)[1]));

// Kalça - diz - bilek: bilek hedefe gelsin, diz aynı yana (toward verilirse o yana) büküle
function bend(hip, knee, ankle, target, toward) {
  const a = len(sub(knee, hip)), b = len(sub(ankle, knee)), old = unit(sub(ankle, hip)), way = unit(sub(target, hip));
  let pole = toward ? unit(sub(toward, mul(way, dot(toward, way)))) : unit(turn(between(old, way), sub(sub(knee, hip), mul(old, dot(sub(knee, hip), old)))));
  const d = Math.min((a + b) * 0.9995, Math.max(Math.abs(a - b) * 1.001, len(sub(target, hip)))), x = (a * a + d * d - b * b) / (2 * d), k = add(add(hip, mul(way, x)), mul(pole, Math.sqrt(Math.max(0, a * a - x * x)))), e = add(hip, mul(way, d));
  const swing = between(old, way), first = turn(swing, sub(knee, hip)), upper = qmul(between(unit(first), unit(sub(k, hip))), swing), second = turn(swing, sub(ankle, knee));
  return {upper, lower: qmul(between(unit(second), unit(sub(e, k))), swing), miss: len(sub(e, target))};
}

const report = [], clips = [], chest = at('chest');
for (const {name, file, still, duty, reach, lift, fold, tail, sway = SWAY, stretch, glide: slide = GLIDE, tip: roll = 0.4} of CLIPS) {
  const src = open(DIR + file), anim = src.g.animations[0], track = {};
  let length = 0;
  for (const c of anim.channels) { const s = anim.samplers[c.sampler], i = names.indexOf(src.g.nodes[c.target.node].name); if (i < 0 || c.target.path === 'scale') continue; const time = src.read(s.input); length = Math.max(length, time.at(-1)); (track[i] ??= {})[c.target.path] = {time, value: src.read(s.output)}; }
  const pick = (tr, t, n) => { let k = 0; while (k < tr.time.length - 2 && tr.time[k + 1] <= t) k++; const last = tr.time.length === 1, u = last ? 0 : Math.min(1, Math.max(0, (t - tr.time[k]) / (tr.time[k + 1] - tr.time[k]))), A = [...tr.value.slice(k * n, k * n + n)], B = last ? A : [...tr.value.slice(k * n + n, k * n + 2 * n)]; return n === 4 ? slerp(A, B, u) : A.map((v, i) => v + (B[i] - v) * u); };
  const N = Math.round(length * FPS), step = length / N;
  const source = Array.from({length: N}, (_, f) => ({t: joints.map((_, i) => i === chest ? pick(track[i].translation, f * step, 3) : restT[i]), r: joints.map((_, i) => track[i]?.rotation ? pick(track[i].rotation, f * step, 4) : restR[i])}));
  // Döngünün ek yeri: hazır hareketin sonu başına tam denk gelmiyor; fark bütün adıma yayılır
  joints.forEach((_, i) => {
    if (track[i]?.rotation) { const gap = qmul(inv(pick(track[i].rotation, length, 4)), source[0].r[i]); source.forEach((p, f) => { p.r[i] = norm(qmul(p.r[i], slerp([0, 0, 0, 1], gap, f / N))); }); }
    if (i === chest) { const gap = sub(source[0].t[i], pick(track[i].translation, length, 3)); source.forEach((p, f) => { p.t[i] = add(p.t[i], mul(gap, f / N)); }); }
  });
  // Gövde: ortalama eğimi dinlenmedeki kadar (düz), ortalama yeri dinlenmedeki yer; salınımı kalır
  const tilt = p => { const v = turn(p.r[chest], [0, 0, 1]); return Math.atan2(-v[1], v[2]); }, pitch = source.reduce((s, p) => s + tilt(p), 0) / N;
  const mean = source.reduce((s, p) => add(s, mul(p.t[chest], 1 / N)), [0, 0, 0]);
  for (const p of source) { p.r[chest] = qmul(axis([1, 0, 0], -pitch - (tilt(p) - pitch) * (1 - sway)), p.r[chest]); p.t[chest] = add(restT[chest], sub(p.t[chest], mean)); for (const [b, k] of NECK) if (pitch < 0) p.r[at(b)] = qmul(axis([1, 0, 0], pitch * k), p.r[at(b)]); }
  if (NOD[name]) {
    const [root, neck, face] = NOD[name], b = at('head'), whole = source.map(p => forward(p)), way = q => { const v = turn(q, [0, 0, 1]); return Math.atan2(-v[1], Math.hypot(v[0], v[2])); };
    const middle = norm(whole.reduce((s, G) => { const q = G[b].r, d = q.reduce((t, v, k) => t + v * s[k], 0); return s.map((v, k) => v + (d < 0 ? -q[k] : q[k])); }, [0, 0, 0, 0])), dips = whole.map(G => way(G[b].r)), level = dips.reduce((s, v) => s + v, 0) / N;
    source.forEach((p, f) => {
      const dip = dips[f] - level; p.r[b] = norm(qmul(inv(whole[f][parent[b]].r), slerp(middle, whole[f][b].r, root)));
      for (const [bone, k] of [['head_04', neck], ['head_15', neck], ['head_24', -face]]) p.r[at(bone)] = qmul(p.r[at(bone)], axis([1, 0, 0], dip * k));
    });
  }
  if (stretch) for (const p of source) ['head_04', 'head_15', 'head_24'].forEach((bone, k) => { p.r[at(bone)] = qmul(p.r[at(bone)], axis([1, 0, 0], stretch[k])); });
  // Kuyruk: Meshy'ninki bu atınkine uymuyor; kalkışı ve sallanması burada (ucu kökünden sonra gelir)
  source.forEach((p, f) => { const a = f / N * 2 * Math.PI; p.r[at('tail1')] = restR[at('tail1')]; for (const [b, late] of [['tail2', 0], ['tail4', 1.1]]) p.r[at(b)] = qmul(inv(rest[parent[at(b)]].r), qmul(qmul(axis([1, 0, 0], tail[0] * (late ? 0.35 : 0.65) + tail[1] * Math.sin(a - late)), axis([0, 0, 1], tail[1] * 0.7 * Math.sin(a - late - 0.8))), rest[at(b)].r)); });
  // Basışın ortası: toynağın en öndeki ve en arkadaki anlarının arası
  const first = source.map(forward), T = length;
  const plans = LEGS.map((l, k) => {
    if (still) return {still: first.reduce((s, x) => add(s, mul(x[at(l[3])].t, 1 / N)), [0, 0, 0])};
    const z = first.map(x => x[at(l[3])].t[2]), soft = z.map((_, i) => [-2, -1, 0, 1, 2].reduce((s, d) => s + z[wrap(i + d, N)], 0) / 5), front = soft.indexOf(Math.max(...soft)), back = soft.indexOf(Math.min(...soft));
    return {middle: wrap(front + wrap(back - front, N) / 2, N) / N, x: first.reduce((s, y) => s + y[at(l[3])].t[0], 0) / N};
  });
  const speed = still ? 0 : reach / (duty * T);
  const goalAt = (k, f) => { // toynağın yeri: [z, zeminden yükseklik, ne kadar basıyor, kalkıyor mu]
    const p = plans[k], phase = wrap(f / N - p.middle + duty / 2, 1), c = MIDDLE[k >> 1], zf = c + reach / 2, zb = c - reach / 2;
    if (phase < duty) { const u = phase / duty; return {z: zf - reach * u, y: 0, fold: 0, planted: 1, heel: smooth(0.7, 1, u)}; }
    const s = (phase - duty) / (1 - duty), v = -speed * (1 - duty) * T * 0.4, s2 = s * s, s3 = s2 * s; // havada: Hermite eğrisi, iki ucunda yerdeki hızına bağlanır
    return {z: (2 * s3 - 3 * s2 + 1) * zb + (s3 - 2 * s2 + s) * v + (3 * s2 - 2 * s3) * zf + (s3 - s2) * v, y: lift[k >> 1] * Math.sin(Math.PI * s ** 0.8) ** 1.3, fold: fold[k >> 1] * Math.sin(Math.PI * s ** 0.8) ** 2, planted: smooth(0.75, 1, s), heel: 1 - smooth(0.75, 1, s)};
  };
  // Arka ayağın hedefi: [toynağın dönüşü, yeri, toynaktan topuğa]
  const most = k => LEGS[k].slice(1, 3).reduce((s, b) => s + len(restT[at(b)]), 0) * 0.985;
  const rear = (k, Q, q) => {
    const [ankle, toe] = LEGS[k].slice(2).map(at), back = axis([1, 0, 0], q.fold), flat = qmul(back, slerp(Q[toe].r, rest[toe].r, 1 - q.heel * 0.8)), spot = still ? plans[k].still : [plans[k].x, 0, q.z];
    return {back, flat, goal: [spot[0], floor + q.y - sole(k, [0, 0, 0], flat), spot[2]], shank: turn(back, sub(Q[ankle].t, Q[toe].t))};
  };
  const flatFoot = {planted: 1, heel: 0, y: 0, fold: 0};
  // Yetişemiyorsa topukla toynağın arası yetişecek kadar yatar (gerçek atta da iter gibi): her karede gereken en küçük pay, kısaltan yöne; sonra komşu karelere
  // yayılıp yumuşatılır (kare kare aranınca yönü değişiyor, bulunamayınca toynak bir an havaya sıçrıyordu)
  const yaws = (k, whole) => {
    const need = whole.map((Q, f) => {
      const {goal, shank} = rear(k, Q, still ? flatFoot : goalAt(k, f)), hip = Q[at(LEGS[k][0])].t, far = a => len(sub(add(goal, turn(axis([1, 0, 0], a), shank)), hip)), way = far(0.01) < far(-0.01) ? 1 : -1;
      let a = 0; while (far(a * way) > most(k) && a < 1.5 && far((a + 0.005) * way) < far(a * way)) a += 0.005; return a * way;
    });
    const wide = sign => need.map((_, f) => Math.max(...[-3, -2, -1, 0, 1, 2, 3].map(d => Math.max(0, sign * need[wrap(f + d, N)])))), soft = list => list.map((_, f) => [-3, -2, -1, 0, 1, 2, 3].reduce((s, d) => s + list[wrap(f + d, N)], 0) / 7), up = soft(wide(1)), down = soft(wide(-1));
    return need.map((_, f) => up[f] - down[f]);
  };
  const solve = drop => {
    const lowered = source.map(p => { const pose = {t: [...p.t], r: [...p.r]}; pose.t[chest] = add(p.t[chest], [0, -drop, 0]); return pose; }), whole = lowered.map(forward), gives = LEGS.map((_, k) => k < 2 ? null : yaws(k, whole));
    let miss = 0; const poses = lowered.map((pose, f) => {
      const Q = whole[f];
      LEGS.forEach((l, k) => {
        const [hip, knee, ankle, toe] = l.map(at), q = still ? flatFoot : goalAt(k, f);
        if (k < 2) { // ön bacak: üst kemik az döner, dirsek - bilek - toynak IK ile; havadaki toynak katlanan ayağı izler
          const over = Q[parent[hip]], x = still ? plans[k].still[0] : plans[k].x, z = still ? plans[k].still[2] : q.z, up = qmul(over.r, restR[hip]), elbow0 = add(over.t, turn(over.r, restT[hip])), way = add(elbow0, turn(up, restT[knee]));
          const arm = qmul(axis([1, 0, 0], -Math.max(-ARM[1], Math.min(ARM[1], ARM[0] * Math.atan2(z - way[2], way[1] - floor)))), up), fore = qmul(arm, restR[knee]), free = add(elbow0, turn(arm, restT[knee])), short = len(sub([x, floor + q.y - sole(k, [0, 0, 0], rest[toe].r), z], free)) - (len(restT[ankle]) + len(restT[toe])) * 0.99, glide = [0, -Math.max(0, Math.min(slide / SCALE, short * 1.1)), 0], elbow = add(free, glide), wrist = add(elbow, turn(fore, restT[ankle])), shin = qmul(fore, restR[ankle]), end = add(wrist, turn(shin, restT[toe]));
          const air = still ? 0 : (q.y / lift[0]) ** 0.6, tip = axis([1, 0, 0], roll * q.heel * (1 - air)); let flat = qmul(tip, rest[toe].r), r, cannon;
          for (let round = 0; round < 3; round++) { r = bend(elbow, wrist, end, [x, floor + q.y - sole(k, [0, 0, 0], flat), z], [0, 0, 1]); cannon = qmul(r.lower, shin); flat = qmul(tip, slerp(rest[toe].r, qmul(axis([1, 0, 0], 0.35), qmul(qmul(cannon, inv(rest[ankle].r)), rest[toe].r)), air)); }
          if (q.planted > 0.99) miss = Math.max(miss, r.miss); const lower = qmul(r.upper, fore);
          pose.t[hip] = add(restT[hip], turn(inv(over.r), glide)); pose.r[hip] = norm(qmul(inv(over.r), arm)); pose.r[knee] = norm(qmul(inv(arm), lower)); pose.r[ankle] = norm(qmul(inv(lower), cannon)); pose.r[toe] = norm(qmul(inv(cannon), flat)); return;
        }
        const {back, flat, goal, shank: shank0} = rear(k, Q, q);
        const yaw = axis([1, 0, 0], gives[k][f]), r = bend(Q[hip].t, Q[knee].t, Q[ankle].t, add(goal, turn(yaw, shank0))); if (q.planted > 0.99) miss = Math.max(miss, r.miss);
        const upper = qmul(r.upper, Q[hip].r), lower = qmul(r.lower, Q[knee].r), shank = qmul(yaw, qmul(back, Q[ankle].r));
        pose.r[hip] = norm(qmul(inv(Q[parent[hip]].r), upper)); pose.r[knee] = norm(qmul(inv(upper), lower)); pose.r[ankle] = norm(qmul(inv(lower), shank)); pose.r[toe] = norm(qmul(inv(shank), flat));
      });
      return pose;
    });
    return {poses, miss};
  };
  let drop = 0, best = solve(0); while (best.miss > 0.002 && drop < 0.07) { drop += 0.0025; best = solve(drop); } // bacak yetişene kadar gövde alçalır
  best.poses.push(best.poses[0]);
  clips.push({name, length, step, poses: best.poses});
  const off = still ? 0 : Math.max(...best.poses.slice(0, N).flatMap((pose, f) => { const G = forward(pose); return LEGS.map((l, k) => { const toe = G[at(l[3])], q = goalAt(k, f); return Math.hypot(toe.t[2] - q.z, sole(k, toe.t, toe.r) - floor - q.y); }); }));
  report.push(`${name.padEnd(8)} ${length.toFixed(3)} sn  doğal hız ${(speed * SCALE).toFixed(2)} m/sn  gövde ${(-pitch * 57.3).toFixed(1)}° düzeldi, ${(drop * SCALE * 100).toFixed(1)} cm alçaldı  bacak yetişmedi ${(best.miss * SCALE * 100).toFixed(1)} cm, yolundan en çok ${(off * SCALE * 100).toFixed(1)} cm ayrıldı  basış sırası ${still ? '-' : plans.map(p => p.middle.toFixed(2)).join(' ')}`);
}

// --- yaz ---
const pieces = []; let size = 0; const push = bytes => { const gap = (4 - bytes.length % 4) % 4, from = size; pieces.push(bytes, Buffer.alloc(gap)); size += bytes.length + gap; return from; };
g.bufferViews.forEach((v, i) => { const bytes = base.view(i); v.byteOffset = push(bytes); v.byteLength = bytes.length; });
const accessor = (list, type, extra = {}) => { const bytes = Buffer.from(new Float32Array(list.flat()).buffer); g.bufferViews.push({buffer: 0, byteOffset: push(bytes), byteLength: bytes.length}); g.accessors.push({bufferView: g.bufferViews.length - 1, componentType: 5126, count: list.length, type, ...extra}); return g.accessors.length - 1; };
g.animations = clips.map(c => { const samplers = [], channels = [], input = accessor(c.poses.map((_, i) => i * c.step), 'SCALAR', {min: [0], max: [Math.fround(c.length)]});
  const put = (node, where, list, type) => { samplers.push({input, output: accessor(list, type), interpolation: 'LINEAR'}); channels.push({sampler: samplers.length - 1, target: {node, path: where}}); };
  joints.forEach((n, i) => { put(n, 'rotation', c.poses.map(p => p.r[i]), 'VEC4'); if (names[i] === 'chest' || names[i].startsWith('frontLeg')) put(n, 'translation', c.poses.map(p => p.t[i]), 'VEC3'); });
  return {name: c.name, samplers, channels}; });
g.buffers = [{byteLength: size}];
let json = Buffer.from(JSON.stringify(g)); json = Buffer.concat([json, Buffer.alloc((4 - json.length % 4) % 4, 32)]);
const head = Buffer.alloc(20), middle = Buffer.alloc(8);
head.writeUInt32LE(0x46546c67, 0); head.writeUInt32LE(2, 4); head.writeUInt32LE(28 + json.length + size, 8); head.writeUInt32LE(json.length, 12); head.writeUInt32LE(0x4e4f534a, 16); middle.writeUInt32LE(size, 0); middle.writeUInt32LE(0x004e4942, 4);
fs.mkdirSync(path.dirname(OUT), {recursive: true}); fs.writeFileSync(OUT, Buffer.concat([head, json, middle, ...pieces]));
console.log(report.join('\n')); console.log(OUT, ((28 + json.length + size) / 1e6).toFixed(1), 'MB', 'taban', (floor * SCALE).toFixed(3), 'm');
