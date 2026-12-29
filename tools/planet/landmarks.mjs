// Katedral, saat kulesi, manastır yıkıntısı, mezarlık meleği ve meydan çeşmesi: editörünkiler düz kutulardan oluşuyordu. Burada aynı ölçü ve yerlerle (kapı, kuleler,
// ayak izi) yeniden kurulur; yerleşim ve engeller hesabı editörünkini kullanmayı sürdürür. facades.mjs'nin parçaları: pencere, kafes,
// silmeli kemer, sivri kulecik. build_buildings.mjs bu dosyayı içe aktarınca OWN dolar.
import {THREE, MATS, Kit, B, M, mulberry32, blob, limb, branch} from './planet_assets.mjs';
import {OWN, Draw, archPath, circle, sweep, plate, block, window, roseWindow, portal, pinnacle, crocket, into, look} from './facades.mjs';
import {statue, fountain, FOUNTAIN} from './statues.mjs'; // Meshy'nin taş heykelleri

const PI = Math.PI, V = (x, y, z) => new THREE.Vector3(x, y, z);
const cone = (k, m, x, y, z, r, h, n, ry = 0) => k.add(new THREE.ConeGeometry(r, h, n), m, M(x, y + h / 2, z, ry));
const drum = (k, m, x, y, z, rt, rb, h, n, ry = 0) => k.add(new THREE.CylinderGeometry(rt, rb, h, n), m, M(x, y + h / 2, z, ry));
const sides = (x, z, w, d = w) => [[x, z + d / 2, 0, w], [x + w / 2, z, PI / 2, d], [x, z - d / 2, PI, w], [x - w / 2, z, -PI / 2, d]]; // [x, z, dönüş, en]
const STONE = 'vTr1'; // söve, silme, kulecik

// Silme: duvarı dolanan taş kuşak; altı düz, üstü eğimli (su akıtır)
function course(k, m, x, y, z, w, d, h = 0.24, out = 0.14) {
	const g = new Draw(), a = (o, yy) => [[-w / 2 - o, yy, d / 2 + o], [w / 2 + o, yy, d / 2 + o], [w / 2 + o, yy, -d / 2 - o], [-w / 2 - o, yy, -d / 2 - o]];
	const rings = [a(0, 0), a(out, 0.02), a(out, h * 0.5), a(0, h)], n = [[0, 0, 1], [1, 0, 0], [0, 0, -1], [-1, 0, 0]], r = 0.32;
	for (let j = 0; j < 3; j++) for (let i = 0; i < 4; i++) {
		const [p, q] = [rings[j], rings[j + 1]], e = (i + 1) % 4, l = i % 2 ? d : w, up = [-0.9, 0, 0.7][j], s = Math.hypot(1, up), v = [0, 0.1, 0.2, 0.3];
		g.quad(p[i], p[e], q[e], q[i], [n[i][0] / s, up / s, n[i][2] / s], [0, v[j] + r], [l, v[j] + r], [l, v[j + 1] + r], [0, v[j + 1] + r]);
	}
	k.add(g.geo, m, M(x, y, z));
}

// Payanda: yukarı doğru iki kez incelir, eğimli omuzlar; tepesinde kulecik. +z dışarı
function buttress(k, W, at, h, w = 0.8, d0 = 1.15, top = 1) {
	const put = (m, g) => k.add(g, m, at), g = new Draw(), t = new Draw(), S = [[0, h * 0.4, d0, w], [h * 0.4, h * 0.78, d0 * 0.7, w * 0.88], [h * 0.78, h, d0 * 0.42, w * 0.74]];
	S.forEach(([y0, y1, d, ww], i) => {
		const x = ww / 2, next = S[i + 1]?.[2] ?? 0.05, rise = (d - next) * 1.3;
		for (const [a, b, n, l] of [[[-x, d], [x, d], [0, 0, 1], ww], [[x, d], [x, -0.1], [1, 0, 0], d], [[-x, -0.1], [-x, d], [-1, 0, 0], d]])
			g.quad([a[0], y0, a[1]], [b[0], y0, b[1]], [b[0], y1, b[1]], [a[0], y1, a[1]], n, [0, -y0], [l, -y0], [l, -y1], [0, -y1]);
		const o = 0.05, s = Math.hypot(1, 1.3);
		t.quad([-x - o, y1 - 0.06, d + o], [x + o, y1 - 0.06, d + o], [x + o, y1 + rise, next], [-x - o, y1 + rise, next], [0, 1 / s, 1.3 / s], [0, 0.28], [ww, 0.28], [ww, 0.03], [0, 0.03]);
		t.quad([-x - o, y1 - 0.2, d + o], [x + o, y1 - 0.2, d + o], [x + o, y1 - 0.06, d + o], [-x - o, y1 - 0.06, d + o], [0, 0, 1], [0, 0.25], [ww, 0.25], [ww, 0.05], [0, 0.05]);
		for (const e of [-1, 1]) t.tri([e * (x + o), y1 - 0.2, d + o], [e * (x + o), y1 + rise, next], [e * (x + o), y1 - 0.2, next], [e, 0, 0], [0, 0.3], [d, 0], [d, 0.3]);
	});
	put(W, g.geo); put(look.own, t.geo);
	if (top) k.with(at.clone().multiply(M(0, h - 0.1, d0 * 0.2)), () => pinnacle((m, q) => k.add(q, look.own), top, look.own));
}

// Delikli korkuluk: yuvarlak gözlü taş levha
function parapet(k, x, y, z, ry, w, h = 0.8) {
	const n = Math.max(1, Math.round(w / 0.62)), s = w / n, d = new Draw(), put = into(k, x, y, z, ry);
	plate(d, [[-w / 2, 0], [-w / 2, h], [w / 2, h], [w / 2, 0]], [...Array(n)].map((_, i) => circle((i + 0.5) * s - w / 2, h * 0.5, Math.min(s, h) * 0.34, 8)), 0.1, -0.02);
	block(d, -w / 2 - 0.05, w / 2 + 0.05, h, h + 0.13, -0.08, 0.16);
	d.quad([w / 2, 0, -0.02], [-w / 2, 0, -0.02], [-w / 2, h, -0.02], [w / 2, h, -0.02], [0, 0, -1], [0, h], [w, h], [w, 0], [0, 0]);
	put('trim', d.geo);
}

// Kör kemer dizisi: duvarda sığ sivri kemerler, aralarında ince sütunlar
function arcade(k, x, y, z, ry, w, h, n) {
	const s = w / n, d = new Draw(), put = into(k, x, y, z, ry);
	for (let i = 0; i < n; i++) {
		const c = (i + 0.5) * s - w / 2, p = archPath(s - 0.16, h, 1.9, 4).pts.map(([a, b]) => [a + c, b]);
		sweep(d, p, [[0, 0], [0, 0.12], [0.05, 0.16], [0.1, 0.16], [0.1, 0]], false, i * 0.13);
	}
	block(d, -w / 2 - 0.05, w / 2 + 0.05, -0.14, 0, 0, 0.22);
	put('trim', d.geo);
}

// Dik üçgen alınlık: ortasında yonca göz, kenarında tomurcuklar, tepesinde haç
function gablet(k, x, y, z, ry, w, h, depth, cross = 1, hole = true) {
	const put = into(k, x, y, z, ry), d = new Draw(), l = Math.hypot(w / 2, h), nx = h / l, ny = w / 2 / l;
	plate(d, [[-w / 2, 0], [0, h], [w / 2, 0]], hole ? [circle(0, h * 0.36, w * 0.12, 10)] : [], depth, 0);
	sweep(d, [[-w / 2, 0], [0, h], [w / 2, 0]], [[-0.02, 0], [-0.02, depth + 0.1], [0.13, depth + 0.1], [0.13, -0.05]]);
	const n = Math.max(2, Math.round(l / 0.55));
	for (const s of [-1, 1]) for (let i = 1; i < n; i++) { const t = i / n; crocket(d, [s * w / 2 * (1 - t) + s * nx * 0.12, h * t + ny * 0.12, depth * 0.6], [s * nx, ny, 0], 0.09); }
	put('trim', d.geo);
	if (cross) {
		put('trim', new THREE.BoxGeometry(0.1 * cross, 0.9 * cross, 0.1 * cross).applyMatrix4(M(0, h + 0.5 * cross, depth * 0.6)));
		put('trim', new THREE.BoxGeometry(0.5 * cross, 0.1 * cross, 0.1 * cross).applyMatrix4(M(0, h + 0.62 * cross, depth * 0.6)));
	}
}

// Nişteki taş aziz: cübbeli, başı eğik
function saint(k, x, y, z, ry, s, r) {
	k.with(M(x, y, z, ry, 0, 0, s), () => {
		const lean = (r() - 0.5) * 0.12;
		k.add(new THREE.CylinderGeometry(0.17, 0.27, 1.05, 7), STONE, M(0, 0.52, 0, r()));
		k.add(new THREE.CylinderGeometry(0.1, 0.2, 0.34, 7), STONE, M(0, 1.2, 0));
		k.add(new THREE.SphereGeometry(0.115, 7, 5), STONE, M(lean, 1.46, 0.04, 0, 0.2, 0, 1, 1.2, 1));
		for (const e of [-1, 1]) k.add(new THREE.CylinderGeometry(0.05, 0.07, 0.5, 5), STONE, M(e * 0.15, 0.98, 0.13, 0, -0.9, e * 0.55));
		if (r() < 0.6) k.add(new THREE.CylinderGeometry(0.022, 0.022, 1.7, 4), STONE, M(0.27, 0.85, 0.14, 0, 0, -0.05));
	});
}

for (const name of ['tasMelek', 'tasOluk', 'tasCesme', 'cesmeSu', 'cesmeAkar']) { MATS[name] = MATS[name.startsWith('tas') ? 'statue' : 'water'].clone(); MATS[name].map = null; MATS[name].userData = {ts: 1}; }
const beast = {}; // oluk canavarı, sadeleşmiş (yerden 15 m yukarıda)

// Oluk canavarı: duvardan çıkan taş konsolun üstünde çömelir, öne uzanır. s = 1: ~1.2 m
function spout(k, x, y, z, ry, s = 1) {
	const model = beast[s >= 1.1] ??= statue('oluk-canavari', s >= 1.1 ? 2200 : 1300);
	if (model) k.with(M(x, y, z, ry, 0, 0, s * 1.25, s * 1.25, s * 1.25), () => {
		k.add(model.clone(), 'tasOluk', M(0, 0.12, 0.3));
		const c = new Draw(); // konsol: dışarı doğru incelen iki basamak
		block(c, -0.24, 0.24, -0.42, -0.28, -0.5, 0.56); block(c, -0.19, 0.19, -0.58, -0.42, -0.5, 0.28); block(c, -0.13, 0.13, -0.74, -0.58, -0.5, 0.06);
		k.add(c.geo, STONE);
	});
	else plainSpout(k, x, y, z, ry, s);
}
// Model yoksa: duvardan uzanan boyun, ağzı açık baş, küçük kanatlar
function plainSpout(k, x, y, z, ry, s) {
	k.with(M(x, y, z, ry, 0, 0, s), () => {
		k.add(new THREE.CylinderGeometry(0.1, 0.16, 0.95, 5), STONE, M(0, 0, 0.42, 0, PI / 2 + 0.16));
		k.add(new THREE.ConeGeometry(0.15, 0.42, 5), STONE, M(0, -0.08, 1.02, 0, PI / 2 + 0.35));
		for (const e of [-1, 1]) {
			k.add(new THREE.ConeGeometry(0.045, 0.24, 4), STONE, M(e * 0.09, 0.14, 0.84, 0, -0.7, -e * 0.4));
			k.add(new THREE.ConeGeometry(0.16, 0.6, 3), STONE, M(e * 0.2, 0.18, 0.35, 0, -0.9, -e * 0.7, 1, 1, 0.3));
		}
	});
}

// Sivri külah: arduvaz, köşelerinde taş kaburga ve tomurcuklar, alt yüzlerinde küçük çatı pencereleri
function spire(k, x, y, z, r, h, o = {}) {
	const ribs = new Draw(), n = o.n ?? 7;
	cone(k, 'slate', x, y, z, r, h, 8, PI / 8);
	for (let i = 0; i < 8; i++) {
		const a = i * PI / 4 + PI / 8, sx = Math.sin(a), sz = Math.cos(a);
		limb(k, STONE, V(x + sx * r, y, z + sz * r), V(x, y + h, z), 0.075, 0.03, 4);
		for (let j = 1; j < n; j++) { const t = j / n * 0.94, q = r * (1 - t); crocket(ribs, [x + sx * (q + 0.04), y + h * t, z + sz * (q + 0.04)], [sx, 0.35, sz], 0.13 * (1.15 - t * 0.6)); }
	}
	k.add(ribs.geo, STONE);
	if (o.dormers) for (let i = 0; i < 4; i++) {
		const a = i * PI / 2, q = r * Math.cos(PI / 8) * 0.8;
		k.with(M(x + Math.sin(a) * (q - 0.3), y + h * 0.05, z + Math.cos(a) * (q - 0.3), a), () => {
			B(k, STONE, 0, 0, -0.2, 0.85, 1.5, 1.0);
			window(into(k, 0, 0.2, 0.3, 0), 0.42, 1.15, 1.9, {b: 0.07, depth: 0.1, louver: true, glass: 'glassDark', frame: 'trim', sill: false});
			gablet(k, 0, 1.45, 0.12, 0, 1.0, 1.0, 0.2, 0, false);
			for (const e of [-1, 1]) k.add(new THREE.BoxGeometry(1.12, 0.07, 1.5), 'slate', M(e * 0.25, 1.95, -0.5, 0, 0, -e * 1.107));
		});
	}
	const g = o.gold ?? 1;
	drum(k, STONE, x, y + h - 0.25, z, 0.16 * g, 0.09 * g, 0.22 * g, 6);
	B(k, 'gold', x, y + h, z, 0.1 * g, 1.6 * g, 0.1 * g); B(k, 'gold', x, y + h + 0.95 * g, z, 0.75 * g, 0.1 * g, 0.1 * g);
}

const holy = (o = {}) => ({b: 0.16, depth: 0.26, glass: 'stain', frame: 'trim', bars: 'trim', hood: true, ...o});

// ---------------------------------------------------------------- katedral (18 x 30 m, kuleler 40 m; kapısı z = 11'de, kulelerin arasında)

OWN.cathedral = (v) => {
	const k = new Kit(), r = mulberry32(977 + v), W = ['vAs2', 'vAs5'][v], win = (x, y, z, ry, w, h, o) => window(into(k, x, y, z, ry), w, h, 1.9, holy(o));
	look.own = STONE;
	const Z0 = -7, Z1 = 11, C = 2, L = 18, H = 12, AH = 6.5; // orta nef 9 m, yan nefler 3'er m
	for (const [x, z, w, d] of [[0, C, 15, L], [0, -9, 7, 4]]) { B(k, W, x, -2.5, z, w + 0.4, 3.1, d + 0.4); course(k, STONE, x, 0.6, z, w + 0.1, d + 0.1, 0.3, 0.16); }
	B(k, W, 0, 0.4, C, 9, H - 0.4, L);
	for (const s of [-1, 1]) {
		const wall = s * 4.5, out = s * 7.5, ry = s * PI / 2;
		B(k, W, s * 6, 0.4, C, 3, AH - 0.4, L);
		k.with(M(wall, AH, C, s > 0 ? 0 : PI), () => { // yan nefin tek eğimli çatısı
			const g = new Draw(), l = L / 2, a = [0, 2.3], b = [2.85, 0.15], n = Math.hypot(2.15, 2.85);
			g.quad([b[0], b[1], l], [b[0], b[1], -l], [a[0], a[1], -l], [a[0], a[1], l], [2.15 / n, 2.85 / n, 0], [0, n], [L, n], [L, 0], [0, 0]);
			k.add(g.geo, 'slate');
			for (const e of [-1, 1]) { const t = new Draw(); t.tri([0, 0, e * l], [2.85, 0, e * l], [0, 2.3, e * l], [0, 0, e], [0, 0], [2.85, 0], [0, -2.3]); k.add(t.geo, W); }
		});
		course(k, STONE, s * 6, AH - 0.32, C, 3.04, L + 0.04, 0.3, 0.16);
		for (let i = 0; i <= 6; i++) {
			const z = Z0 + i * 3;
			if (i < 6) {
				const m = z + 1.5;
				win(out, 1.75, m, ry, 1.5, 3.9);
				win(wall, 8.95, m, ry, 1.35, 2.5);
				parapet(k, out - s * 0.12, AH - 0.05, m, ry, 2.35, 0.62);
				parapet(k, wall, H + 0.02, m, ry, 3, 0.7);
				const c = new Draw(); // saçak altı taşları
				for (let j = 0; j < 6; j++) block(c, (j - 2.5) * 0.5 - 0.09, (j - 2.5) * 0.5 + 0.09, H - 0.5, H - 0.2, 0, 0.17);
				k.add(c.geo, STONE, M(wall, 0, m, ry));
			}
			if (i === 6) continue; // kulelerin yeri
			buttress(k, W, M(out - s * 0.05, 0, z, ry), AH + 1.9, 0.75, 1.0, 1.05);
			// Uçan payanda: altı yay, üstü eğik kiriş; yan nefin üstünden orta nefin duvarına
			const f = new THREE.Shape([[0, AH + 1.5], [0, AH + 0.55], ...[...Array(8)].map((_, j) => { const t = (j + 1) / 8 * PI / 2; return [3.0 * Math.sin(t), AH + 0.55 + 3.2 * (1 - Math.cos(t)) * 0.95]; }), [3.0, H - 0.75]].map(p => new THREE.Vector2(...p)));
			const g = new THREE.ExtrudeGeometry(f, {depth: 0.36, bevelEnabled: false});
			k.add(g, STONE, M(out, 0, z + s * 0.18, 0, 0, 0, -s, 1, s)); // x: dıştan içe
			if (i % 2 === 0) spout(k, wall, H - 0.1, z, ry, 0.9);
		}
		course(k, STONE, 0, H - 0.22, C, 9.04, L + 0.04, 0.26, 0.18);
	}
	// Orta nefin çatısı
	const roof = new Draw(), back = new Draw();
	for (const [half, y, rise, z0, z1] of [[4.55, H + 0.1, 7.5, Z0, Z1], [3.6, H - 1.95, 6, -11, Z0]]) { // orta nef, koro
		const l = Math.hypot(half, rise), d = z1 - z0;
		for (const s of [-1, 1]) roof.quad([s * half, y, z1], [s * half, y, z0], [0, y + rise, z0], [0, y + rise, z1], [s * rise / l, half / l, 0], [0, l], [d, l], [d, 0], [0, 0]);
	}
	back.tri([-4.5, H, Z0], [4.5, H, Z0], [0, H + 7.5, Z0], [0, 0, -1], [0, 0], [9, 0], [4.5, -7.5]); // koronun üstünde kalan alınlık
	k.add(back.geo, W); k.add(roof.geo, 'slate');
	B(k, 'iron', 0, H + 7.6, C, 0.07, 0.07, L - 0.4);
	for (let z = Z0 + 0.3; z < 10.8; z += 0.55) { B(k, 'iron', 0, H + 7.6, z, 0.035, 0.42, 0.035); cone(k, 'iron', 0, H + 8.0, z, 0.06, 0.2, 4); }
	// Batı cephesi: kapı, kemerli nişlerde azizler, gül pencere, alınlık
	k.with(M(0, 0.4, Z1), () => {
		portal(into(k, 0, 0, 0, 0), 2.2, 4.3, 1.7, 5, 0.19, 0.2, 'doorW', 'stain');
		gablet(k, 0, 4.75, 0.35, 0, 4.7, 3.1, 0.55, 0.8);
		for (const s of [-1, 1]) {
			k.with(M(s * 2.45, 0, 0.5), () => { B(k, STONE, 0, 0, 0, 0.62, 4.6, 0.95); pinnacleAt(k, 0, 4.6, 0, 1.25); });
			saint(k, s * 2.45, 1.7, 1.12, 0, 1.05, r);
			B(k, STONE, s * 2.45, 1.45, 1.05, 0.6, 0.25, 0.5);
			gablet(k, s * 2.45, 3.45, 0.95, 0, 0.75, 0.75, 0.32, 0, false);
		}
		for (let j = 0; j < 3; j++) B(k, STONE, 0, -0.4 - j * 0.2 - 0.6, 1.1 + j * 0.42, 5.4 + j * 0.5, 0.8, 2.2);
	});
	const front = into(k, 0, 0, Z1, 0);
	for (const s of [-1, 1]) for (const i of [0, 1]) saint(k, s * (2.75 + i * 0.72), 6.62, Z1 + 0.2, 0, 0.62, r);
	arcade(k, -3.1, 6.55, Z1, 0, 1.45, 1.35, 2); arcade(k, 3.1, 6.55, Z1, 0, 1.45, 1.35, 2);
	course(k, STONE, 0, 8.25, Z1 - 0.5, 7.7, 1.04, 0.24, 0.16);
	k.with(M(0, 10.85, Z1), () => roseWindow(into(k, 0, 0, 0, 0), 2.1, 'stain', 'trim', 0.34));
	const square = new Draw(); // gülü çevreleyen kare silme ve köşe gözleri
	sweep(square, [[-2.62, -2.42], [-2.62, 2.62], [2.62, 2.62], [2.62, -2.42]], [[0, 0], [0, 0.2], [0.09, 0.26], [0.18, 0.26], [0.18, 0]], true);
	k.add(square.geo, STONE, M(0, 10.85, Z1));
	for (const s of [-1, 1]) for (const e of [-1, 1]) roseWindow(into(k, s * 2.12, 10.85 + e * 2.02, Z1, 0), 0.3, 'stain', 'trim', 0.2);
	arcade(k, 0, 13.75, Z1, 0, 6.6, 1.5, 9);
	const tri = new Draw();
	tri.tri([-4.5, H, 0], [4.5, H, 0], [0, H + 7.5, 0], [0, 0, 1], [0, 0], [9, 0], [4.5, -7.5]);
	k.add(tri.geo, W, M(0, 0, Z1 + 0.01));
	k.with(M(0, 16.8, Z1), () => roseWindow(into(k, 0, 0, 0, 0), 0.62, 'stainDark', 'trim', 0.24));
	const cop = new Draw();
	sweep(cop, [[-4.6, H], [0, H + 7.6], [4.6, H]], [[-0.05, -0.3], [-0.05, 0.22], [0.2, 0.22], [0.2, -0.3]]);
	for (const s of [-1, 1]) for (let j = 5; j < 12; j++) { const t = j / 12; crocket(cop, [s * 4.6 * (1 - t) + s * 0.17, H + 7.6 * t + 0.1, 0.05], [s * 0.85, 0.5, 0], 0.15); }
	k.add(cop.geo, STONE, M(0, 0, Z1));
	B(k, 'gold', 0, H + 7.8, Z1, 0.1, 1.5, 0.1); B(k, 'gold', 0, H + 8.7, Z1, 0.7, 0.1, 0.1);

	// Kuleler
	const T = 4.2, TZ = Z1 + 1.1, TH = 24;
	for (const s of [-1, 1]) {
		const x = s * 6;
		B(k, W, x, -2.5, TZ, T + 0.4, 3.1, T + 0.4); course(k, STONE, x, 0.6, TZ, T + 0.1, T + 0.1, 0.3, 0.16);
		B(k, W, x, 0.4, TZ, T, TH - 0.4, T);
		for (const [y, o] of [[8.1, 0.17], [15.6, 0.17], [TH - 0.35, 0.24]]) course(k, STONE, x, y, TZ, T, T, 0.32, o);
		for (const a of [-1, 1]) for (const b of [-1, 1]) { // köşe payandaları: her köşede iki yüze birer
			const cx = x + a * (T / 2 - 0.32), cz = TZ + b * (T / 2 - 0.32);
			if (!(b < 0 && a * s < 0)) {
				if (b > 0) buttress(k, W, M(cx, 0, TZ + T / 2 - 0.03, 0), 19.5, 0.62, 0.42, 0);
				if (a * s > 0) buttress(k, W, M(x + a * (T / 2 - 0.03), 0, cz, a * PI / 2), 19.5, 0.62, 0.42, 0);
			}
			k.with(M(x + a * (T / 2 - 0.1), TH + 0.05, TZ + b * (T / 2 - 0.1)), () => pinnacle((m, g) => k.add(g, STONE), 1.75, STONE));
		}
		// Kulenin kapısı, ortadakinin küçüğü
		k.with(M(x, 0.4, TZ + T / 2), () => { portal(into(k, 0, 0, 0, 0), 1.3, 2.9, 1.7, 3, 0.15, 0.13, 'doorW', 'stain'); gablet(k, 0, 3.15, 0.1, 0, 2.5, 1.7, 0.32, 0.5); B(k, STONE, 0, -0.8, 0.45, 2.4, 0.8, 1.0); });
		for (const [fx, fz, ry, w] of sides(x, TZ, T)) {
			const hidden = Math.abs(Math.sin(ry)) < 0.5 ? Math.cos(ry) < 0 : Math.sin(ry) * s < 0; // nefe bakan yüzler: altı duvarın içinde
			if (!hidden) { win(fx, 9.3, fz, ry, 1.35, 4.6); arcade(k, fx, 5.6, fz, ry, 2.7, 1.9, 4); }
			else if (Math.cos(ry) > -0.5) arcade(k, fx, 14.0, fz, ry, 2.7, 1.3, 4);
			for (const o of [-0.78, 0.78]) window(into(k, fx + Math.cos(ry) * o, 16.7, fz - Math.sin(ry) * o, ry), 1.05, 5.0, 1.9, holy({louver: true, b: 0.14, depth: 0.24, bars: null}));
			for (const e of [-0.5, 0.5]) parapet(k, fx + Math.cos(ry) * e * (w - 0.8), TH + 0.02, fz - Math.sin(ry) * e * (w - 0.8), ry, (w - 0.9) / 2 + 0.25, 0.85);
			const c = new Draw();
			for (let j = 0; j < 8; j++) block(c, (j - 3.5) * 0.48 - 0.09, (j - 3.5) * 0.48 + 0.09, TH - 0.72, TH - 0.36, 0, 0.18);
			k.add(c.geo, STONE, M(fx, 0, fz, ry));
		}
		for (const [a, b] of [[-1, 1], [1, 1], [s, -1]]) spout(k, x + a * (T / 2 - 0.05), TH - 0.15, TZ + b * (T / 2 - 0.05), Math.atan2(a, b), 1.15);
		spire(k, x, TH + 0.1, TZ, 1.95, 14.2, {dormers: true, n: 11});
	}

	// Koro ve apsis
	B(k, W, 0, 0.4, -9, 7, H - 2.4, 4);
	drum(k, W, 0, -2.5, -11, 3.7, 3.7, 3.1, 8, PI / 8); drum(k, STONE, 0, 0.6, -11, 3.55, 3.72, 0.3, 8, PI / 8);
	drum(k, W, 0, 0.4, -11, 3.5, 3.5, H - 2.4, 8, PI / 8);
	drum(k, STONE, 0, H - 2.25, -11, 3.72, 3.55, 0.3, 8, PI / 8);
	const ap = 3.5 * Math.cos(PI / 8);
	for (const a of [PI / 2, 3 * PI / 4, PI, 5 * PI / 4, 3 * PI / 2]) {
		const sx = Math.sin(a), sz = Math.cos(a);
		if (Math.abs(sx) < 0.99) win(sx * ap, 1.9, -11 + sz * ap, a, 1.5, 6.2);
		else for (const z of [-10.4, -8.6]) win(sx * 3.5, 1.9, z, a, 1.0, 5.4);
		parapet(k, sx * ap, H - 1.98, -11 + sz * ap, a, 2.6, 0.62);
	}
	for (const a of [5 * PI / 8, 7 * PI / 8, 9 * PI / 8, 11 * PI / 8]) buttress(k, W, M(Math.sin(a) * 3.42, 0, -11 + Math.cos(a) * 3.42, a), H - 1.7, 0.55, 0.75, 1.05);
	cone(k, 'slate', 0, H - 1.95, -11, 3.9, 6.05, 8, PI / 8);
	B(k, 'gold', 0, H + 4, -11, 0.08, 1.2, 0.08); B(k, 'gold', 0, H + 4.75, -11, 0.5, 0.08, 0.08);
	// Çatıdaki ince kule
	drum(k, STONE, 0, H + 5.9, -5.8, 0.72, 0.85, 1.9, 8, PI / 8);
	for (let i = 0; i < 8; i++) { const a = i * PI / 4; window(into(k, Math.sin(a) * 0.66, H + 7.9, -5.8 + Math.cos(a) * 0.66, a), 0.26, 1.2, 1.9, {b: 0.06, depth: 0.08, glass: 'glassDark', frame: 'trim', sill: false}); }
	drum(k, STONE, 0, H + 7.8, -5.8, 0.68, 0.68, 1.5, 8, PI / 8); drum(k, STONE, 0, H + 9.3, -5.8, 0.88, 0.74, 0.18, 8, PI / 8);
	spire(k, 0, H + 9.45, -5.8, 0.76, 5.6, {n: 6, gold: 0.55});
	return k.build();
};
const pinnacleAt = (k, x, y, z, s) => k.with(M(x, y, z), () => pinnacle((m, g) => k.add(g, STONE), s, STONE));

// ---------------------------------------------------------------- saat kulesi (3.9 x 3.9 m, 26 m)

OWN.clock = (v) => {
	const k = new Kit(), r = mulberry32(311 + v), W = ['vAs1', 'vSt4'][v];
	look.own = STONE;
	B(k, W, 0, -2.5, 0, 3.7, 3.1, 3.7); course(k, STONE, 0, 0.6, 0, 3.4, 3.4, 0.28, 0.14);
	B(k, W, 0, 0.6, 0, 3.2, 10.4, 3.2);
	course(k, STONE, 0, 5.5, 0, 3.2, 3.2, 0.28, 0.13);
	for (const [x, z, ry, w] of sides(0, 0, 3.2)) {
		const q = new Draw();
		for (const s of [-1, 1]) for (let i = 0; i < 29; i++) { // köşe taşları
			const l = (i + (Math.abs(Math.sin(ry)) > 0.5 ? 1 : 0)) % 2 ? 0.52 : 0.3, a = s * (w / 2 + 0.05), y = 0.9 + i * 0.34;
			if (y > 5.2 && y < 5.75) continue;
			if (y < 10.6) block(q, Math.min(a, a - s * l), Math.max(a, a - s * l), y + 0.012, y + 0.33, -0.02, 0.05);
		}
		for (let j = 0; j < 7; j++) block(q, (j - 3) * 0.46 - 0.09, (j - 3) * 0.46 + 0.09, 10.55, 10.95, 0, 0.2);
		k.add(q.geo, STONE, M(x, 0, z, ry));
		window(into(k, x, 2.0, z, ry), 0.95, 2.6, 1.9, holy({glass: 'glassDark'}));
		window(into(k, x, 6.6, z, ry), 0.7, 2.4, 1.9, holy({glass: 'glassLit'}));
	}
	// Saat katı
	B(k, W, 0, 11, 0, 3.5, 2.9, 3.5); course(k, STONE, 0, 10.88, 0, 3.5, 3.5, 0.26, 0.1); course(k, STONE, 0, 13.75, 0, 3.5, 3.5, 0.3, 0.18);
	const now = r() * PI * 2;
	for (const [x, z, ry] of sides(0, 0, 3.5)) k.with(M(x, 12.42, z, ry), () => {
		const put = into(k, 0, 0, 0, 0), f = new Draw();
		sweep(f, [[-1.42, -1.24], [-1.42, 1.24], [1.42, 1.24], [1.42, -1.24]], [[0, 0], [0, 0.12], [0.06, 0.17], [0.14, 0.17], [0.14, 0]], true);
		sweep(f, circle(0, 0, 1.06, 28), [[0, 0], [0, 0.14], [0.05, 0.2], [0.13, 0.2], [0.13, 0]], true);
		put('trim', f.geo);
		for (const a of [-1, 1]) for (const b of [-1, 1]) roseWindow(into(k, a * 1.14, b * 0.98, 0, 0), 0.13, 'glassDark', 'trim', 0.1);
		k.add(new THREE.CylinderGeometry(1.07, 1.07, 0.06, 28), 'clock', M(0, 0, 0.05, 0, PI / 2));
		for (let h = 0; h < 12; h++) { const a = h / 12 * PI * 2, big = h % 3 === 0; k.add(new THREE.BoxGeometry(big ? 0.075 : 0.04, big ? 0.24 : 0.17, 0.03), 'iron', M(Math.sin(a) * 0.86, Math.cos(a) * 0.86, 0.09, 0, 0, -a)); }
		for (const [a, l, w] of [[now, 0.55, 0.07], [now * 12, 0.82, 0.045]]) { k.add(new THREE.BoxGeometry(w, l, 0.025), 'iron', M(Math.sin(a) * l * 0.4, Math.cos(a) * l * 0.4, 0.12, 0, 0, -a)); k.add(new THREE.ConeGeometry(w * 1.6, 0.2, 4), 'iron', M(Math.sin(a) * l * 0.92, Math.cos(a) * l * 0.92, 0.12, 0, 0, -a, 1, 1, 0.3)); }
		k.add(new THREE.CylinderGeometry(0.08, 0.08, 0.06, 10), 'gold', M(0, 0, 0.13, 0, PI / 2));
	});
	// Çan katı: açık ikiz kemerler, köşelerde kulecikler
	B(k, W, 0, 14.05, 0, 3.0, 2.8, 3.0);
	for (const [x, z, ry] of sides(0, 0, 3)) {
		for (const o of [-0.55, 0.55]) window(into(k, x + Math.cos(ry) * o, 14.35, z - Math.sin(ry) * o, ry), 0.75, 1.95, 1.9, holy({louver: true, bars: null, b: 0.1, depth: 0.18}));
		gablet(k, x, 16.75, z - 0, ry, 2.2, 1.9, 0.18, 0.45);
	}
	for (const a of [-1, 1]) for (const b of [-1, 1]) {
		if (statue('oluk-canavari', 1300)) { B(k, W, a * 1.5, 14.05, b * 1.5, 0.52, 2.1, 0.52); course(k, STONE, a * 1.5, 15.2, b * 1.5, 0.52, 0.52, 0.16, 0.06); } // canavarın altında düz ayak
		else pinnacleAt(k, a * 1.58, 14.05, b * 1.58, 1.65);
		spout(k, a * 1.5, 16.75, b * 1.5, Math.atan2(a, b), 0.7);
	}
	course(k, STONE, 0, 16.62, 0, 3.0, 3.0, 0.28, 0.18);
	spire(k, 0, 16.9, 0, 1.75, 6.6, {n: 8, gold: 0.8});
	return k.build();
};

// ---------------------------------------------------------------- yıkık manastır (7.8 x 13 m)

// Kırık üst kenar: taş sıraları boyunda düzensiz basamaklar; arada bir birkaç taş birden eksik ya da ayakta
function ragged(r, x0, x1, height) {
	const out = [];
	let lump = 0;
	for (let x = x0; x < x1 - 0.05;) {
		const e = Math.min(x1, x + 0.14 + r() * r() * 0.6);
		lump = r() < 0.3 ? (r() - 0.6) * 1.3 : lump * 0.7;
		const y = Math.max(0.3, height((x + e) / 2) + lump + (r() - 0.5) * 0.24);
		out.push([x + 0.012, y - r() * 0.07], [e - 0.012, y - r() * 0.07]);
		x = e;
	}
	return out;
}

OWN.ruin = (v) => {
	const k = new Kit(), r = mulberry32(4211 + v * 97), W = 'graveS', S = 'statue', T = 0.8;
	look.own = S;
	const wall = (x0, x1, height, holes, at) => { // holes: [orta, alt, en, boy]
		const s = new THREE.Shape([[x0, -1.2], ...ragged(r, x0, x1, height), [x1, -1.2]].map(p => new THREE.Vector2(...p)));
		for (const [x, y, w, h] of holes) s.holes.push(new THREE.Path(archPath(w, h, 2, 6).pts.map(p => new THREE.Vector2(p[0] + x, p[1] + y))));
		k.add(new THREE.ExtrudeGeometry(s, {depth: T, bevelEnabled: false}), W, at.clone().multiply(M(0, 0, -T / 2)));
	};
	const opening = (at, x, y, w, h, whole) => k.with(at.clone().multiply(M(x, y, 0)), () => { // iki yüzünde söve; ayakta kalmışsa taş kafesi
		for (const s of [0, PI]) k.with(M(0, 0, 0, s), () => window((m, g) => k.add(g, S, M(0, 0, T / 2 - 0.04)), w, h, 2, {b: 0.14, depth: 0.16, z: -0.16, open: true, frame: 'trim', bars: whole ? 'trim' : null}));
	});
	B(k, W, 0, -1.5, 0, 7.6, 1.62, 12.6);
	// Batı cephesi: büyük pencere, alınlığın bir yanı yıkılmış
	const F = M(0, 0, 6.2), lost = v % 2 ? 1 : -1, peak = 11.2 + r() * 1.6, big = [3.0, 6.0];
	wall(-3.7, 3.7, x => { const side = x * lost; return side > 0.6 ? Math.max(5.2 - (side - 2.2) * 0.4, peak - 1 - side * 2.6) : peak - Math.abs(x) * 1.15; }, [[0, 1.3, ...big]], F);
	opening(F, 0, 1.3, ...big, v !== 1);
	for (const s of [-1, 1]) {
		buttress(k, W, M(s * 3.35, -0.3, 6.55, 0), s === lost ? 4.6 : 7.4, 0.75, 0.6, s === lost ? 0 : 0.9);
		// Yan duvarlar: dört göz; yıkılmış olanlarda duvar bele iner
		const at = M(s * 3.45, 0, 0, s * PI / 2), gone = Math.floor(r() * 4), low = (gone + 2) % 4, holes = [];
		for (let i = 0; i < 4; i++) if (i !== gone && i !== low) holes.push([s * (-4.05 + i * 2.7) * -1, 1.5, 1.15, 3.9]);
		const bay = x => Math.max(0, Math.min(3, Math.floor((x * -s + 5.4) / 2.7)));
		wall(-5.8, 5.8, x => { const i = bay(x); return i === gone ? 1.0 + r() * 0.5 : i === low ? 2.6 : 6.6 - Math.abs((x * -s + 5.4) % 2.7 - 1.35) * 0.3; }, holes, at);
		for (const h of holes) opening(at, ...h, r() < 0.6);
		for (let i = 0; i <= 4; i++) { const z = -5.4 + i * 2.7, h = Math.min(i ? [6.2, 2.4][+(i - 1 === gone)] : 6.2, i < 4 && i === gone ? 2.4 : 6.2); if (i < 4) buttress(k, W, M(s * 3.75, -0.3, z, s * PI / 2), h * (0.75 + r() * 0.2), 0.7, 0.62, h > 5 && r() < 0.5 ? 0.7 : 0); }
		if (r() < 0.8) { // nefin üstünde asılı kalmış kemer başlangıcı
			const p = archPath(6.1, 7.4, 1.5, 9).pts, part = (s < 0 ? p.slice(1, 5 + Math.floor(r() * 4)) : p.slice(-5 - Math.floor(r() * 4), -1)), g = new Draw(), z = holes.length ? s * -holes[0][0] + 1.35 : 0;
			sweep(g, part, [[0, -0.28], [0, 0.28], [0.42, 0.28], [0.42, -0.28], [0, -0.28]]);
			k.add(g.geo, S, M(0, 0, Math.max(-3.2, Math.min(4.4, z))));
		}
	}
	// Doğu ucu: alçak duvar ve kırık kule
	wall(-3.7, 2.4, x => x < -2.2 ? 6.4 + r() : 1.4 + r() * 0.8, [], M(0, 0, -6.1));
	const th = 9.5 + r() * 2.5, tx = 3.0, tz = -5.0;
	for (const [x, z, ry] of sides(tx, tz, 2.5)) {
		const d = Math.sin(ry) * 0.6 + Math.cos(ry) * 0.4;
		const top = u => th - Math.abs(u - d) * 1.1 - (d < 0 ? 1.8 : 0), holes = [[0, 5.4, 0.7, 2.2]], at = M(x - Math.sin(ry) * 0.3, 0, z - Math.cos(ry) * 0.3, ry);
		const s = new THREE.Shape([[-1.25, -1.2], ...ragged(r, -1.25, 1.25, top), [1.25, -1.2]].map(p => new THREE.Vector2(...p)));
		for (const [hx, hy, w, h] of holes) s.holes.push(new THREE.Path(archPath(w, h, 2, 5).pts.map(p => new THREE.Vector2(p[0] + hx, p[1] + hy))));
		k.add(new THREE.ExtrudeGeometry(s, {depth: 0.6, bevelEnabled: false}), W, at.clone().multiply(M(0, 0, -0.3)));
		k.with(at, () => window((m, g) => k.add(g, S, M(0, 5.4, 0.28)), 0.7, 2.2, 2, {b: 0.1, depth: 0.14, z: -0.3, open: true, frame: 'trim'}));
	}
	course(k, S, tx, 4.9, tz, 2.5, 2.5, 0.26, 0.12);
	B(k, W, tx, 0, tz, 2.0, 5.0, 2.0);
	// İçeride: sütun dipleri, devrilmiş gövde, dökülmüş kesme taşlar, moloz, ağaç
	for (const z of [-2.6, 0.2, 3]) for (const s of [-1, 1]) {
		const h = 0.5 + r() * r() * 3.4;
		drum(k, S, s * 1.75, 0.1, z, 0.42, 0.5, 0.32, 8, PI / 8); drum(k, S, s * 1.75, 0.4, z, 0.29, 0.31, h, 10);
		blob(k, S, s * 1.75, 0.42 + h, z, 0.27, 0.5, 0, (r() * 1e6) | 0);
	}
	for (let q = 0; q < 3; q++) k.add(new THREE.CylinderGeometry(0.28, 0.3, 1.2 + r(), 10), S, M((r() - 0.5) * 3.6, 0.36, (r() - 0.5) * 8, r() * 3, PI / 2));
	for (let q = 0; q < 16; q++) { const s = 0.24 + r() * 0.26; k.add(new THREE.BoxGeometry(s * 1.7, s, s), r() < 0.5 ? S : W, M((r() - 0.5) * 6.2, 0.12 + s * 0.35, (r() - 0.5) * 11, r() * 3, (r() - 0.5) * 0.5, (r() - 0.5) * 0.7)); }
	for (let q = 0; q < 16; q++) blob(k, 'rock', (r() < 0.5 ? -1 : 1) * (2.4 + r() * 2.1), 0.02, (r() - 0.5) * 12.6, 0.16 + r() * 0.34, 0.6, 0, (r() * 1e6) | 0);
	for (const e of [-1, 1]) for (let i = 0; i < 4; i++) { // sarmaşık: payandaların dibinden yukarı tırmanır, yükseldikçe incelir
		if (r() < 0.45) continue;
		const z = -5.4 + i * 2.7 + (r() - 0.5) * 0.5, tall = 2 + Math.floor(r() * 3);
		for (let j = 0; j < tall; j++) blob(k, 'lvYew2', e * (4.05 - j * 0.07), 0.15 + j * 0.42, z + (r() - 0.5) * 0.3, 0.42 - j * 0.07, 1.2, 1, (r() * 1e6) | 0);
	}
	branch(k, r, V(0.4, -0.2, 0.8), V(0.1, 1, 0.05).normalize(), 1.8, 0.18, 2);
	return k.build();
};

// ---------------------------------------------------------------- mezarlık meleği (0.95 x 0.95 m, 3.2 m) ve meydan çeşmesi (3.6 x 3.6 m, 5.5 m)

if (statue('melek')) OWN.angel = () => {
	const k = new Kit(), W = 'vAs2';
	look.own = STONE;
	B(k, W, 0, -0.6, 0, 0.94, 0.78, 0.94); course(k, STONE, 0, 0.18, 0, 0.74, 0.74, 0.16, 0.09);
	B(k, W, 0, 0.2, 0, 0.7, 0.86, 0.7); course(k, STONE, 0, 1.04, 0, 0.7, 0.7, 0.16, 0.1);
	B(k, STONE, 0, 1.12, 0, 0.72, 0.14, 0.72);
	k.add(statue('melek'), 'tasMelek', M(0, 1.25 + 0.96, 0, 0, 0, 0, 1.95, 1.95, 1.95));
	return k.build();
};

if (statue('cesme')) OWN.fountain = () => {
	const k = new Kit(), {water, inside, spout: [r0, y0], fall} = FOUNTAIN;
	k.add(fountain(), 'tasCesme');
	k.add(new THREE.CylinderGeometry(1.84, 1.9, 0.9, 8), 'vAs2', M(0, -0.44, 0, PI / 8)); // eğimli yerde altı boş kalmasın
	k.add(new THREE.CircleGeometry(inside, 8), 'cesmeSu', M(0, water, 0, PI / 8, -PI / 2));
	for (let i = 0; i < 4; i++) { // dört oluktan dökülen su: uv = (çevresi, akış boyunca m)
		const d = new Draw(), N = 9, S = 6, drop = y0 - water, long = fall - r0;
		const rings = [...Array(N + 1)].map((_, j) => {
			const t = j / N, l = Math.hypot(long, 2 * drop * t), nx = 2 * drop * t / l, ny = long / l, w = 0.016 + 0.011 * t; // akışa dik halka
			return [...Array(S + 1)].map((_, q) => { const a = q / S * 2 * PI, x = Math.sin(a), c = Math.cos(a); return {p: [x * w, y0 - drop * t * t + c * w * ny, r0 + long * t + c * w * nx], n: [x, c * ny, c * nx], u: [q / S, t * 1.35]}; });
		});
		for (let j = 0; j < N; j++) for (let q = 0; q < S; q++) {
			const [a, b, c, e] = [rings[j][q], rings[j][q + 1], rings[j + 1][q + 1], rings[j + 1][q]];
			for (const v of [a, c, b, a, e, c]) { d.p.push(...v.p); d.n.push(...v.n); d.u.push(...v.u); }
		}
		k.add(d.geo, 'cesmeAkar', M(0, 0, 0, i * PI / 2));
	}
	return k.build();
};
