// Hafıza Mahzeni'nin kitapları ve kitaplıkları: her cilt ayrı (yuvarlak sırt, kapak, üstten görünen sayfalar), gerçek ölçüde
// (3-10 cm kalın). Kaplamaları tools/textures/make_books.mjs çizer; hepsi tek atlasta (malzeme "kitap"), kitaplık "ceviz".
// UV'ler glTF düzeninde (v yukarıdan aşağı) ve elle verilir. Kitaplığın yerel eksenleri vault.mjs'deki gibi: x duvar boyunca,
// -z odaya bakar, z = 0 duvar.
import {THREE, MATS, Kit, M} from './planet_assets.mjs';

for (const [name, color, rough] of [['kitap', '#4a2c1a', .7], ['ceviz', '#3a2417', .55], ['cevizK', '#1a100a', .7]]) {
	const m = MATS.glassDark.clone();
	m.color.set(color); m.metalness = 0; m.roughness = rough; m.side = THREE.FrontSide;
	m.userData = {ts: 1, uv: 'keep'};
	MATS[name] = m;
}
const PX = 1 / 2048;
const tile = (x, y, w, h) => (u, v) => [(x + 2 + u * (w - 4)) * PX, (y + 2 + v * (h - 4)) * PX];
const SPINE = (i) => tile((i % 16) * 128, (i >> 4) * 512, 128, 512), COVER = (i) => tile(i * 512, 1024, 512, 512);
const [EDGE, LEFT, RIGHT, SCRIPT] = [0, 1, 2, 3].map((i) => tile(i * 512, 1536, 512, 512));

// Dörtgen yığını: köşe başına konum, normal, uv
class Quads {
	constructor() { this.p = []; this.n = []; this.t = []; }
	// a, b, c, d saat yönünün tersine; n: normal ya da köşe başına normaller; t: köşe başına uv
	add(a, b, c, d, n, t) {
		const v = [a, b, c, d], ns = Array.isArray(n[0]) ? n : [n, n, n, n];
		for (const i of [0, 1, 2, 0, 2, 3]) { this.p.push(...v[i]); this.n.push(...ns[i]); this.t.push(...t[i]); }
	}
	geometry() {
		const g = new THREE.BufferGeometry();
		for (const [key, list, size] of [['position', this.p, 3], ['normal', this.n, 3], ['uv', this.t, 2]]) g.setAttribute(key, new THREE.Float32BufferAttribute(list, size));
		return g;
	}
}
const SQUARE = (fn) => [fn(0, 1), fn(1, 1), fn(1, 0), fn(0, 0)]; // sol alt, sağ alt, sağ üst, sol üst

// Raftaki cilt: sırtı -z'ye bakar, tabanı y = 0, sırtın ucu z = 0; w kalınlık, h boy, d derinlik. skip: komşusunun örttüğü
// yanlar (l, r) çizilmez (rafların üçgen sayısını yarıya indiriyor)
function volume(w, h, d, look, back = COVER(look % 4), skip = '') {
	const q = new Quads(), f = SPINE(look), hw = w / 2, bulge = Math.min(w * .28, .018), N = 2;
	const arc = [...Array(N + 1)].map((_, i) => { const t = i / N * 2 - 1, a = t * 1.05; return [-t * hw, bulge * (1 - Math.cos(a) / 1) / (1 - Math.cos(1.05)), [-Math.sin(a), 0, -Math.cos(a)], i / N]; });
	for (let i = 0; i < N; i++) {
		const [x0, z0, n0, u0] = arc[i], [x1, z1, n1, u1] = arc[i + 1];
		q.add([x0, 0, z0], [x1, 0, z1], [x1, h, z1], [x0, h, z0], [n0, n1, n1, n0], [f(u0, 1), f(u1, 1), f(u1, 0), f(u0, 0)]);
	}
	if (!skip.includes('r')) q.add([hw, 0, d], [hw, h, d], [hw, h, bulge], [hw, 0, bulge], [1, 0, 0], [back(1, 1), back(1, 0), back(0, 0), back(0, 1)]);
	if (!skip.includes('l')) q.add([-hw, 0, bulge], [-hw, h, bulge], [-hw, h, d], [-hw, 0, d], [-1, 0, 0], [back(0, 1), back(0, 0), back(1, 0), back(1, 1)]);
	q.add([hw, h, bulge * .5], [hw, h, d], [-hw, h, d], [-hw, h, bulge * .5], [0, 1, 0], [EDGE(1, 0), EDGE(1, 1), EDGE(0, 1), EDGE(0, 0)]);
	return q.geometry();
}

// Ağaç parça: damar uzun kenar boyunca akar
function plank(k, r, x, y, z, w, h, d, skip = '', m = 'ceviz') {
	const q = new Quads(), hw = w / 2, hd = d / 2, su = r() * 5, sv = r() * 5, S = 1.1;
	const uv = (a, b, tall) => tall ? [b / S + su, a / S + sv] : [a / S + su, b / S + sv];
	const face = (key, o, eu, ev, lu, lv, n) => {
		if (skip.includes(key)) return;
		const p = (a, b) => [0, 1, 2].map((i) => o[i] + eu[i] * a + ev[i] * b), tall = lv > lu;
		q.add(p(0, 0), p(lu, 0), p(lu, lv), p(0, lv), n, [uv(0, 0, tall), uv(lu, 0, tall), uv(lu, lv, tall), uv(0, lv, tall)]);
	};
	face('f', [hw, 0, -hd], [-1, 0, 0], [0, 1, 0], w, h, [0, 0, -1]);
	face('b', [-hw, 0, hd], [1, 0, 0], [0, 1, 0], w, h, [0, 0, 1]);
	face('l', [-hw, 0, -hd], [0, 0, 1], [0, 1, 0], d, h, [-1, 0, 0]);
	face('r', [hw, 0, hd], [0, 0, -1], [0, 1, 0], d, h, [1, 0, 0]);
	face('t', [-hw, h, hd], [1, 0, 0], [0, 0, -1], w, d, [0, 1, 0]);
	face('u', [-hw, 0, -hd], [1, 0, 0], [0, 0, 1], w, d, [0, -1, 0]);
	k.add(q.geometry(), m, M(x, y, z));
}

const DEEP = .5; // kitaplığın derinliği (m)

// Kitaplık: kaide, iki yanda yivli ayak, arkalık, raflar, silmeli ve dişli taç. x ortası, w eni, h boyu.
// Taban zeminin altından başlar (salonun zemini kürenin eğimiyle alçalır)
export function bookcase(k, r, x, w, h) {
	k.with(M(x, 0, 0), () => {
		plank(k, r, 0, -.5, -.05, w, h + .5, .05, 'blrtu', 'cevizK'); // arkalık: kitapların gölgesinde
		for (const s of [-1, 1]) {
			plank(k, r, s * (w / 2 - .07), -.5, -DEEP / 2, .14, h + .5, DEEP, 'btu');
			for (const o of [-.035, 0, .035]) plank(k, r, s * (w / 2 - .07) + o, .5, -DEEP - .008, .018, h - .85, .016, 'btu'); // yivler
			plank(k, r, s * (w / 2 - .07), -.5, -DEEP - .015, .19, .92, .05, 'bu');
			plank(k, r, s * (w / 2 - .07), h - .3, -DEEP - .015, .19, .12, .05, 'b');
		}
		plank(k, r, 0, -.5, -DEEP / 2 - .005, w - .28, .62, DEEP, 'blru'); // kaide
		plank(k, r, 0, .12, -DEEP - .005, w - .28, .05, .05, 'blr');
		for (const [y, tall, out] of [[-.12, .12, .02], [0, .07, .07], [.07, .06, .12], [.13, .05, .17]]) plank(k, r, 0, h + y, -(DEEP + out) / 2, w + out, tall, DEEP + out, 'b'); // taç
		for (let u = -w / 2 + .1; u < w / 2; u += .14) plank(k, r, u, h - .06, -DEEP - .035, .07, .06, .04, 'btu');
		const wide = w - .28;
		let y = .17;
		for (let row = 0; ; row++) {
			const gap = row === 0 ? .62 : row < 3 ? .54 : .44 + (row % 3 === 0 ? .05 : 0); // altta büyük ciltler
			if (y + gap > h - .14) break;
			if (row) plank(k, r, 0, y - .035, -DEEP / 2 + .01, wide, .035, DEEP - .05, 'blrtu');
			if (row) plank(k, r, 0, y - .035, -DEEP / 2 + .01, wide, .035, DEEP - .05, 'fblr', 'cevizK');
			fill(k, r, y, wide, gap - .035);
			y += gap;
		}
		if (h - .12 - y > .12) plank(k, r, 0, y - .035, -DEEP / 2 + .01, wide, h - .08 - y, DEEP - .05, 'blrt'); // artan yer: alınlık
	});
}

// Bir rafı doldur: takımlar (aynı sırt, aynı boy), tekler, yatık yığınlar, devrik ciltler, boşluklar
function fill(k, r, y, wide, high) {
	const end = wide / 2, big = high > .5, front = -DEEP + .07;
	let u = -end;
	const put = (w, h, d, look, push, lean = 0, skip = '') => {
		if (u + w > end) { u = end; return false; }
		k.add(volume(w - (skip ? .0005 : .002), h, d, look, undefined, skip), 'kitap', M(u + w / 2, y, front + push, 0, 0, lean));
		u += w;
		return true;
	};
	while (u < end - .03) {
		const kind = r();
		if (kind < .42) { // takım
			const look = (r() * 32) | 0, w = (big ? .06 : .038) + r() * .03, h = high * (.68 + r() * .24), d = .24 + r() * .1, n = 3 + (r() * 7) | 0, push = r() * .03;
			for (let i = 0; i < n && put(w, h, d, look, push + r() * .006, 0, (i ? 'l' : '') + (i < n - 1 ? 'r' : '')); i++);
		} else if (kind < .85) { // tekler
			const n = 2 + (r() * 6) | 0;
			for (let i = 0; i < n && put((big ? .05 : .026) + r() * r() * .075, high * (.55 + r() * .4), .2 + r() * .13, (r() * 32) | 0, r() * .05); i++);
		} else if (kind < .92) { // yatık yığın
			const long = Math.min(high * .8, .36);
			if (u + long > end) { u = end; break; }
			let up = 0;
			for (let n = 2 + (r() * 3) | 0; n--;) {
				const w = .035 + r() * .04;
				if (up + w > high * .8) break;
				k.add(volume(w, long * (.8 + r() * .2), .26, (r() * 32) | 0), 'kitap', M(u + long / 2, y + up + w / 2, front + r() * .04, (r() - .5) * .12).multiply(M(-long / 2, 0, 0, 0, 0, -Math.PI / 2)));
				up += w;
			}
			u += long + .02;
		} else if (kind < .97) { // komşusuna yaslanmış cilt
			const h = high * .74, lean = .16 + r() * .12;
			u += Math.sin(lean) * h * .9;
			put(.04 + r() * .02, h, .25, (r() * 32) | 0, .02, lean);
		} else u += .08 + r() * .2; // eksik
	}
}

// Yerde üst üste ciltler
export function floorStack(k, r, x, z) {
	let up = -.03;
	for (let n = 3 + (r() * 7) | 0; n--;) {
		const w = .045 + r() * .05, long = .3 + r() * .12;
		k.add(volume(w, long, .25 + r() * .05, (r() * 32) | 0), 'kitap', M(x + (r() - .5) * .05, up + w / 2, z + (r() - .5) * .04, (r() - .5) * 1.1 + (r() < .3 ? Math.PI : 0)).multiply(M(-long / 2, 0, -.13, 0, 0, -Math.PI / 2)));
		up += w;
	}
}

// Raylı kütüphane merdiveni: rafa yaslı, iki kol, basamaklar, tepede demir ray
export function ladder(k, r, x, h) {
	const foot = -1.08, top = -.6, a = Math.atan2(top - foot, h), long = Math.hypot(h, top - foot);
	k.with(M(x, 0, foot, 0, a), () => {
		for (const s of [-1, 1]) plank(k, r, s * .24, -.1, 0, .045, long + .25, .07, 'u');
		for (let y = .28; y < long; y += .31) plank(k, r, 0, y, 0, .44, .03, .08, 'lr');
	});
	k.add(new THREE.CylinderGeometry(.018, .018, 2.4, 6), 'iron', M(x, h, top + .03, 0, 0, Math.PI / 2));
}

// Havada donmuş ciltler (kapalı, 4 kapak), açık kitaplar ve tek yapraklar: ortası (0, 0, 0)
export function looseModels() {
	const out = {}, W = .3, H = .42;
	for (let i = 0; i < 4; i++) {
		const k = new Kit(), t = .055 + i * .012, look = [0, 1, 15, 21][i];
		// Yatık: sırtı -x'te, ön kapağı yukarıda
		k.add(volume(t, H, W, look, COVER(i)), 'kitap', M(-W / 2, 0, -H / 2, 0, 0, 0).multiply(new THREE.Matrix4().makeBasis(new THREE.Vector3(0, 1, 0), new THREE.Vector3(0, 0, 1), new THREE.Vector3(1, 0, 0))));
		const q = new Quads(), z = -H / 2, x = W / 2 - .001; // ağız ve alt kenarda sayfalar
		q.add([x, -t / 2, z + H], [x, -t / 2, z], [x, t / 2, z], [x, t / 2, z + H], [1, 0, 0], [EDGE(0, 1), EDGE(0, .1), EDGE(1, .1), EDGE(1, 1)]);
		q.add([x, -t / 2, z + .001], [-x, -t / 2, z + .001], [-x, t / 2, z + .001], [x, t / 2, z + .001], [0, 0, -1], [EDGE(0, 1), EDGE(0, 0), EDGE(1, 0), EDGE(1, 1)]);
		k.add(q.geometry(), 'kitap');
		out[`vault_kitap_${i}`] = k.build();
	}
	const N = 6;
	for (let i = 0; i < 2; i++) { // açık: sayfalar ortadan kabarıp kenara iner; i = 1: birkaç yaprağı havada
		const k = new Kit(), q = new Quads(), cover = COVER(i * 2 + 1), lift = i ? .3 : .06;
		for (const s of [-1, 1]) {
			const f = s < 0 ? LEFT : RIGHT, pt = (t) => { const x = t * W; return [s * x, .012 + .05 * Math.sin(Math.min(1, t * 2.6) * Math.PI / 2) * (1 - t * .45) + lift * t * t * .35]; };
			for (let j = 0; j < N; j++) {
				const t0 = j / N, t1 = (j + 1) / N, [x0, y0] = pt(t0), [x1, y1] = pt(t1), n = (t) => { const [xa, ya] = pt(Math.max(0, t - .04)), [xb, yb] = pt(t + .04), l = Math.hypot(xb - xa, yb - ya); return [-(yb - ya) / l * s * s * Math.sign(xb - xa), Math.abs(xb - xa) / l, 0]; };
				const u = (t) => s < 0 ? 1 - t : t, z = H / 2 - .01;
				const [a, b, ta, tb, ya, yb] = s > 0 ? [x0, x1, t0, t1, y0, y1] : [x1, x0, t1, t0, y1, y0];
				q.add([a, ya, z], [b, yb, z], [b, yb, -z], [a, ya, -z], [n(ta), n(tb), n(tb), n(ta)], [f(u(ta), 1), f(u(tb), 1), f(u(tb), 0), f(u(ta), 0)]);
				for (const e of [-1, 1]) { // sayfa yığınının baş ve ayak kenarı
					const c = [[a, lift * ta * ta * .35, e * z], [b, lift * tb * tb * .35, e * z], [b, yb, e * z], [a, ya, e * z]];
					q.add(...(e > 0 ? c : [c[1], c[0], c[3], c[2]]), [0, 0, e], [EDGE(.1, ta), EDGE(.1, tb), EDGE(.5, tb), EDGE(.5, ta)]);
				}
			}
			const [xe, ye] = pt(1), base = lift * .35, za = H / 2 - .01;
			q.add(...(s > 0 ? [[xe, base, za], [xe, base, -za], [xe, ye, -za], [xe, ye, za]] : [[xe, base, -za], [xe, base, za], [xe, ye, za], [xe, ye, -za]]), [s, 0, 0], [EDGE(.1, .1), EDGE(.1, 1), EDGE(.5, 1), EDGE(.5, .1)]);
			// Kapak: biraz taşar, alttan ve üstten görünür
			const w = W + .012, hh = H / 2 + .006, y1 = base - .004, u = [cover(s > 0 ? 1 : 0, 1), cover(s > 0 ? 0 : 1, 1), cover(s > 0 ? 0 : 1, 0), cover(s > 0 ? 1 : 0, 0)];
			const c = [[0, -.004, hh], [s * w, y1, hh], [s * w, y1, -hh], [0, -.004, -hh]], d = c.map(([x, y, z]) => [x, y - .006, z]);
			const up = s > 0 ? c : [c[1], c[0], c[3], c[2]], down = s > 0 ? [d[1], d[0], d[3], d[2]] : d;
			q.add(...up, [0, 1, 0], u); q.add(...down, [0, -1, 0], u);
		}
		k.add(q.geometry(), 'kitap');
		out[`vault_acik_${i}`] = k.build();
	}
	const k = new Kit(), q = new Quads(); // kıvrık tek yaprak, iki yüzü de var
	const pt = (t) => [(t - .5) * .26, .045 * Math.sin(t * Math.PI * 1.3) - .02];
	for (let j = 0; j < N; j++) {
		const [x0, y0] = pt(j / N), [x1, y1] = pt((j + 1) / N), l = Math.hypot(x1 - x0, y1 - y0), n = [-(y1 - y0) / l, (x1 - x0) / l, 0], t = [SCRIPT(j / N, 1), SCRIPT((j + 1) / N, 1), SCRIPT((j + 1) / N, 0), SCRIPT(j / N, 0)], c = [[x0, y0, .18], [x1, y1, .18], [x1, y1, -.18], [x0, y0, -.18]];
		q.add(...c, n, t);
		q.add(c[1], c[0], c[3], c[2], n.map((v) => -v), [t[1], t[0], t[3], t[2]]);
	}
	k.add(q.geometry(), 'kitap');
	out.vault_yaprak = k.build();
	return out;
}
