// Yanık Kütüphane: Act I'in ilk yeri, içine girilen yıkık salon (Hikaye.md). Editörün "ruin" yapısının içi 6 x 11 m'ydi ve
// kapısı yoktu; St. Aldric Manastırı'ndaki harabenin yerine bu konur. build_planet, build_decor ve build_buildings kullanır.
// Yerel koordinat: +z = kapı (köy yolu), -z = yıkılmış arka duvar (oyuncunun doğduğu ve izometrik kameranın baktığı yan),
// x = sağ/sol, taban y = 0, metre. Salonun içi x ±6.5, z ±10.
// Engeller ve eşyalar tek yerde, burada: godot/planet/buildings/library.json'a yazılır (planet_objects.gd engelleri,
// planet_library.gd eşyaları ve ateşleri okur).
import {THREE, ASSETS, Kit, B, CY, M, arch, win, blob, mulberry32} from './planet_assets.mjs';
import {GI, R, recs, regions, stamp, addRec, removeRec, updateRec, setT, sampleH, vsub, vdot} from './planet_core.mjs';

export const PLACE = 'St. Aldric Manastırı';
export const W = 'graveS', WALL = .8, X = 6.9, Z = 10.4, FOOT = -1.5;
export const DOOR = 3.4, BREACH = 3.6;
export const BAYS = [[-1, 'bswswsww'], [1, 'sbwsbsws']]; // yan duvarların gözleri, arkadan kapıya: w pencere, s sağır, b yıkık
export const COLUMNS = [[-3.3, -6, 2.4], [3.3, -6, 1.3], [-3.3, -2, 5.4], [3.3, -2, 3.6], [-3.3, 2, 6.2], [3.3, 2, 6.2], [-3.3, 6, 5.4], [3.3, 6, 5.4]]; // x, z, boy
export const TOWER = [8.4, 9.2, 1.4]; // x, z, yarı genişlik

// Düz duvar: yandan görünüşü (kırık üst kenar + kemerli pencere delikleri) kalınlaştırılır. top: [[x, y], ...] soldan sağa
export function wall(k, x0, x1, top, holes, m) {
	const s = new THREE.Shape();
	s.moveTo(x0, FOOT);
	s.lineTo(x1, FOOT);
	for (const [x, y] of [...top].reverse()) s.lineTo(x, y);
	s.lineTo(x0, FOOT);
	for (const [x, y, w, h] of holes) s.holes.push(arch(new THREE.Path(), w, h, y, x));
	k.with(m, () => k.add(new THREE.ExtrudeGeometry(s, {depth: WALL, bevelEnabled: false, curveSegments: 6}), W, M(0, 0, -WALL / 2)));
}
// İki x arasında kırık üst kenar: h yüksekliğinin çevresinde basamak basamak
function broken(r, x0, x1, h, rough = .5) {
	const out = [], n = Math.max(2, Math.round((x1 - x0) / .7));
	for (let i = 0; i < n; i++) {
		const y = h + (r() - .5) * 2 * rough, a = x0 + (x1 - x0) * i / n, b = x0 + (x1 - x0) * (i + 1) / n;
		out.push([a + .02, y], [b - .02, y + (r() - .5) * rough * .5]);
	}
	return out;
}
// Altı açık kemer halkası: dış çizgi yukarıdan, iç çizgi geri (delikle yapılınca altta kiriş gibi bir çubuk kalıyordu)
export function ring(w, h, f, rise) {
	const line = (width, height) => arch(new THREE.Path(), width, height, 0).getPoints(8).slice(1, -1); // sağ alttan sol alta
	const all = [...line(w + 2 * f, h + rise), ...line(w, h).reverse()];
	return new THREE.Shape(all.filter((p, i) => i === 0 || p.distanceTo(all[i - 1]) > .001));
}
export function frame(k, x, y, z, ry, w, h, f, depth) { // kemerli kapının taş çerçevesi (ortasında kayıt yok)
	k.add(new THREE.ExtrudeGeometry(ring(w, h, f, 1.6 * f), {depth, bevelEnabled: false, curveSegments: 7}), 'statue', M(x, y, z, ry).multiply(M(0, 0, -depth / 2)));
}

function build() {
	const r = mulberry32(1837), k = new Kit();
	// Yan duvarlar: 2.6 m'lik 8 göz (arkadan kapıya). w pencere, s sağır (önünde raf), b yıkık
	for (const [side, bays] of BAYS) {
		const top = [], holes = [];
		for (let i = 0; i < 8; i++) {
			const z0 = -Z + i * 2.6, high = 3.4 + i * .42;
			if (bays[i] === 'w') { top.push(...broken(r, z0, z0 + 2.6, high + 2.2, .35)); holes.push([z0 + 1.3, 1.4, 1.35, high]); }
			else top.push(...broken(r, z0, z0 + 2.6, bays[i] === 's' ? high + .9 : 1.5, bays[i] === 's' ? .6 : .35));
			// Payandalar (dışarıda) ve pencerelerin taş kaydı
			if (i > 0) B(k, W, side * (X + .75), FOOT, z0, 1.0, FOOT * -1 + Math.min(high, 1.6 + r() * 5), .9);
			if (bays[i] === 'w') win(k, side * (X + .25), 1.4, z0 + 1.3, side * Math.PI / 2, 1.35, high, {open: true, f: .12, frame: 'statue'});
		}
		// Yerel duvar düzlemi x → dünya z: +x yanında -90° dönük (x = z ekseni)
		wall(k, -Z, Z, top, holes, M(side * X, 0, 0, -Math.PI / 2));
	}
	// Ön cephe (+z): kapı, iki yanında birer sivri pencere, sağ üstü yıkılmış üçgen alınlık
	const E = X + WALL / 2;
	wall(k, -E, E, [[-E, 5.6], [-6.2, 6.3], [-6.1, 7.2], [-3.4, 8.7], [-1.2, 10.4], [-.2, 11.0], [.5, 10.3], [.7, 9.4], [1.9, 8.9], [2.1, 7.9], [4.2, 7.4], [5.3, 6.5], [5.5, 5.5], [E, 5.0]],
		[[0, -.1, DOOR, 6.0], [-4.5, 1.4, 1.3, 4.3], [4.5, 1.4, 1.3, 4.0], [0, 6.9, .8, 1.7]], M(0, 0, Z));
	frame(k, 0, 0, Z, 0, DOOR, 5.9, .32, 1.15);
	for (const [x, h] of [[-4.5, 4.3], [4.5, 4.0]]) win(k, x, 1.4, Z + .25, 0, 1.3, h, {open: true, f: .12, frame: 'statue'});
	// Kapının bir kanadı içeride duvara dayalı, öteki yok
	k.add(new THREE.BoxGeometry(1.6, 3.9, .1), 'wood', M(-2.75, 1.9, Z - .62, 0, -.06));
	// Arka duvar (-z): göğüs hizasından alçak, ortası göçmüş: içerisi izometrikten görünür, oyuncu buradan girer
	for (const s of [-1, 1]) {
		const a = s < 0 ? -E : BREACH / 2, b = s < 0 ? -BREACH / 2 : E;
		wall(k, a, b, broken(r, a, b, 1.05, .3), [], M(0, 0, -Z));
	}
	// Sütunlar: kırık olanlar başlıksız
	for (const [x, z, h] of COLUMNS) {
		B(k, W, x, FOOT, z, 1.0, -FOOT + .35, 1.0);
		CY(k, W, x, .35, z, .32, .36, h - .35, 10);
		if (h > 5) { CY(k, 'statue', x, h - .45, z, .55, .34, .35, 8, Math.PI / 8); B(k, 'statue', x, h - .1, z, 1.05, .3, 1.05); }
		else blob(k, 'rock', x, h, z, .34, .5, 0, (r() * 1e6) | 0);
	}
	// Kapının önündeki iki sütunu bağlayan ayakta kalmış kemer
	k.with(M(0, 5.6, 6), () => {
		k.add(new THREE.ExtrudeGeometry(ring(6.0, 5.2, .6, 1.05), {depth: .7, bevelEnabled: false, curveSegments: 9}), W, M(0, 0, -.35));
	});
	// Köşedeki merdiven kulesi: uzaktan görünen yer işareti
	const [tx, tz, th] = TOWER;
	B(k, W, tx, FOOT, tz, th * 2, 13.2, th * 2);
	for (let q = 0; q < 7; q++) B(k, W, tx + (r() - .5) * 2.1, 11.7, tz + (r() - .5) * 2.1, .7, r() * 1.8, .7, r());
	for (const y of [3.5, 7.2]) win(k, tx + th, y, tz, Math.PI / 2, .4, 1.5, {frame: 'statue'});
	// Dökülmüş taşlar, duvarlarda sarmaşık
	for (let q = 0; q < 26; q++) {
		const s = r() < .5 ? -1 : 1, z = (r() - .5) * 21;
		blob(k, 'rock', s * (X + (r() < .5 ? -.7 : .8) + (r() - .5) * .5), .02, z, .16 + r() * .3, .65, 0, (r() * 1e6) | 0);
	}
	for (let q = 0; q < 12; q++) { const s = r() < .5 ? -1 : 1; blob(k, 'rock', s * (2 + r() * 5), .02, -Z + (r() < .5 ? .8 : -.8), .16 + r() * .3, .65, 0, (r() * 1e6) | 0); }
	for (let q = 0; q < 14; q++) { const s = r() < .5 ? -1 : 1; blob(k, 'lvYew2', s * (X + .42), .8 + r() * 3.6, -8 + r() * 17, .35 + r() * .35, 1.4, 1, (r() * 1e6) | 0); }
	return k.build();
}

// Eşyalar (godot/assets/kit): [parça, x, z, dönüş (derece), en uzun yatay kenarı (m), engel yarı boyları ya da null]
const RAF = [.4, 1.3], RAF_YATAY = [1.3, .4];
const FURNITURE = [
	['muhur-kaidesi', 0, 3, 0, 1.9, [.8, .8]], // X'in mühürleri aldığı kaide
	['yanmis-raf', -6.05, -6.5, 90, 2.6, RAF], ['yanmis-raf', -6.05, -1.3, 90, 2.6, RAF], ['yanmis-raf', -6.05, 3.9, 90, 2.6, RAF],
	['yanmis-raf', 6.05, -9.0, -90, 2.6, RAF], ['yanmis-raf', 6.05, -1.3, -90, 2.6, RAF], ['yanmis-raf', 6.05, 3.9, -90, 2.6, RAF],
	['yanmis-raf', -3.3, -4, 90, 2.6, RAF], ['yanmis-raf', 3.3, 0, -90, 2.6, RAF], // sütunların arasında
	['yanmis-raf', -4.6, 9.55, 180, 2.6, RAF_YATAY], ['yanmis-raf', 4.6, 9.55, 180, 2.6, RAF_YATAY],
	['moloz', 5.3, -4.2, 40, 2.2, [.9, .9]], ['moloz', -5.4, 7.2, 10, 1.8, [.7, .7]],
	['kitap-yigini', -1.7, -6.6, 20, 1.1, null], ['kitap-yigini', 1.5, -3.2, 130, .9, null], ['kitap-yigini', -1.9, 1.2, 75, 1.2, null],
	['kitap-yigini', 1.8, 4.6, 200, 1.0, null], ['kitap-yigini', -4.7, .9, 310, .9, null], ['kitap-yigini', 4.6, 7.0, 45, 1.1, null],
];
const FIRES = [[-5.9, -6.5, 2.4], [5.9, -1.3, 2.6], [-5.9, 3.9, 2.2], [3.3, .3, 1.8], [5.2, 9.3, 2.2], [-5.4, 7.2, 1.8], [5.4, -8.8, 2.0]]; // x, z, boy

export function details() {
	const E = X + WALL / 2, h = WALL / 2, side = (E - DOOR / 2) / 2, back = (E - BREACH / 2) / 2;
	const walls = [[-X, 0, h, Z + h], [X, 0, h, Z + h], [TOWER[0], TOWER[1], TOWER[2], TOWER[2]]];
	const low = [];
	for (const s of [-1, 1]) {
		walls.push([s * (DOOR / 2 + side), Z, side, h]);
		low.push([s * (BREACH / 2 + back), -Z, back, h]);
	}
	for (const [x, z] of COLUMNS) low.push([x, z, .42, .42]);
	for (const [, x, z, , , box] of FURNITURE) if (box) low.push([x, z, ...box]);
	return {walls, low, furniture: FURNITURE.map(f => f.slice(0, 5)), fires: FIRES};
}

ASSETS.library = {n: 'Yanık Kütüphane', c: 'bina', fp: [8.5, 12], v: 1, b: build};

// genSettlements'tan sonra: harabeyi kaldırır, zemini düzler, salonu taş döşer, içinde kalan mezar / ağaçları siler
export function placeLibrary() {
	const region = regions.find(q => q.n === PLACE);
	if (!region) return false;
	const far = rec => Math.hypot(...vsub(rec.d, region.d)) * R;
	const old = recs.filter(q => q.t === 'ruin').sort((a, b) => far(a) - far(b))[0];
	const {_x, _z, d, y, _p} = old;
	const at = p => { const rel = vsub(p, _p); return [vdot(rel, _x), vdot(rel, _z)]; };
	removeRec(old);
	const S = stamp(d, mulberry32(7));
	S.flatten(16, 32, sampleH(...d));
	S.paint(24, (sx, sz, dist, f, ix) => {
		const [x, z] = at(S.dir(sx, sz).map(v => v * R));
		if (Math.abs(x) < 8.2 && Math.abs(z) < 11.8) setT(f, ix, GI.f);
		else if (Math.abs(x) < 3.5 && Math.abs(z) < 20) setT(f, ix, GI.d);
	});
	for (const rec of recs.filter(q => far(q) < 34)) {
		const [x, z] = at(rec._p);
		if ((Math.abs(x) < 11 && Math.abs(z) < 13.5) || (Math.abs(x) < 3.5 && Math.abs(z) < 24)) removeRec(rec);
		else updateRec(rec); // zemin değişti: yeniden otursun
	}
	return addRec({t: 'library', d, y, s: 0}, false);
}
