// Lorelai (Saklanan Anne'nin kızı): Meshy'nin yaptığı köylü kadın insan renginde geldi; burada altına çevrilir. Yalnızca mavi kuşağı
// (annesinin tanıyacağı şey) altına dönmez. Çalıştırma (proje kökünden, ~3 sn; ffmpeg ister):
//   node tools/planet/lorelai.mjs   → godot/assets/enemies/lorelai.glb, sonra godot --headless --path godot --import
import fs from 'fs';
import os from 'os';
import path from 'path';
import {execFileSync} from 'child_process';

const IN = 'public/models/Characters/Enemy/lorelai.glb', OUT = 'godot/assets/enemies/lorelai.glb', N = 2048;
const GOLD = [[0, [40, 27, 12]], [0.22, [98, 70, 32]], [0.5, [172, 134, 72]], [0.78, [226, 190, 116]], [1, [252, 234, 184]]]; // koyudan açığa altın
const BLUE = [1.12, 1.36, 1.6]; // kuşak dokuda nötr gri (altının yanında mavi görünüyor): soluk maviye boyanır
const EYES = {x: 0.0198, y: 0.3895, w: 0.0125, h: 0.0062, middle: -0.0028}; // modelin 0.95 boyuna göre; gözler ışıyan boş altın

const smooth = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); };
const run = (bytes, before, after, ext) => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'lorelai-')), from = path.join(dir, 'a'), to = path.join(dir, 'b.' + ext); fs.writeFileSync(from, bytes);
  execFileSync('ffmpeg', ['-nostdin', '-v', 'error', ...before, '-i', from, ...after, to], {timeout: 30000}); const out = fs.readFileSync(to); fs.rmSync(dir, {recursive: true}); return out;
};
const decode = bytes => run(bytes, [], ['-vf', `scale=${N}:${N}`, '-f', 'rawvideo', '-pix_fmt', 'rgb24'], 'raw');
const jpeg = raw => run(raw, ['-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', `${N}x${N}`], ['-q:v', '2', '-pix_fmt', 'yuvj444p'], 'jpg');

const file = fs.readFileSync(IN), n = file.readUInt32LE(12), g = JSON.parse(file.subarray(20, 20 + n)), bin = file.subarray(28 + n);
const view = i => { const v = g.bufferViews[i]; return bin.subarray(v.byteOffset ?? 0, (v.byteOffset ?? 0) + v.byteLength); };
const read = i => { const a = g.accessors[i], v = g.bufferViews[a.bufferView], c = {SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4}[a.type], T = {5126: Float32Array, 5125: Uint32Array, 5123: Uint16Array}[a.componentType], o = bin.byteOffset + (v.byteOffset ?? 0) + (a.byteOffset ?? 0); return new T(bin.buffer.slice(o, o + a.count * c * T.BYTES_PER_ELEMENT)); };
const part = g.meshes[0].primitives[0], at = read(part.attributes.POSITION), uv = read(part.attributes.TEXCOORD_0), index = read(part.indices);
const material = g.materials[part.material], image = t => g.textures[t.index].source;
const colorAt = image(material.pbrMetallicRoughness.baseColorTexture), metalAt = image(material.pbrMetallicRoughness.metallicRoughnessTexture);
const color = decode(view(g.images[colorAt].bufferView)), metal = decode(view(g.images[metalAt].bufferView));

// Gözün dokudaki yeri: yüzün önündeki üçgenlerin 3B yerinden
let low = Infinity, high = -Infinity; for (let i = 1; i < at.length; i += 3) { low = Math.min(low, at[i]); high = Math.max(high, at[i]); }
const unit = (high - low) / 0.950684, eye = new Float32Array(N * N);
for (let t = 0; t < index.length; t += 3) {
  const v = [index[t], index[t + 1], index[t + 2]], p = v.map(i => [at[i * 3] / unit, (at[i * 3 + 1] - low) / unit - 0.475342, at[i * 3 + 2] / unit]);
  if (p.every(q => q[1] < EYES.y - 0.03 || q[1] > EYES.y + 0.03 || q[2] < 0.02)) continue;
  const w = v.map(i => [uv[i * 2] * N, uv[i * 2 + 1] * N]), area = (w[1][0] - w[0][0]) * (w[2][1] - w[0][1]) - (w[2][0] - w[0][0]) * (w[1][1] - w[0][1]); if (Math.abs(area) < 1e-6) continue;
  for (let y = Math.floor(Math.min(...w.map(q => q[1]))); y <= Math.max(...w.map(q => q[1])); y++) for (let x = Math.floor(Math.min(...w.map(q => q[0]))); x <= Math.max(...w.map(q => q[0])); x++) {
    const X = x + 0.5, Y = y + 0.5, b = ((X - w[0][0]) * (w[2][1] - w[0][1]) - (w[2][0] - w[0][0]) * (Y - w[0][1])) / area, c = ((w[1][0] - w[0][0]) * (Y - w[0][1]) - (X - w[0][0]) * (w[1][1] - w[0][1])) / area, a = 1 - b - c;
    if (a < -0.02 || b < -0.02 || c < -0.02 || x < 0 || y < 0 || x >= N || y >= N) continue;
    const s = [0, 1].map(k => a * p[0][k] + b * p[1][k] + c * p[2][k]), d = Math.hypot((Math.abs(s[0] - EYES.middle) - EYES.x) / EYES.w, (s[1] - EYES.y) / EYES.h);
    eye[y * N + x] = Math.max(eye[y * N + x], 1 - smooth(0.75, 1.05, d));
  }
}
if (process.env.LORELAI_BAK) fs.writeFileSync(process.env.LORELAI_BAK, run(view(g.images[colorAt].bufferView), [], ['-q:v', '3'], 'jpg'));

const gold = t => { let k = 0; while (k < GOLD.length - 2 && t > GOLD[k + 1][0]) k++; const [a, b] = [GOLD[k], GOLD[k + 1]], w = Math.min(1, Math.max(0, (t - a[0]) / (b[0] - a[0]))); return a[1].map((q, i) => q + (b[1][i] - q) * w); };
let eyes = 0, blues = 0;
for (let o = 0; o < N * N; o++) {
  const [r, gr, b] = [color[o * 3], color[o * 3 + 1], color[o * 3 + 2]], light = (0.3 * r + 0.59 * gr + 0.11 * b) / 255, top = Math.max(r, gr, b), sat = (top - Math.min(r, gr, b)) / (top || 1);
  const blue = eye[o] > 0 ? 0 : smooth(-20, -7, b - r) * smooth(0.17, 0.25, light) * (1 - smooth(0.62, 0.72, light)); // kuşak: gri; elbise, ten ve saç sarımsı
  const skin = smooth(0.52, 0.68, light), paint = gold(0.1 + 0.9 * light ** 0.85);
  const glow = eye[o] * (1 - smooth(0.32, 0.5, sat)); // göz akı ve bebeği tenden soluk: kapağın üstü boyanmaz
  if (glow > 0.5) eyes++; if (blue > 0.5) blues++;
  const old = [r, gr, b]; for (let k = 0; k < 3; k++) { let q = paint[k] + (old[k] * BLUE[k] - paint[k]) * blue; q += ([255, 226, 150][k] - q) * glow; color[o * 3 + k] = Math.round(Math.min(255, q)); }
  metal[o * 3 + 1] = Math.round((metal[o * 3 + 1] * 0.45 + 92 - 30 * skin) * (1 - blue) + 215 * blue); // pürüz: ten cilalı, kumaş yarı mat, kuşak mat
  metal[o * 3 + 2] = Math.round(222 * (1 - blue));
}
console.log('göz noktası', eyes, 'mavi nokta', blues, 'boy birimi', unit.toFixed(4));

// Dosya: iki resim yenilenir, gerisi aynen
const swap = new Map([[g.images[colorAt].bufferView, jpeg(color)], [g.images[metalAt].bufferView, jpeg(metal)]]);
g.images[colorAt].mimeType = g.images[metalAt].mimeType = 'image/jpeg'; g.images.forEach((m, i) => { m.name = i === colorAt ? 'renk' : i === metalAt ? 'metal' : 'normal'; });
const pieces = []; let length = 0;
g.bufferViews.forEach((v, i) => { const bytes = swap.get(i) ?? view(i); v.byteOffset = length; v.byteLength = bytes.length; const gap = (4 - bytes.length % 4) % 4; pieces.push(bytes, Buffer.alloc(gap)); length += bytes.length + gap; });
g.buffers = [{byteLength: length}];
let json = Buffer.from(JSON.stringify(g)); json = Buffer.concat([json, Buffer.alloc((4 - json.length % 4) % 4, 32)]);
const head = Buffer.alloc(20), middle = Buffer.alloc(8);
head.writeUInt32LE(0x46546c67, 0); head.writeUInt32LE(2, 4); head.writeUInt32LE(28 + json.length + length, 8); head.writeUInt32LE(json.length, 12); head.writeUInt32LE(0x4e4f534a, 16); middle.writeUInt32LE(length, 0); middle.writeUInt32LE(0x004e4942, 4);
fs.writeFileSync(process.env.LORELAI_OUT ?? OUT, Buffer.concat([head, json, middle, ...pieces])); console.log(OUT, ((28 + json.length + length) / 1e6).toFixed(1), 'MB');
