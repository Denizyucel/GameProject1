// Ebediyet Kulesi (Act IV, Hikaye.md: "gökyüzünü delen, baskıcı kule"): Ravensgate'in 230 m ötesindeki düzlükte sekizgen bir
// avlu, çevresinde sur, arka kenarında göğe çıkan altın kule. Act III bitene kadar yerinde yalnızca boş taş meydan ve şehirden
// gelen yol vardır (X'in hazırlattığı temel); kuleyi godot/planet/planet_tower.gd yerden yükseltir.
// Plan (yerel; başlangıç noktası avlunun ortası, +z = dış kapı, -z = kule, x = sağ / sol, m). Sur duvarları dışarı yönüne göre
// k * 45° (0 = +z, 2 = +x); arka kenarın (k = 4) yerinde kule durur.
// Modeller (build_buildings yazar): kule_duvar, kule_burc (köşe burcu), kule_giris (dış kapı), kule_dip (kulenin 34 m'lik dibi),
// kule_govde (üstü), kule_yan (yanındaki ince kuleler), kule_kapi_0/1 (kapının kanatları; dönme ekseni x = 0), kule_muhur;
// duvar, giriş ve dibin "_alt" hali: izometrikte önünü kapatan parça gizlenince yerde kalan izi.
// Nerede oldukları, engelleri ve boyları: godot/planet/buildings/citadel.json.
import {THREE, MATS, Kit, B, CY, M, arch, win, mulberry32} from './planet_assets.mjs';
import {GI, R, regions, recs, stamp, addRec, removeRec, updateRec, sampleH, setT, frameEZ, vnorm, vsub, vdot, vadd, vsc} from './planet_core.mjs';

const CITY = 'Ravensgate', HOUSE = 'Sis Kulübesi';
const TURN = 245, AWAY = 230; // şehirden bakınca Sis Kulübesi'nin yönünden dönüş (derece) ve uzaklık (m): ölçüldü, yapısız ve en düz yer
const GROUND = 8.5; // meydanın yüksekliği
const ROAD = 8; // yolun eni
const COURT = 34, SIDE = 2 * COURT * Math.tan(Math.PI / 8); // avlunun yarıçapı (kenara), bir kenarın boyu
const WALL = {high: 10, thick: 2.2}, BURC = {r: 3.1, high: 15};
const GATE = {open: 7, arch: 9.5, tower: 3.4, high: 18}; // dış kapı: açıklığın eni ve boyu, yanındaki kuleler
const TOWER = {z: -48, a: 21, base: 34, top: 262}; // kulenin ortası, yarıçapı (yüze), ayrıntılı dibinin ve bütününün boyu
const DOOR = {w: 7.6, h: 13};
const STEPS = {n: 7, tread: .42};
const SPIRE = {at: 24.5, r: 4.4, high: 96}; // yan kuleler
const FOOT = -3, LOW = .9;
const W = 'stoneD', TRIM = 'statue', TAS = 'kuleTas', GOLD = 'kuleAltin', GLOW = 'kuleIsik';

for (const [name, color] of [[TAS, '#8f6a35'], [GOLD, '#c9963f']]) {
	const m = MATS.gold.clone();
	m.color.set(color);
	m.userData = {ts: 1};
	MATS[name] = m;
}
{
	const m = MATS.glassLit.clone();
	m.emissive.set('#ffc46b'); m.userData = {ts: 1, ns: true};
	MATS[GLOW] = m;
}

const drop = (x, z) => -(x * x + z * z) / (2 * R); // zemin kürenin üstünde: ortadan uzaklaştıkça alçalır
const turned = (k, u, v) => { const a = k * Math.PI / 4, c = Math.cos(a), s = Math.sin(a); return [u * c + v * s, -u * s + v * c]; };

// Sekizgen (n köşeli) kesik koni, yüzleri düz; a: yüze uzaklık (altta, üstte)
function prism(k, m, x, y, z, bottom, top, h, n = 8) {
	const q = 1 / Math.cos(Math.PI / n), g = new THREE.CylinderGeometry(top * q, bottom * q, h, n).toNonIndexed();
	g.computeVertexNormals();
	k.add(g, m, M(x, y + h / 2, z, Math.PI / n));
}
function plate(k, m, w, h, depth, at) { // sivri kemerli levha
	k.add(new THREE.ExtrudeGeometry(arch(new THREE.Shape(), w, h, 0), {depth, bevelEnabled: false, curveSegments: 8}), m, at);
}
function hoop(k, m, w, h, f, depth, at) { // sivri kemerli çerçeve (altı açık)
	const line = (a, b) => arch(new THREE.Path(), a, b, 0).getPoints(10).slice(1);
	const all = [...line(w + 2 * f, h + 1.5 * f), ...line(w, h).reverse()];
	k.add(new THREE.ExtrudeGeometry(new THREE.Shape(all.filter((p, i) => i === 0 || p.distanceTo(all[i - 1]) > .001)), {depth, bevelEnabled: false}), m, at);
}
function ring(k, m, r0, r1, depth, at) {
	const s = new THREE.Shape(), p = new THREE.Path();
	s.absarc(0, 0, r1, 0, Math.PI * 2, false); p.absarc(0, 0, r0, 0, Math.PI * 2, true); s.holes.push(p);
	k.add(new THREE.ExtrudeGeometry(s, {depth, bevelEnabled: false, curveSegments: 20}), m, at);
}
function teeth(k, x0, x1, y, z) { // dendanlar: taş diş, üstünde altın sivri
	const n = Math.round((x1 - x0) / 2.1);
	for (let q = 0; q < n; q++) {
		const x = x0 + (x1 - x0) * (q + .5) / n;
		B(k, W, x, y, z, 1.15, 1.2, .55);
		prism(k, GOLD, x, y + 1.2, z, .42, .02, 1.1, 4);
	}
}

// --- sur duvarı (yerel: +z dışarı, x duvar boyunca, z = 0 iç yüz)
function wallBody(k, l, high) {
	const T = WALL.thick;
	B(k, W, 0, FOOT, T / 2, l, high - FOOT, T);
	B(k, W, 0, FOOT, T / 2, l, -FOOT + .8, T + .9);
}
function wallModel(low) {
	const k = new Kit(), l = SIDE, T = WALL.thick, H = WALL.high;
	wallBody(k, l, low ? LOW : H);
	if (low) return k.build();
	for (const y of [H - 1.5, 6.1]) B(k, TRIM, 0, y, T / 2, l, .3, T + .35);
	B(k, GOLD, 0, H, T / 2, l, .16, T + .5);
	teeth(k, -l / 2 + 2.5, l / 2 - 2.5, H + .1, T - .1);
	const n = 5, step = (l - 5) / n;
	for (let q = 0; q < n; q++) { // iç yüzde kör kemerler, ortada ince ışıklı yarık
		const x = -l / 2 + 2.5 + step * (q + .5);
		hoop(k, TRIM, step - 1.5, 5, .28, .35, M(x, .7, 0, Math.PI));
		plate(k, GLOW, .32, 2.7, .08, M(x, 2.1, .02, Math.PI));
		hoop(k, TRIM, .32, 2.7, .16, .16, M(x, 2.1, 0, Math.PI));
		plate(k, GLOW, .32, 2.7, .08, M(x, 2.6, T - .02));
	}
	for (let q = 0; q <= n; q++) { // payandalar
		const x = -l / 2 + 2.5 + step * q;
		B(k, W, x, FOOT, -.35, .95, 6.2 - FOOT, .8);
		prism(k, TRIM, x, 6.2, -.35, .5, .05, 1.1, 4);
		B(k, W, x, FOOT, T + .5, 1.2, 7.6 - FOOT, 1.2);
		B(k, TRIM, x, 7.6, T + .4, 1.3, .3, 1.2);
	}
	return k.build();
}
function turret(k, r, high, m = W) { // sekizgen burç, altın külahlı
	prism(k, m, 0, FOOT, 0, r + .5, r + .35, -FOOT + 1);
	prism(k, m, 0, 1, 0, r, r * .95, high - 1);
	for (const y of [high * .4, high * .74]) prism(k, TRIM, 0, y, 0, r + .16, r + .16, .3);
	prism(k, TRIM, 0, high, 0, r + .1, r + .75, .9);
	for (let q = 0; q < 8; q++) {
		const [x, z] = turned(q, 0, r + .35);
		B(k, m, x, high + .9, z, 1, 1, .5, q * Math.PI / 4);
		k.with(M(0, 0, 0, q * Math.PI / 4), () => { plate(k, GLOW, .3, 2.2, .06, M(0, high * .5, r * .98)); hoop(k, TRIM, .3, 2.2, .15, .16, M(0, high * .5, r * .97)); });
	}
	prism(k, GOLD, 0, high + .9, 0, r * .82, .04, r * 2.7);
	k.add(new THREE.OctahedronGeometry(.4), GLOW, M(0, high + 1.1 + r * 2.7, 0, 0, 0, 0, 1, 1.8, 1));
}
function turretModel() { const k = new Kit(); turret(k, BURC.r, BURC.high); return k.build(); }

// --- dış kapı: ön duvarın tamamı (ortası açık, iki yanında kule)
function gateModel(low) {
	const k = new Kit(), l = SIDE / 2, T = WALL.thick, H = WALL.high, half = GATE.open / 2, mid = half + GATE.tower * .8;
	for (const s of [-1, 1]) k.with(M(s * (l + half) / 2, 0, 0), () => wallBody(k, l - half, low ? LOW : H));
	if (low) return k.build();
	for (const s of [-1, 1]) {
		k.with(M(s * mid, 0, T / 2 + .6), () => turret(k, GATE.tower, GATE.high));
		const a = s < 0 ? -l + 2.4 : mid + 3, b = s < 0 ? -mid - 3 : l - 2.4;
		B(k, TRIM, (a + b) / 2, H - 1.5, T / 2, b - a, .3, T + .35);
		B(k, GOLD, (a + b) / 2, H, T / 2, b - a, .16, T + .5);
		teeth(k, a, b, H + .1, T - .1);
	}
	const s = new THREE.Shape(), top = 13.2; // açıklığın üstü
	const curve = arch(new THREE.Path(), GATE.open, GATE.arch, 0).getPoints(10).slice(1).filter(p => p.y > 1).reverse();
	s.moveTo(-half, top); for (const p of curve) s.lineTo(p.x, p.y); s.lineTo(half, top);
	k.add(new THREE.ExtrudeGeometry(s, {depth: T + 1, bevelEnabled: false}), W, M(0, 0, -.5));
	for (const [f, d, m] of [[.5, .35, TRIM], [.16, .5, GOLD]]) { hoop(k, m, GATE.open, GATE.arch, f, d, M(0, 0, T + .5)); hoop(k, m, GATE.open, GATE.arch, f, d, M(0, 0, -.5, Math.PI)); }
	B(k, GOLD, 0, top, T / 2, GATE.open + 1, .3, T + 1.6);
	teeth(k, -half, half, top + .3, T + .3);
	for (const [z, ry] of [[T + .55, 0], [-.55, Math.PI]]) { // X'in işareti: ışıyan mühür
		ring(k, GOLD, .82, 1.15, .3, M(0, 11.5, z, ry));
		k.add(new THREE.CircleGeometry(.8, 24), GLOW, M(0, 11.5, z + (ry ? -.1 : .1), ry));
	}
	return k.build();
}

// --- kule
function pier(k, a, x, y0, y1, w) { // yüzler arasındaki köşe payandası
	for (let q = 0; q < 8; q++) k.with(M(0, 0, 0, (q + .5) * Math.PI / 4), () => {
		const r = a / Math.cos(Math.PI / 8);
		B(k, TAS, 0, y0, r - w * .2, w, y1 - y0, w);
		prism(k, GOLD, 0, y1, r - w * .2, w * .55, .05, w * 2.6, 4);
	});
}
function portal(k, a) { // iç içe geçen kemerlerle derinleşen kapı
	k.with(M(0, 0, a), () => {
		B(k, TAS, -(DOOR.w / 2 + 2.3), FOOT, .7, 2.4, 12.5 - FOOT, 2.6); B(k, TAS, DOOR.w / 2 + 2.3, FOOT, .7, 2.4, 12.5 - FOOT, 2.6);
		for (const s of [-1, 1]) { prism(k, GOLD, s * (DOOR.w / 2 + 2.3), 12.5, .7, 1.1, .05, 6.5, 4); B(k, GOLD, s * (DOOR.w / 2 + 2.3), 12.2, .7, 2.7, .35, 2.9); }
		for (let q = 0; q < 4; q++) hoop(k, q % 2 ? GOLD : TAS, DOOR.w + q * .9, DOOR.h + q * .7, .45, .55 + q * .42, M(0, FOOT * 0 - .6, -.1));
		for (let q = 0; q < STEPS.n; q++) { // kapının önündeki basamaklar
			const top = 1.96 - q * .33, deep = 1.05 + STEPS.tread * (q + 1);
			B(k, TAS, 0, FOOT, deep / 2, 6.7, top - .07 - FOOT, deep); B(k, GOLD, 0, top - .07, deep / 2, 6.8, .07, deep + .06);
		}
		hoop(k, GLOW, DOOR.w - .12, DOOR.h - .05, .07, .25, M(0, -.6, -.05)); // kapının aralığından sızan ışık
	});
}
function towerBase(low) {
	const k = new Kit(), a = TOWER.a;
	if (low) { prism(k, TAS, 0, FOOT, 0, a + 1.2, a + 1, -FOOT + LOW); return k.build(); }
	prism(k, TAS, 0, FOOT, 0, a + 1.2, a + 1, -FOOT + 1.6);
	prism(k, GOLD, 0, 1.6, 0, a + .9, a + .7, .35);
	prism(k, TAS, 0, 1.6, 0, a, a * .955, TOWER.base - 1.6);
	pier(k, a * .985, 0, FOOT, TOWER.base - 3, 3);
	prism(k, GOLD, 0, TOWER.base - 1.4, 0, a * .985, a * 1.02, 1.4);
	for (let q = 0; q < 8; q++) k.with(M(0, 0, 0, q * Math.PI / 4), () => {
		const face = y => a * (1 - .045 * (y - 1.6) / (TOWER.base - 1.6));
		if (q === 0) { // ön yüz: kapı, üstünde gül pencere
			portal(k, a);
			const y = 25.2, z = face(y) - .25;
			k.add(new THREE.CircleGeometry(3.7, 32), GLOW, M(0, y, z + .22));
			ring(k, GOLD, 3.6, 4.3, .8, M(0, y, z)); ring(k, GOLD, 1.1, 1.5, .6, M(0, y, z));
			for (let s = 0; s < 12; s++) k.add(new THREE.BoxGeometry(.24, 2.4, .3), GOLD, M(0, y, z + .35, 0, 0, s * Math.PI / 6).multiply(M(0, 2.5, 0)));
			return;
		}
		for (const x of [-3.7, 0, 3.7]) { // üç uzun sivri pencere
			const h = x ? 18 : 22, z = face(6) - .75;
			plate(k, GLOW, 2, h, .1, M(x, 5, z)); hoop(k, GOLD, 2, h, .3, 1.1, M(x, 5, z));
			for (let y = 8; y < 5 + h - 2; y += 3.4) B(k, TAS, x, y, z + .2, 2, .28, .3);
			B(k, TAS, x, 5, z + .2, .22, h - .6, .35);
			B(k, TAS, x, 4.5, z + .5, 2.9, .5, 1.2);
		}
	});
	return k.build();
}
function towerBody() { // yukarısı: uzaktan görünen kütle, izometrikte hiç görünmez
	const k = new Kit(), y0 = TOWER.base;
	const tiers = [[y0, 98, 18.6, 16.4], [98, 150, 14.6, 12.6], [150, 192, 10.8, 9], [192, 222, 7.4, 6.2]]; // [alt, üst, yarıçaplar]
	prism(k, TAS, 0, y0, 0, TOWER.a * .955, 18.6, 1.5);
	for (const [from, to, r0, r1] of tiers) {
		prism(k, TAS, 0, from, 0, r0, r1, to - from);
		prism(k, GOLD, 0, to - 1.6, 0, r1 + .5, r1 + 1, 1.6);
		for (let q = 0; q < 8; q++) k.with(M(0, 0, 0, (q + .5) * Math.PI / 4), () => {
			const c = 1 / Math.cos(Math.PI / 8), w = r0 * .14;
			B(k, TAS, 0, from, r0 * c - w * .3, w, (to - from) * .86, w);
			prism(k, GOLD, 0, from + (to - from) * .86, r0 * c - w * .3, w * .6, .05, w * 4.5, 4);
		});
		for (let q = 0; q < 8; q++) k.with(M(0, 0, 0, q * Math.PI / 4), () => {
			const h = (to - from) * .62, w = r0 * .17, z = r0 - (r0 - r1) * .1 - .3;
			for (const x of [-1, 1]) { plate(k, GLOW, w, h, .3, M(x * r0 * .17, from + (to - from) * .12, z)); hoop(k, GOLD, w, h, w * .16, 1, M(x * r0 * .17, from + (to - from) * .12, z - .1)); }
		});
	}
	prism(k, GOLD, 0, 222, 0, 6.6, .1, TOWER.top - 222);
	return k.build();
}
function spireModel() { // yan kule
	const k = new Kit(), r = SPIRE.r, h = SPIRE.high;
	prism(k, TAS, 0, FOOT, 0, r + .7, r + .6, -FOOT + 1.6);
	prism(k, TAS, 0, 1.6, 0, r, r * .84, h - 1.6);
	for (const y of [14, 34, 58, 78]) prism(k, GOLD, 0, y, 0, r + .3, r + .3, .7);
	for (let q = 0; q < 8; q++) k.with(M(0, 0, 0, q * Math.PI / 4), () => {
		for (const [y, l] of [[4, 7.5], [17, 14], [38, 16], [62, 13]]) { const z = r - (r * .16) * y / h - .12; plate(k, GLOW, .7, l, .06, M(0, y, z)); hoop(k, GOLD, .7, l, .16, .3, M(0, y, z - .1)); }
	});
	prism(k, GOLD, 0, h, 0, r * .84, r + .8, 1.4);
	prism(k, GOLD, 0, h + 1.4, 0, r * .95, .06, 30);
	return k.build();
}
function doorLeaf(s) { // kanat: s = -1 sol, 1 sağ; dönme ekseni x = 0, kapalıyken ortaya uzanır
	const k = new Kit(), w = DOOR.w / 2;
	const inner = arch(new THREE.Path(), DOOR.w, DOOR.h, 0).getPoints(12).filter(p => p.x >= -.001);
	const shape = new THREE.Shape(); // yarım kemer (x: 0 = orta, w = kenar)
	shape.moveTo(.03, 0);
	for (const p of inner.sort((a, b) => a.y - b.y || b.x - a.x)) if (p.x > .03) shape.lineTo(p.x, p.y);
	shape.lineTo(.03, DOOR.h);
	k.with(new THREE.Matrix4().makeTranslation(-s * w, 0, 0).multiply(s > 0 ? new THREE.Matrix4() : M(0, 0, 0, Math.PI)), () => {
		k.add(new THREE.ExtrudeGeometry(shape, {depth: .4, bevelEnabled: false}), TAS, M(0, -.6, -.2));
		for (const y of [.2, 3.2, 6.2]) for (const x of [.95, 2.6]) for (const z of [-1, 1]) {
			B(k, GOLD, x, y, z * .22, 1.3, 2.5, .12);
			B(k, TAS, x, y + .22, z * .25, .9, 2.06, .14);
		}
		for (const y of [-.2, 2.85, 5.85, 8.85]) B(k, GOLD, w / 2, y, 0, w - .1, .22, .6);
	});
	return k.build();
}
function sealModel() { // kapıyı tutan mühür: iki kanadın üstünde altın madalyon
	const k = new Kit();
	k.add(new THREE.CylinderGeometry(1.15, 1.15, .3, 32).toNonIndexed(), GOLD, M(0, 0, 0, 0, Math.PI / 2));
	for (const z of [-1, 1]) {
		ring(k, GOLD, .95, 1.25, .16, M(0, 0, z > 0 ? .15 : -.31));
		k.add(new THREE.CircleGeometry(.72, 28), GLOW, M(0, 0, z * .165, z > 0 ? 0 : Math.PI));
		ring(k, GOLD, .3, .42, .1, M(0, 0, z > 0 ? .15 : -.25));
		for (let q = 0; q < 6; q++) k.add(new THREE.BoxGeometry(.1, .75, .08), GOLD, M(0, 0, z * .2, 0, 0, q * Math.PI / 3).multiply(M(0, .58, 0)));
	}
	return k.build();
}

function doorwayModel() { // kapının açıklığı: içi planet_doorway.gdshader ile çizilir
	const k = new Kit();
	k.add(new THREE.ShapeGeometry(arch(new THREE.Shape(), DOOR.w - .1, DOOR.h - .05, 0)).toNonIndexed(), GLOW, M(0, -.6, 0));
	return k.build();
}

export const citadelModels = () => ({
	kule_duvar: wallModel(false), kule_duvar_alt: wallModel(true), kule_burc: turretModel(),
	kule_giris: gateModel(false), kule_giris_alt: gateModel(true),
	kule_dip: towerBase(false), kule_dip_alt: towerBase(true), kule_govde: towerBody(), kule_yan: spireModel(),
	kule_kapi_0: doorLeaf(-1), kule_kapi_1: doorLeaf(1), kule_muhur: sealModel(), kule_isik: doorwayModel(),
});

function site() { // avlunun ortası ve yerel eksenleri (x, z: gezegende birim vektör)
	const dir = n => regions.find(q => q.n === n).d, city = dir(CITY), house = dir(HOUSE);
	const flat = (u, v) => vnorm(vsub(v, vsc(u, vdot(u, v))));
	const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
	const t = flat(city, house), s = cross(city, t), a = TURN * Math.PI / 180;
	const at = vnorm(vadd(vsc(city, R), vsc(vadd(vsc(t, Math.cos(a)), vsc(s, Math.sin(a))), AWAY)));
	const z = vnorm(vadd(flat(at, city), flat(at, house))); // dış kapı şehirle Sis Kulübesi'nin arasına bakar: iki yoldan da görünür
	return {at, x: cross(at, z), z, city};
}

export function citadelDetails() {
	const {at, x, z} = site(), parts = []; // {file, x, y, z, turn, half: [en, derinlik], high, low}
	const put = (file, px, pz, turn, half, high, low, alt) => parts.push({file, x: px, y: drop(px, pz), z: pz, turn, half, high, low: low ?? null, off: alt ?? 0});
	for (const k of [0, 1, 2, 3, 5, 6, 7]) {
		const [wx, wz] = turned(k, 0, COURT);
		put(k ? 'kule_duvar' : 'kule_giris', wx, wz, k * Math.PI / 4, [SIDE / 2, WALL.thick / 2], k ? 13 : 28, k ? 'kule_duvar_alt' : 'kule_giris_alt', WALL.thick / 2);
	}
	for (const k of [0, 1, 2, 5, 6, 7]) { const [bx, bz] = turned(k, SIDE / 2, COURT + WALL.thick / 2); put('kule_burc', bx, bz, (k + .5) * Math.PI / 4, [BURC.r, BURC.r], 25); }
	put('kule_dip', 0, TOWER.z, 0, [TOWER.a, TOWER.a], TOWER.base, 'kule_dip_alt');
	put('kule_govde', 0, TOWER.z, 0, [TOWER.a, TOWER.a], TOWER.top);
	for (const k of [1, 3, 5, 7]) { const [sx, sz] = turned(k, 0, SPIRE.at); put('kule_yan', sx, TOWER.z + sz, 0, [SPIRE.r, SPIRE.r], 128); }
	// Engeller: [x, z, yarı en, yarı derinlik, dönüş]
	const blocks = [], q = Math.tan(Math.PI / 8), half = GATE.open / 2, l = SIDE / 2;
	for (const p of parts) {
		if (p.file === 'kule_duvar') { const [ox, oz] = turned(p.turn / (Math.PI / 4), 0, p.off); blocks.push([p.x + ox, p.z + oz, l, WALL.thick / 2 + .45, p.turn]); }
		else if (p.file === 'kule_giris') for (const s of [-1, 1]) {
			blocks.push([s * (l + half) / 2, COURT + p.off, (l - half) / 2, WALL.thick / 2 + .45, 0]);
			blocks.push([s * (half + GATE.tower * .8), COURT + p.off + .6, GATE.tower * .8, GATE.tower, 0]);
		} else if (p.file === 'kule_burc') blocks.push([p.x, p.z, BURC.r, BURC.r, p.turn]);
		else if (p.file === 'kule_yan') blocks.push([p.x, p.z, SPIRE.r + .4, SPIRE.r + .4, 0]);
	}
	for (let k = 0; k < 4; k++) blocks.push([0, TOWER.z, TOWER.a + 1.2, (TOWER.a + 1.2) * q, k * Math.PI / 4]);
	const front = TOWER.z + TOWER.a;
	for (const s of [-1, 1]) blocks.push([s * (DOOR.w / 2 + 2.3), front + .7, 1.3, 1.5, 0]);
	blocks.push([0, front + 2, 3.4, 2, 0]); // basamaklar
	return {
		at, x, z, parts, blocks, court: COURT, tower: [0, TOWER.z], height: TOWER.top, front,
		door: {z: front + .35, half: DOOR.w / 2}, seals: [2.3, 5.1, 7.9], // kapıdaki üç mührün yüksekliği
		gate: [0, COURT + WALL.thick / 2],
	};
}

// genSettlements'tan sonra: düzler, avluya taş döşer, şehre yol çizer (taşta ağaç ve ot çıkmaz); yolda lambalar
export function placeCitadel() {
	const {at, x, z, city} = site(), S = stamp(at, mulberry32(29)), [E, Z] = frameEZ(at);
	const zx = vdot(z, E), zz = vdot(z, Z); // yerel z'nin damga düzlemindeki yönü
	const own = (sx, sz) => [sx * vdot(x, E) + sz * vdot(x, Z), sx * zx + sz * zz];
	S.flatten(76, 128, GROUND);
	const [cx, cz] = own(...S.loc(city)); // yol: dış kapıdan 26 m düz, sonra şehre
	const line = [[0, COURT - 2], [0, COURT + 26], [cx * .42, cz * .42]];
	const near = (px, pz) => Math.min(...[0, 1].map(i => {
		const [ax, az] = line[i], [bx, bz] = line[i + 1], dx = bx - ax, dz = bz - az;
		const t = Math.max(0, Math.min(1, ((px - ax) * dx + (pz - az) * dz) / (dx * dx + dz * dz)));
		return Math.hypot(px - ax - t * dx, pz - az - t * dz);
	}));
	S.paint(200, (sx, sz, dist, f, ix) => {
		const [px, pz] = own(sx, sz), a = Math.abs(px), b = Math.abs(pz), o = Math.max(a, b, (a + b) / Math.SQRT2);
		if (o < COURT + 5 || Math.hypot(px, pz - TOWER.z) < TOWER.a + 9) setT(f, ix, GI.f);
		else if (near(px, pz) < ROAD / 2 + 1) setT(f, ix, GI.c);
		else if (o < COURT + 16 || Math.hypot(px, pz - TOWER.z) < TOWER.a + 20) setT(f, ix, GI.d); // çevresi çıplak toprak
	});
	for (const rec of recs.filter(q => vdot(q.d, at) > Math.cos(128 / R))) updateRec(rec); // zemini değişenler yeniden otursun
	const put = (px, pz) => { const d = vnorm(vadd(vsc(at, R), vadd(vsc(x, px), vsc(z, pz)))); return addRec({t: 'lamp', d, y: 0, s: 0}); };
	let lamps = 0;
	for (const pz of [COURT + 11, COURT + 23]) for (const s of [-1, 1]) if (put(s * (ROAD / 2 + 1.6), pz)) lamps++;
	return {lamps};
}
export {prism, hoop, ring, turned, drop, TOWER, COURT, DOOR, SPIRE, TAS, GOLD, W}; // yıkıntı (ruins.mjs) aynı parçalardan
