// Hafıza Mahzeni'nin kitap ve kitaplık kaplamalarını çizer: deri sırtlar (kabartma bantlar, yaldız çizgi ve süsler, etiketler,
// aşınmış kenarlar), kapaklar, sayfa kenarı, yazılı açık sayfalar, el yazması yaprak; ayrıca cilalı koyu ceviz ağacı.
// Gerekenler: yalnızca Node. Proje kökünden: node tools/textures/make_books.mjs (~6 sn), sonra: godot --headless --path godot --import
// Çıktı: godot/textures/kitap/kitap{,_normal,_orm}.png (2048 x 2048) ve ceviz{,_normal,_orm}.png (1024 x 1024, döşenir).
// orm: kırmızı gölge (ao), yeşil pürüzlülük, mavi metal (yaldız). Atlasın yerleşimi tools/planet/books.mjs'de de var (UV'ler).
import {mkdirSync, writeFileSync, existsSync} from 'node:fs';
import {spawn} from 'node:child_process';
import {png, IMPORT} from './png.mjs';

const OUT = 'godot/textures/kitap';
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t); };
const mix = (a, b, t) => a + (b - a) * t;
const hex = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16));
function rng(seed) { let a = seed >>> 0; return () => { a = (a + 0x6d2b79f5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }
const hash = (x, y) => { let h = Math.imul(x | 0, 374761393) ^ Math.imul(y | 0, 668265263); h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296; };
function noise(x, y, wrapX = 0, wrapY = 0) { const i = Math.floor(x), j = Math.floor(y), f = x - i, g = y - j, u = f * f * (3 - 2 * f), v = g * g * (3 - 2 * g);
	const at = (a, b) => hash(wrapX ? ((a % wrapX) + wrapX) % wrapX : a, wrapY ? ((b % wrapY) + wrapY) % wrapY : b);
	return (at(i, j) * (1 - u) + at(i + 1, j) * u) * (1 - v) + (at(i, j + 1) * (1 - u) + at(i + 1, j + 1) * u) * v; }

class Sheet {
	constructor(w, h) { this.w = w; this.h = h; const n = w * h; this.col = new Float32Array(n * 3); this.high = new Float32Array(n); this.rough = new Float32Array(n); this.metal = new Float32Array(n); this.ao = new Float32Array(n).fill(1); }
	// Bir dikdörtgeni doldur: fn(x, y) → [r, g, b, yükseklik (piksel), pürüzlülük, metal, ao]
	tile(X, Y, W, H, fn) {
		for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
			const k = (Y + y) * this.w + X + x, p = fn(x, y);
			this.col[k * 3] = p[0]; this.col[k * 3 + 1] = p[1]; this.col[k * 3 + 2] = p[2];
			this.high[k] = p[3]; this.rough[k] = p[4]; this.metal[k] = p[5]; this.ao[k] = p[6] ?? 1;
		}
	}
	write(name, strength, wrap) {
		const {w, h} = this, n = w * h, rgb = Buffer.alloc(n * 3), nor = Buffer.alloc(n * 3), orm = Buffer.alloc(n * 3);
		const at = (x, y) => this.high[(wrap ? (y + h) % h : clamp(y, 0, h - 1)) * w + (wrap ? (x + w) % w : clamp(x, 0, w - 1))];
		for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
			const k = y * w + x, dx = (at(x - 1, y) - at(x + 1, y)) * strength, dy = (at(x, y + 1) - at(x, y - 1)) * strength, l = Math.hypot(dx, dy, 1);
			for (let c = 0; c < 3; c++) rgb[k * 3 + c] = clamp(this.col[k * 3 + c], 0, 255);
			nor[k * 3] = (dx / l * .5 + .5) * 255; nor[k * 3 + 1] = (dy / l * .5 + .5) * 255; nor[k * 3 + 2] = (1 / l * .5 + .5) * 255;
			orm[k * 3] = clamp(this.ao[k]) * 255; orm[k * 3 + 1] = clamp(this.rough[k]) * 255; orm[k * 3 + 2] = clamp(this.metal[k]) * 255;
		}
		for (const [file, data] of [[name, rgb], [name + '_normal', nor], [name + '_orm', orm]]) {
			writeFileSync(`${OUT}/${file}.png`, png(data, 3, w, h));
			if (!existsSync(`${OUT}/${file}.png.import`)) writeFileSync(`${OUT}/${file}.png.import`, IMPORT);
		}
	}
}

const GOLD = [196, 150, 72];
// Deri: ince taneli, lekeli; x, y piksel. → [renk çarpanı, yükseklik, aşınma lekesi 0..1]
function leather(x, y, s) {
	const grain = noise(x * .45 + s, y * .45) * .6 + noise(x * .95, y * .95 + s) * .4, blotch = noise(x * .02 + s * 3, y * .02), mid = noise(x * .08 + y * .034 + s, y * .08 - x * .034 + s) * .6 + noise(x * .19 - y * .08, y * .19 + x * .08 + s) * .4;
	return [.72 + .32 * blotch + .16 * mid + .1 * (grain - .5), grain * .55, smooth(.55, .9, mid * .5 + blotch * .5 + grain * .12)];
}
const line = (d, w) => smooth(w + .8, w - .4, Math.abs(d)); // d = 0 çevresinde yarı eni w olan çizgi
// Süs: dört yapraklı çiçek, x, y ortadan piksel, r boyu
function flower(x, y, r) {
	const d = Math.hypot(x, y) / r, a = Math.atan2(y, x), petal = .45 + .5 * Math.abs(Math.cos(a * 2));
	return Math.max(smooth(.06, 0, Math.abs(d - petal)), smooth(.2, .12, d), smooth(.06, 0, Math.abs(Math.abs(x / r) + Math.abs(y / r) - 1.25)) * .8);
}
// Harfe benzeyen çizikler (okunmaz): satırda hücre hücre dikey / yatay darbe
function glyph(x, y, cw, ch, s) {
	const i = Math.floor(x / cw), j = Math.floor(y / ch), u = x / cw - i, v = y / ch - j, h = hash(i + s * 91, j + s * 17), g = hash(i * 7 + s, j * 13 + s);
	if (u > .84 || v < .1 || v > .9 || h < .1) return 0;
	return Math.max(smooth(.14, .06, Math.abs(u - .2)), h > .4 ? smooth(.14, .06, Math.abs(u - .66)) : 0, smooth(.12, .05, Math.abs(v - (g > .5 ? .18 : .5))) * (u < .72 ? 1 : 0), g > .7 ? smooth(.12, .05, Math.abs(v - .82)) * (u < .72 ? 1 : 0) : 0);
}

const SPINES = ['#4a2a18', '#3a1512', '#241811', '#5b3a20', '#6b5434', '#23261e', '#3f2415', '#43201a', '#6a5738', '#2a1c14', '#232628', '#55371f', '#33201a', '#4e1f17', '#665131', '#2c2a1c',
	'#46301d', '#22130e', '#4c281c', '#38301f', '#1a1f1c', '#5f4629', '#3d1a14', '#50351f', '#6f5f42', '#2b1613', '#432818', '#2c3130', '#4a2519', '#573c23', '#312016', '#1f1512'];
function spine(i) {
	const W = 128, H = 512, r = rng(400 + i), base = hex(SPINES[i]), vellum = i === 8 || i === 14 || i === 24, bands = vellum ? 0 : [4, 5, 5, 3, 6, 0][(r() * 6) | 0];
	const rich = r(), seed = i * 37 + 5, label = ['#451a14', '#1c1a16', '#242a1e', '#33220f'][(r() * 4) | 0], tag = hex(label), split = [];
	for (let b = 1; b <= bands; b++) split.push(Math.round(H * (.06 + .88 * b / (bands + 1))));
	const edges = [Math.round(H * .025), ...split, Math.round(H * .975)], spot = bands ? 1 : -1; // etiket ikinci bölmede; bantsızda üstte
	return (x, y) => {
		const u = x / (W - 1) * 2 - 1, [tone, grain, rub] = leather(x + i * 200, y, seed);
		let high = grain, gold = 0, dark = 1, tagged = 0;
		for (const s of split) {
			const d = y - s;
			high += 5 * smooth(9, 4, Math.abs(d));
			dark *= 1 - .4 * smooth(6, 0, Math.abs(Math.abs(d) - 11)); // bandın dibindeki kir
			if (rich > .25) gold = Math.max(gold, line(Math.abs(d) - 15, .8), rich > .6 ? line(Math.abs(d) - 19, .5) : 0);
			if (rich > .75) gold = Math.max(gold, line(d, 1.2) * (Math.sin(x * .9) > 0 ? 1 : 0));
		}
		for (const e of [10, H - 11]) gold = Math.max(gold, line(y - e, 1), rich > .4 ? line(y - e + (e < 99 ? -5 : 5), .6) : 0);
		for (let c = 0; c + 1 < edges.length; c++) {
			const top = edges[c], low = edges[c + 1], mid = (top + low) / 2;
			if (y < top || y > low) continue;
			if (c === spot || (spot < 0 && y > H * .1 && y < H * .3)) {
				const a = spot < 0 ? H * .1 : top + 18, b = spot < 0 ? H * .3 : low - 18;
				if (y > a && y < b && Math.abs(u) < .86) {
					tagged = 1; high += .8;
					gold = Math.max(gold, line(y - a - 4, .8), line(y - b + 4, .8));
					const rows = 3, ch = (b - a - 18) / rows, ty = y - a - 9, q = Math.floor(ty / ch), wide = [.62, .42, .55][((q % 3) + 3) % 3];
					if (ty > 0 && q < rows && Math.abs(u) < wide) gold = Math.max(gold, glyph(x - 8, ty, 9.5, ch, i * 11 + q));
				}
			} else if (rich > .5 && low - top > 46) gold = Math.max(gold, flower(x - W / 2, y - mid, Math.min(20, (low - top) * .24)));
			if (rich > .8 && c !== spot) for (const s of [-1, 1]) gold = Math.max(gold, flower(x - W / 2 + s * 44, y - top - 26, 7), flower(x - W / 2 + s * 44, y - low + 26, 7));
		}
		const hinge = smooth(.8, 1, Math.abs(u)), tip = smooth(14, 0, y) + smooth(H - 15, H, y), crack = smooth(.045, 0, Math.abs(noise(x * .07 + seed, y * .012) - .5)) * (.3 + hinge);
		const worn = clamp(tip * .75 + rub * .4 + crack * .5 + smooth(3, 5.4, high) * .4) * (vellum ? .3 : 1);
		gold *= smooth(.75, .35, noise(x * .16 + seed, y * .16) * .75 + worn * .6) * (vellum ? .25 : 1);
		if (vellum) { // parşömen cilt: yaldız yerine mürekkeple yazılmış ad
			const ink = y > 175 && y < 420 && Math.abs(u) < .4 ? glyph(y - 175, x - 38, 11, 26, i) * .75 : 0;
			dark *= 1 - ink;
		}
		const skin = tagged ? tag : base, light = tone * dark * (1 - hinge * .4) * 1.05, raw = [150, 108, 70], out = [];
		for (let c = 0; c < 3; c++) out.push(mix(mix(skin[c] * light, raw[c] * tone * .8, worn * .55), GOLD[c] * (.75 + .4 * grain), gold));
		return [...out, high + gold * .5 - crack * 1.6, mix(mix(.56, .78, worn), .34, gold), gold * .85, dark * (1 - hinge * .3)];
	};
}
function cover(i) {
	const S = 512, base = hex(['#46281a', '#3b1614', '#26241c', '#5f4327'][i]), seed = 900 + i * 71;
	return (x, y) => {
		const [tone, grain, rub] = leather(x, y, seed), e = Math.min(x, y, S - 1 - x, S - 1 - y), cx = x - S / 2, cy = y - S / 2;
		let gold = Math.max(line(e - 26, 1.6), line(e - 34, .8), line(e - 78, 1.2));
		if (e > 38 && e < 74) { const t = Math.min(x, S - 1 - x) === e ? y : x; gold = Math.max(gold, flower(((t % 36) + 36) % 36 - 18, e - 56, 12) * .9); } // kenar bordürü
		for (const s of [-1, 1]) for (const q of [-1, 1]) gold = Math.max(gold, flower(cx - s * 142, cy - q * 142, 26));
		const d = Math.abs(cx) / 92 + Math.abs(cy) / 124;
		gold = Math.max(gold, line((d - 1) * 80, 1.8), line((d - .86) * 80, .8), flower(cx, cy, 46), flower(cx, cy, 20));
		const worn = clamp(smooth(16, 0, e) * .8 + rub * .45);
		gold *= smooth(.72, .3, noise(x * .08 + seed, y * .08) * .8 + worn * .5);
		const out = [];
		for (let c = 0; c < 3; c++) out.push(mix(mix(base[c] * tone, [146, 104, 68][c] * tone * .8, worn * .55), GOLD[c] * (.75 + .4 * grain), gold));
		return [...out, grain + smooth(10, 26, e) * 1.5 - gold * .9, mix(mix(.55, .78, worn), .34, gold), gold * .85, 1];
	};
}
const paper = (x, y, s) => { // eskimiş kâğıt: lif, sarı lekeler, tilki lekeleri
	const f = noise(x * .3 + s, y * .3), big = noise(x * .012 + s, y * .012 + s), fox = smooth(.66, .86, noise(x * .045 + y * .02 + s * 3, y * .045 - x * .02) * .7 + noise(x * .13 - y * .06, y * .13 + x * .06 + s) * .3), t = .86 + .12 * big + .05 * (f - .5);
	return [mix(196, 142, fox * .5) * t, mix(174, 104, fox * .5) * t, mix(130, 62, fox * .5) * t, f * .3];
};
function edge(x, y) { // kitabın üstü: x kalınlık, y sırttan (0) ağza (511); kenarları cilt
	const S = 512, side = Math.min(x, S - 1 - x), leaf = noise(x * .55, y * .006 + 3) * .6 + noise(x * .2 + 40, y * .004) * .4, [tone, grain] = leather(x, y, 77);
	if (side < 26) return [58 * tone, 38 * tone, 25 * tone, 7 + grain, .65, 0, 1];
	if (y < 30) { const s = Math.sin(x * .32) > 0; return [...(s ? [120, 40, 32] : [168, 148, 108]), 5, .8, 0, .7]; } // şiraze
	const shade = (.42 + .7 * leaf) * mix(.45, 1, smooth(26, 60, side)) * mix(.6, 1, smooth(30, 80, y)), dust = noise(x * .02, y * .02) * .2;
	return [178 * (shade - dust), 156 * (shade - dust), 116 * (shade - dust), leaf * 3, .95, 0, clamp(shade + .2)];
}
function page(kind) { // 0: iki sütun yazı, 1: rün çemberi çizimi, 2: el yazması yaprak
	return (x, y) => {
		const S = 512, p = paper(x, y, 300 + kind * 50), inner = kind === 0 ? S - 1 - x : x;
		let ink = 0, red = 0;
		if (kind < 2) { const g = smooth(0, 90, inner); for (let c = 0; c < 3; c++) p[c] *= mix(.4, 1, g); }
		const wave = kind === 2 ? Math.sin(x * .02 + 1) * 3 : 0, m = kind === 2 ? 48 : 56;
		const text = (x0, x1, y0, y1, cw, ch, s) => { if (x < x0 || x >= x1 || y < y0 || y >= y1) return 0; const j = Math.floor((y - y0) / ch), i = Math.floor((x - x0) / cw);
			if ((y - y0) / ch - j > .66 || hash(i * 3 + s, j * 5) < .16 || (hash(j, s) < .2 && (x - x0) / (x1 - x0) > .6)) return 0; return glyph(x - x0, (y - y0 - j * ch) / .66, cw, ch, s + j * 3); };
		if (kind === 0) {
			ink = Math.max(text(m, 238, 150, 466, 5.5, 12, 1), text(262, 446, 60, 466, 5.5, 12, 2), text(152, 238, 60, 146, 5.5, 12, 5));
			if (x > 60 && x < 142 && y > 58 && y < 140) { const a = x - 101, b = y - 99; red = Math.max(line(Math.max(Math.abs(a), Math.abs(b)) - 38, 1.5), line(Math.hypot(a, b) - 24, 4) * (a > 8 && Math.abs(b) < 9 ? 0 : 1), flower(a, b, 11)); }
		} else if (kind === 1) {
			const a = x - 262, b = y - 200, d = Math.hypot(a, b), t = Math.atan2(b, a);
			ink = Math.max(line(d - 132, 1.4), line(d - 112, .8), line(d - 60, 1), d > 114 && d < 130 ? glyph((t + Math.PI) * 122, d - 114, 9, 16, 8) : 0);
			for (let q = 0; q < 6; q++) { const n = q * Math.PI / 3 + .26; ink = Math.max(ink, d < 112 ? line(a * Math.cos(n) + b * Math.sin(n) - 56, .9) : 0); }
			red = Math.max(line(d - 20, 1.4), d < 14 ? flower(a, b, 12) : 0);
			ink = Math.max(ink, text(120, 410, 372, 466, 5.5, 12, 9));
		} else ink = text(m, 460, 60 + wave, 440, 7, 19, 12) * .85;
		const [r, g, b, f] = p, i = ink * .8, q = red * .8;
		return [mix(mix(r, 46, i), 128, q), mix(mix(g, 32, i), 34, q), mix(mix(b, 22, i), 24, q), f, .93, 0, 1];
	};
}
function walnut(x, y) { // damar x boyunca; iki yönde döşenir
	const S = 1024, w = noise(x / 128, y / 64, 8, 16) * 2 + noise(x / 64, y / 32, 16, 32) * .8, v = y / S;
	const ring = .5 + .5 * Math.sin((v * 9 + w * .55) * Math.PI * 2), fibre = noise(x / 32, y / 2, 32, 512), pore = smooth(.72, .9, noise(x / 16, y / 2 + 7, 64, 512)) * .8, big = noise(x / 256, y / 256, 4, 4);
	const t = (.5 + .34 * ring + .22 * fibre) * (.8 + .35 * big) * (1 - pore * .45);
	return [92 * t, 58 * t, 37 * t, ring * .5 + fibre * .5 - pore * 1.2, .42 + .22 * fibre + pore * .2 + (1 - big) * .1, 0, 1 - pore * .3];
}

mkdirSync(OUT, {recursive: true});
const only = process.argv[2];
if (!only) for (const part of ['kitap', 'ceviz']) spawn(process.execPath, [process.argv[1], part], {stdio: 'inherit'});
if (only === 'ceviz') { const s = new Sheet(1024, 1024); s.tile(0, 0, 1024, 1024, walnut); s.write('ceviz', .9, true); }
if (only === 'kitap') {
	const s = new Sheet(2048, 2048);
	for (let i = 0; i < 32; i++) s.tile((i % 16) * 128, (i >> 4) * 512, 128, 512, spine(i));
	for (let i = 0; i < 4; i++) s.tile(i * 512, 1024, 512, 512, cover(i));
	[edge, page(0), page(1), page(2)].forEach((fn, i) => s.tile(i * 512, 1536, 512, 512, fn));
	s.write('kitap', .55, false);
}
