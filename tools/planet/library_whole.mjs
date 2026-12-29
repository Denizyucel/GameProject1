// Yanık Kütüphane'nin yangından önceki hali: açılış sahnesi (godot/planet/planet_opening.gd) mühürlerin çalındığı geceyi burada
// geçirir. Planı library.mjs ile aynı (aynı duvarlar, gözler, sütunlar, kapı): yıkıntıda pencere olan yerde pencere, sağır yerde
// kitaplık var. Ekleri: çatı, vitraylı arka duvar, sağlam sütunlar ve kemerler, kapı kanatları, kitaplıklar, şamdanlar.
// build_buildings yazar: buildings/saglam_*.glb ve saglam.json (kitaplık, şamdan, kapı yerleri). Oyunun engellerine girmez.
import {THREE, Kit, B, CY, M, arch, win, mulberry32} from './planet_assets.mjs';
import {W, WALL, X, Z, FOOT, DOOR, BAYS, COLUMNS, TOWER, wall, ring, frame} from './library.mjs';
import {bookcase, floorStack, ladder} from './books.mjs';
import {detailed, OWN} from './facades.mjs';

const HIGH = 8.0, RISE = 7.2, E = X + WALL / 2, SILL = 1.7, TALL = 5.0; // duvar, çatı, dış yarı en, pencere
const BACK = [4.4, 8.6, 2.0]; // arka vitray: en, boy, taban yüksekliği
const DOOR_H = 5.9;
const bayAt = i => -Z + i * 2.6 + 1.3;
const roofAt = x => HIGH + RISE * (1 - Math.abs(x) / E);

// İki nokta arasında dört köşe kiriş (z'si sabit)
function beam(k, x0, y0, x1, y1, z, w, d) {
	const l = Math.hypot(x1 - x0, y1 - y0);
	k.add(new THREE.BoxGeometry(l, w, d), 'timber', M((x0 + x1) / 2, (y0 + y1) / 2, z, 0, 0, Math.atan2(y1 - y0, x1 - x0)));
}

function hall() {
	const k = new Kit();
	for (const [side, bays] of BAYS) {
		const holes = [];
		for (let i = 0; i < 8; i++) {
			if (i > 0) { // payanda: iki kademe
				B(k, W, side * (X + .8), FOOT, bayAt(i) - 1.3, 1.1, 5.2 - FOOT, .9);
				B(k, W, side * (X + .6), 5.2, bayAt(i) - 1.3, .7, 1.6, .7);
			}
			if (bays[i] === 's') continue;
			holes.push([bayAt(i), SILL, 1.35, TALL]);
			for (const s of [1, -1]) win(k, side * (X + s * .22), SILL, bayAt(i), side * s * Math.PI / 2, 1.35, TALL, {open: true, f: .12, frame: 'statue'});
		}
		wall(k, -Z, Z, [[-Z, HIGH], [Z, HIGH]], holes, M(side * X, 0, 0, -Math.PI / 2));
		B(k, 'statue', side * (X + .1), HIGH - .3, 0, 1.0, .3, Z * 2 + WALL); // saçak silmesi
	}
	const gable = [[-E, HIGH], [0, HIGH + RISE], [E, HIGH]];
	wall(k, -E, E, gable, [[0, -.1, DOOR, 6.0], [-4.5, 1.4, 1.3, 4.6], [4.5, 1.4, 1.3, 4.6], [0, 7.6, 1.6, 3.6]], M(0, 0, Z));
	frame(k, 0, 0, Z, 0, DOOR, DOOR_H, .32, 1.15);
	for (const s of [0, 1]) for (const [x, y, w, h] of [[-4.5, 1.4, 1.3, 4.6], [4.5, 1.4, 1.3, 4.6], [0, 7.6, 1.6, 3.6]])
		win(k, x, y, Z + (s ? -.22 : .22), s * Math.PI, w, h, {open: true, f: .12, frame: 'statue'});
	wall(k, -E, E, gable, [[0, BACK[2], BACK[0], BACK[1]]], M(0, 0, -Z));
	for (const s of [0, 1]) win(k, 0, BACK[2], -Z + (s ? -.2 : .2), s * Math.PI, BACK[0], BACK[1], {glass: 'stain', f: .24, frame: 'statue'});
	// Sütunlar, orta yolun üstünde taş kemerler, yan yolda duvara yarım kemer yerine kiriş
	for (const [x, z] of COLUMNS) {
		B(k, W, x, FOOT, z, 1.0, -FOOT + .35, 1.0);
		CY(k, 'statue', x, .35, z, .38, .46, .22, 10);
		CY(k, W, x, .5, z, .32, .34, 5.25, 12);
		CY(k, 'statue', x, 5.7, z, .56, .34, .4, 8, Math.PI / 8);
		B(k, 'statue', x, 6.05, z, 1.05, .28, 1.05);
		B(k, W, x + Math.sign(x) * 1.75, 6.05, z, 2.7, .5, .55);
	}
	for (const z of [-6, -2, 2, 6]) k.with(M(0, 6.2, z), () => k.add(new THREE.ExtrudeGeometry(ring(5.9, 4.9, .55, .9), {depth: .7, bevelEnabled: false, curveSegments: 10}), W, M(0, 0, -.35)));
	// Çatı: dışı arduvaz, içi tahta, altında makaslar
	const over = .55, run = E + over, drop = over * RISE / E, slope = Math.atan2(RISE + drop, run), long = Math.hypot(run, RISE + drop);
	for (const s of [-1, 1]) for (const [m, up, t] of [['slate', .2, .12], ['timber', .06, .1]])
		k.add(new THREE.BoxGeometry(long, t, Z * 2 + WALL + .9), m, M(s * run / 2, HIGH + (RISE - drop) / 2 + up / Math.cos(slope), 0, 0, 0, -s * slope));
	B(k, 'slate', 0, HIGH + RISE + .12, 0, .3, .22, Z * 2 + WALL + .9);
	for (let i = 1; i < 8; i++) {
		const z = -Z + i * 2.6;
		for (const s of [-1, 1]) {
			beam(k, s * E, HIGH - .12, 0, HIGH + RISE - .12, z, .26, .24);
			beam(k, s * (X - .2), HIGH - .1, s * 4.3, HIGH - .1, z, .32, .3); // konsol
			beam(k, s * 4.4, HIGH, s * 4.4, roofAt(4.4) - .2, z, .24, .24);
			beam(k, s * 4.4, HIGH + .1, s * 1.6, roofAt(1.6) - .3, z, .2, .18);
			beam(k, s * (X - .3), HIGH - 1.7, s * 4.7, HIGH - .2, z, .2, .18);
		}
		beam(k, -2.6, roofAt(2.6) - .25, 2.6, roofAt(2.6) - .25, z, .26, .22);
	}
	for (const s of [-1, 1]) for (const x of [2.4, 4.9]) B(k, 'timber', s * x, roofAt(x) - .3, 0, .18, .2, Z * 2); // aşıklar
	// Merdiven kulesi
	const [tx, tz, th] = TOWER;
	B(k, W, tx, FOOT, tz, th * 2, 17 - FOOT, th * 2);
	B(k, 'statue', tx, 16.8, tz, th * 2 + .5, .4, th * 2 + .5);
	k.add(new THREE.ConeGeometry(th * 1.55, 5.2, 4), 'slate', M(tx, 19.8, tz, Math.PI / 4));
	for (const y of [3.5, 7.2, 12.4]) win(k, tx + th, y, tz, Math.PI / 2, .5, 1.7, {frame: 'statue', glass: y > 10 ? 'glassLit' : 'glassDark'});
	win(k, tx, 12.4, tz + th, 0, .5, 1.7, {frame: 'statue', glass: 'glassLit'});
	return k.build();
}

// Kapının bir kanadı: menteşesi x = 0'da, side yönüne uzanır (sivri kemerin yarısı), demir kuşaklı
function leaf(side) {
	const k = new Kit(), w = DOOR / 2 - .02, pts = arch(new THREE.Path(), DOOR - .04, DOOR_H - .05, 0).getPoints(10);
	const half = [[0, 0], ...pts.filter(p => p.x > .01 && p.y > .01).map(p => [w - p.x, p.y]).sort((a, b) => a[1] - b[1]), [w, DOOR_H - .1], [w, 0]];
	const s = new THREE.Shape(half.map(([x, y]) => new THREE.Vector2(side * x, y)));
	k.add(new THREE.ExtrudeGeometry(s, {depth: .11, bevelEnabled: false}), 'doorW', M(0, 0, -.055));
	for (const y of [.5, 1.7, 2.9]) B(k, 'iron', side * w * .48, y, 0, w * .9, .13, .15);
	for (let i = 0; i < 5; i++) for (const y of [.565, 1.765, 2.965]) for (const f of [-1, 1]) k.add(new THREE.SphereGeometry(.035, 6, 4), 'iron', M(side * w * (.12 + i * .18), y, f * .08));
	k.add(new THREE.TorusGeometry(.13, .02, 6, 14), 'iron', M(side * (w - .22), 1.35, .1));
	k.add(new THREE.TorusGeometry(.13, .02, 6, 14), 'iron', M(side * (w - .22), 1.35, -.1));
	return k.build();
}

function shelf(seed, w, h, extra) {
	const k = new Kit(), r = mulberry32(seed);
	bookcase(k, r, 0, w, h);
	if (extra === 'ladder') ladder(k, r, .5, h - 1.2);
	if (extra === 'stack') for (const x of [-.6, .7]) floorStack(k, r, x, -.95);
	return k.build();
}

// Üç kollu ayaklı şamdan; mumların ucu: CANDLES (alevleri oyun çizer)
const CANDLES = [[0, 1.98, 0], ...[0, 1, 2, 3].map(i => [Math.cos(i * Math.PI / 2) * .26, 1.78, Math.sin(i * Math.PI / 2) * .26])];
function candelabrum() {
	const k = new Kit();
	for (let i = 0; i < 3; i++) k.add(new THREE.BoxGeometry(.36, .04, .05), 'iron', M(Math.cos(i * 2.094) * .15, .05, Math.sin(i * 2.094) * .15, -i * 2.094, 0, -.2));
	CY(k, 'iron', 0, .05, 0, .022, .03, 1.62, 6);
	for (const y of [.5, 1.05, 1.5]) k.add(new THREE.SphereGeometry(.05, 8, 5), 'iron', M(0, y, 0));
	k.add(new THREE.TorusGeometry(.26, .018, 5, 20), 'iron', M(0, 1.56, 0, 0, Math.PI / 2));
	for (let i = 0; i < 2; i++) k.add(new THREE.BoxGeometry(.52, .025, .025), 'iron', M(0, 1.56, 0, i * Math.PI / 2));
	for (const [x, y, z] of CANDLES) {
		CY(k, 'iron', x, y - .24, z, .055, .03, .04, 8);
		CY(k, 'trim', x, y - .2, z, .024, .026, .19, 7);
	}
	return k.build();
}

// Yıkıntının pencereleri gibi ayrıntılı çerçeveler: kancalar yalnızca detailed() çalışırken dolu
function carved(name, build) {
	OWN[name] = build;
	try { return detailed(name, 0).grp; } finally { delete OWN[name]; }
}

export const wholeModels = () => ({
	saglam_salon: carved('saglam', hall), saglam_kanat_0: leaf(1), saglam_kanat_1: leaf(-1), saglam_samdan: candelabrum(),
	saglam_raf_0: shelf(11, 2.5, 5.6, 'ladder'), saglam_raf_1: shelf(23, 2.5, 5.6, 'stack'), saglam_raf_2: shelf(37, 2.5, 5.6),
	saglam_alcak_0: shelf(41, 2.5, 1.55), saglam_alcak_1: shelf(43, 2.5, 1.55),
});

export function wholeDetails() {
	const shelves = []; // [model, x, z, dönüş (derece)]: arkası duvara
	let tall = 0, low = 0;
	for (const [side, bays] of BAYS) for (let i = 0; i < 8; i++) {
		const name = bays[i] === 's' ? `saglam_raf_${tall++ % 3}` : `saglam_alcak_${low++ % 2}`;
		shelves.push([name, side * (X - WALL / 2 - .02), +bayAt(i).toFixed(2), side * 90]);
	}
	return {shelves, candles: CANDLES, lamps: [[-2.5, 7.5], [2.5, 7.5], [-2.2, 1.0], [2.2, 1.0], [-2.4, -4], [2.4, -4]], // orta yolun iki yanı; kaidenin yanı kameraya boş
		door: [DOOR / 2, Z - .2], windows: BAYS.flatMap(([side, bays]) => [...bays].flatMap((b, i) => b === 's' ? [] : [[side * X, +bayAt(i).toFixed(2)]]))};
}
