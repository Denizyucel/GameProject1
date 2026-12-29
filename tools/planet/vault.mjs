// Hafıza Mahzeni (Act III, Hikaye.md): Sis Kulübesi'nin altından inilen, zamanın durduğu kütüphane. Gezegenin boş ve düz bir
// köşesinde durur (SITE); kapaktan kararmayla geçilir (godot/planet/planet_vault.gd), dışını karanlık bir düzlem ve sis gizler.
// Plan (yerel; +z = giriş merdiveni, x = sağ / sol, taban y = 0, m): ortada sekizgen salon (kenara uzaklık 11), batı, kuzey ve
// doğusunda birer kanat (üç anı), güneyinde merdivenli dehliz.
// İzometrikte kameraya yakın duvarlar içeriyi örtmesin diye duvarlar baktıkları yöne göre 8 ayrı model (vault_0..7: dışarı
// yönü k * 45°, 0 = +z, 2 = +x); salonun kanatlara açılan kemerleri ayrıca vault_kemer_0/2/4/6 (oyuncu kanattayken gizlenir); vault_low: duvarların hep görünen dibi, merdiven, şamdanlar ve dışarıdaki karanlık.
// Yeri, engelleri, şamdanları ve kanatları godot/planet/buildings/vault.json'a yazılır (build_buildings).
import {THREE, MATS, Kit, B, CY, M, arch, win, mulberry32} from './planet_assets.mjs';
import {bookcase, floorStack, ladder} from './books.mjs';
import {GI, R, stamp, sampleH, setT, frameEZ, vnorm} from './planet_core.mjs';

export const SITE = vnorm([-0.384421, -0.793833, 0.471221]);
const W = 'stoneD', TRIM = 'statue', THICK = .8, FOOT = -1.6, LOW = .85;
const HALL = 11, SIDE = 2 * HALL * Math.tan(Math.PI / 8), HALL_H = 9.5; // sekizgen
const WING = {half: SIDE / 2, end: 25, high: 7.4}, WAY = {half: 2.6, end: 20, high: 6};
const OPEN = 5.6, WAY_OPEN = 4; // kemerlerin eni
const VOID = 66; // karanlık düzlemin yarıçapı

for (const [name, color] of [['bosluk', '#04060a']]) {
	const m = MATS.glassDark.clone();
	m.color.set(color); m.metalness = 0; m.roughness = .85;
	m.userData = {ts: 1};
	MATS[name] = m;
}
{
	const m = MATS.glassLit.clone(); // mavi (özgür ruh) ışıklı cam ve alev
	m.color.set('#0b1626'); m.emissive.set('#5fa4ff'); m.emissiveIntensity = .75;
	m.userData = {ts: 1};
	MATS.ruhCam = m;
}

// Duvarlar: {k: dışarı yönü, x, z: iç yüzünün ortası, len, high, open: ortasındaki kemer, kind}
function walls() {
	const out = [];
	const turn = (k, u, v) => { const a = k * Math.PI / 4, c = Math.cos(a), s = Math.sin(a); return [u * c + v * s, -u * s + v * c]; };
	for (let k = 0; k < 8; k++) {
		const [x, z] = turn(k, 0, HALL);
		out.push({k, x, z, len: SIDE + .5, high: HALL_H, open: k % 2 ? 0 : k === 0 ? WAY_OPEN : OPEN, kind: k % 2 ? 'raf' : 'kemer'});
		if (k % 2) continue;
		const room = k === 0 ? WAY : WING, long = room.end - HALL;
		for (const s of [-1, 1]) {
			const [wx, wz] = turn(k, s * room.half, HALL + long / 2);
			out.push({k: (k + s * 2 + 8) % 8, x: wx, z: wz, len: long, high: room.high, open: 0, kind: k === 0 ? 'duz' : 'raf'});
		}
		const [ex, ez] = turn(k, 0, room.end);
		out.push({k, x: ex, z: ez, len: room.half * 2 + .5, high: room.high + (k ? 1.6 : .6), open: 0, kind: k === 0 ? 'kapi' : 'cam'});
	}
	return out;
}
const at = (w) => M(w.x, 0, w.z, w.k * Math.PI / 4); // yerel: +z dışarı, x duvar boyunca, z = 0 iç yüz

function pier(k, x, h) { // duvara gömülü sütun demeti
	B(k, TRIM, x, FOOT, -.12, .9, -FOOT + .5, .9);
	for (const [dx, dz, rr] of [[0, -.28, .2], [-.24, -.1, .16], [.24, -.1, .16]]) CY(k, W, x + dx, .5, dz, rr, rr, h - 1.1, 7);
	B(k, TRIM, x, h - .6, -.12, .95, .35, .95);
}
function solid(k, w, y0, high) { // duvarın gövdesi (kemerli ya da düz)
	const s = new THREE.Shape(), l = w.len / 2;
	if (w.open) { // iki ayak ve üstü
		const curve = arch(new THREE.Path(), w.open, high === LOW ? 60 : high - 1.6, 0).getPoints(8).slice(1, -1).filter(p => p.y < high);
		if (high === LOW) {
			for (const q of [-1, 1]) B(k, W, q * (l + w.open / 2) / 2, y0, THICK / 2, l - w.open / 2, high - y0, THICK);
			return;
		}
		s.moveTo(-l, y0); s.lineTo(-w.open / 2, y0);
		for (const p of [...curve].reverse()) s.lineTo(p.x, p.y);
		s.lineTo(w.open / 2, y0); s.lineTo(l, y0); s.lineTo(l, high); s.lineTo(-l, high);
		k.add(new THREE.ExtrudeGeometry(s, {depth: THICK, bevelEnabled: false, curveSegments: 8}), W);
	} else B(k, W, 0, y0, THICK / 2, w.len, high - y0, THICK);
}

export function wallModel(group, arches = false) {
	const r = mulberry32(300 + group), k = new Kit();
	for (const w of walls()) if (w.k === group && (w.kind === 'kemer') === arches) k.with(at(w), () => {
		solid(k, w, FOOT, w.high);
		B(k, TRIM, 0, w.high, THICK / 2 - .1, w.len, .3, THICK + .3); // silme
		const l = w.len / 2;
		if (w.kind === 'kemer') for (const s of [-1, 1]) pier(k, s * (w.open / 2 + .45), w.high);
		else if (w.kind === 'raf') {
			const n = w.len > 10 ? 3 : 2, step = (w.len - .5) / n;
			for (let q = 0; q < n; q++) bookcase(k, r, -l + .25 + step * (q + .5), step - .95, w.high - 1.9 + (r() - .5) * .5);
			for (let q = 1; q < n; q++) pier(k, -l + .25 + step * q, w.high);
			ladder(k, r, -l + .25 + step * (Math.floor(r() * n) + .5) + (r() - .5) * .8, w.high - 2.6);
		} else if (w.kind === 'cam') {
			win(k, 0, 1.5, -.12, Math.PI, 3.0, w.high - 2.4, {glass: 'ruhCam', frame: TRIM, f: .22});
			for (const s of [-1, 1]) bookcase(k, r, s * (l - 1.35), 1.9, w.high - 3.2);
		} else if (w.kind === 'kapi') win(k, 0, 1.5, -.12, Math.PI, 1.9, 3.7, {glass: 'ruhCam', frame: TRIM, f: .22, door: true});
	});
	return k.build();
}

const LAMPS = (() => { // şamdanlar (mavi alev): salonun köşegenlerinde, kanatların dibinde, dehlizde
	const out = [];
	for (const a of [1, 3, 5, 7]) out.push([Math.sin(a * Math.PI / 4) * 9.3, Math.cos(a * Math.PI / 4) * 9.3]);
	for (const s of [-1, 1]) { out.push([s * 3.5, -23.6]); for (const q of [-1, 1]) out.push([q * 23.6, s * 3.5]); }
	out.push([-1.95, 13.2]);
	return out;
})();

export function lowModel() {
	const k = new Kit();
	for (const w of walls()) k.with(at(w), () => solid(k, w, FOOT, LOW));
	for (let q = 0; q < 5; q++) B(k, W, 0, FOOT, WAY.end - .25 - q * .45, WAY.half * 2, -FOOT + 1.5 - q * .3, .5); // merdiven
	for (const [x, z] of LAMPS) {
		CY(k, 'iron', x, -.5, z, .1, .26, .7, 8); CY(k, 'iron', x, .2, z, .045, .06, 1.35, 6);
		CY(k, 'iron', x, 1.5, z, .26, .1, .1, 8);
		k.add(new THREE.OctahedronGeometry(.13), 'ruhCam', M(x, 1.82, z, 0, 0, 0, 1, 1.9, 1));
	}
	const r = mulberry32(77); // yerde, rafların dibinde üst üste duran ciltler
	for (const w of walls()) if (w.kind === 'raf') k.with(at(w), () => {
		for (let q = 0; q < 3; q++) floorStack(k, r, (r() - .5) * (w.len - 2.4), -.86 - r() * .12);
	});
	// Dışarısı: hiçbir yer. İçerinin çizgisi (duvarların ortası) delik
	const shape = new THREE.Shape(), hole = new THREE.Path(), line = [], T = THICK / 2;
	shape.absarc(0, 0, VOID, 0, Math.PI * 2, false);
	for (const q of [0, 2, 4, 6]) {
		const room = q === 0 ? WAY : WING, a = q * Math.PI / 4, c = Math.cos(a), s = Math.sin(a), h = room.half + T;
		for (const [u, v] of [[-SIDE / 2 - .17, HALL + T], [-h, HALL + T], [-h, room.end + T], [h, room.end + T], [h, HALL + T], [SIDE / 2 + .17, HALL + T]]) line.push([u * c + v * s, -u * s + v * c]);
	}
	line.forEach(([x, z], i) => i ? hole.lineTo(x, -z) : hole.moveTo(x, -z));
	hole.closePath();
	shape.holes.push(hole);
	k.add(new THREE.ShapeGeometry(shape, 40), 'bosluk', M(0, .3, 0, 0, -Math.PI / 2));
	return k.build();
}

export function vaultDetails() {
	const [x, z] = frameEZ(SITE), boxes = []; // [x, z, yarı en, yarı derinlik, dönüş (radyan)]
	for (const w of walls()) {
		const a = w.k * Math.PI / 4, c = Math.cos(a), s = Math.sin(a), l = w.len / 2, deep = w.kind === 'raf' ? .7 : .45;
		const put = (u, half) => { const v = THICK - deep; boxes.push([w.x + u * c + v * s, w.z - u * s + v * c, half, deep, a]); };
		if (w.open) for (const q of [-1, 1]) put(q * (l + w.open / 2) / 2, (l - w.open / 2) / 2);
		else put(0, l);
	}
	return {
		at: SITE, x, z, walls: boxes, lamps: LAMPS, hall: HALL,
		stairs: [0, WAY.end - 2.4, WAY.half, 1.2],
		entry: [0, WAY.end - 6], exit: [0, WAY.end - 4.7],
		wings: [[-18.5, 0], [0, -18.5], [18.5, 0]], // anıların yeri: batı, kuzey, doğu
	};
}

// genSettlements'tan sonra: zemini düzler ve taş döşer (taşta ağaç ve ot çıkmaz)
export function placeVault() {
	const S = stamp(SITE, mulberry32(11));
	S.flatten(VOID + 4, VOID + 50, sampleH(...SITE));
	S.paint(VOID + 6, (x, z, dist, f, ix) => setT(f, ix, GI.f));
}
