// Tırmanış (Act IV, Hikaye.md: iki kardeş "Altın Kule'nin tepesinde karşı karşıya geldi"): Ebediyet Kulesi'nin içi. Ortası boş bir
// silindirin duvarına yaslanmış, dönerek çıkan geniş bir merdiven; ortada göğe akan altın ışık (godot/planet/planet_climb.gd).
// Merdiven eşit dilimlere bölünür: her dilim STEP derece döner, STAIRS basamakla RISE m yükselir; her EVERY dilimde bir düz
// sahanlık (duvarında niş) vardır. Dilimler aynı olduğu için birkaç model yeter; godot onları döndürüp yükselterek dizer.
// Modeller (build_buildings yazar): tir_basamak, tir_sahan, tir_duvar (pencereli), tir_sade (penceresiz), tir_nis, tir_giris,
// tir_kapi (zirvenin kapısı), tir_taban, tir_tavan. Yerel: dilimin ortası +z yönünde, y = 0 dilimin alt ucu. Ölçüler: climb.json.
import {THREE, MATS, Kit, B, CY, M, arch} from './planet_assets.mjs';

export const CLIMB = {
	step: 30, rise: 1.8, every: 6, count: 30, // count: son sahanlığın (zirvenin kapısı) sırası; ilki 0
	inner: 8.2, wall: 15, // basamakların iç kenarı, duvarın iç yüzü (m)
	walk: [8.95, 14.1], // karakterin yürüyebildiği yer
	panel: 18, // bir duvarın boyu: bir turda çıkılan yükseklik (10 dilim x rise)
	niche: 2.3, // nişin derinliği
	plinth: .55, // nişteki kaidenin boyu
	ceiling: 61,
};
const {inner, wall, panel} = CLIMB, A = CLIMB.step * Math.PI / 180, STAIRS = 12, THICK = .9, DOWN = .7;
const FULL = wall / Math.cos(A / 2) + .1, SIDE = 2 * wall * Math.tan(A / 2);
const TAS = 'tirTas', STEP = 'tirBasamak', GOLD = 'kuleAltin', GLOW = 'kuleIsik';
for (const [name, color] of [[TAS, '#8f6a35'], [STEP, '#5d4a30'], [GOLD, '#c9963f'], [GLOW, '#ffc46b']]) {
	if (MATS[name]) continue;
	const m = MATS.gold.clone();
	m.color.set(color);
	m.userData = {ts: 1};
	MATS[name] = m;
}

const at = (r, a, y) => new THREE.Vector3(r * Math.sin(a), y, r * Math.cos(a));
function slab(k, m, a0, a1, r0, r1, top, h) { // halka dilimi: a0..a1 açıları, üstü top
	const s = new THREE.Shape(), n = Math.max(1, Math.round((a1 - a0) / (A / 12)));
	const p = (r, a) => [r * Math.sin(a), -r * Math.cos(a)];
	s.moveTo(...p(r0, a0));
	for (let i = 0; i <= n; i++) s.lineTo(...p(r1, a0 + (a1 - a0) * i / n));
	for (let i = n; i > 0; i--) s.lineTo(...p(r0, a0 + (a1 - a0) * i / n));
	k.add(new THREE.ExtrudeGeometry(s, {depth: h, bevelEnabled: false}), m, M(0, top - h, 0, 0, -Math.PI / 2));
}
function bar(k, m, a, b, w, h) { // iki nokta arasında kiriş
	const d = new THREE.Vector3().subVectors(b, a), L = d.length(), z = d.clone().normalize();
	const x = new THREE.Vector3(0, 1, 0).cross(z).normalize(), y = z.clone().cross(x);
	k.add(new THREE.BoxGeometry(w, h, L + .02), m, new THREE.Matrix4().makeBasis(x, y, z).setPosition(a.clone().add(b).multiplyScalar(.5)));
}
function rail(k, y0, y1) { // iç kenarın korkuluğu
	const r = inner + .22, n = 3, y = t => y0 + (y1 - y0) * t, a = t => (t - .5) * A;
	for (let i = 0; i < n; i++) {
		const p = i / n, q = (i + 1) / n;
		bar(k, TAS, at(r, a(p), y(p) + .16), at(r, a(q), y(q) + .16), .44, .46);
		bar(k, GOLD, at(r, a(p), y(p) + 1.08), at(r, a(q), y(q) + 1.08), .2, .13);
		const c = at(r, a(p), y(p) + .3), e = at(r, a((p + q) / 2), y((p + q) / 2) + .3);
		B(k, TAS, c.x, c.y, c.z, .26, 1.02, .26, a(p));
		CY(k, GOLD, c.x, c.y + 1.02, c.z, .02, .16, .34, 4);
		CY(k, GOLD, e.x, e.y, e.z, .035, .05, .75, 5);
	}
}
function stairs() {
	const k = new Kit(), h = CLIMB.rise / STAIRS;
	for (let i = 0; i < STAIRS; i++) {
		const a0 = -A / 2 + A * i / STAIRS, top = h * (i + .5);
		slab(k, STEP, a0, a0 + A / STAIRS, inner, FULL, top, .42);
		if (i % 6 === 0) slab(k, GOLD, a0, a0 + .006, inner + .5, FULL, top + .012, .05); // her altı basamakta bir ince altın çizgi
		else slab(k, TAS, a0, a0 + .005, inner + .5, FULL, top + .008, .05);
	}
	rail(k, 0, CLIMB.rise);
	return k.build();
}
function landing() {
	const k = new Kit();
	slab(k, STEP, -A / 2, A / 2, inner, FULL, 0, .5);
	for (const [r, w] of [[inner + .75, .1], [wall - .9, .1], [wall - 1.25, .05]]) slab(k, GOLD, -A / 2 + .03, A / 2 - .03, r, r + w, .015, .04);
	rail(k, 0, 0);
	return k.build();
}

// Duvar levhası: ortasında sivri kemerli bir açıklık (w, h, yerden y); köşede sütunçe, üstünde altın silme
function panelWall(k, w, h, y, plain = false) {
	const s = new THREE.Shape(), x = SIDE / 2 + .12;
	s.moveTo(-x, -DOWN); s.lineTo(x, -DOWN); s.lineTo(x, panel - DOWN); s.lineTo(-x, panel - DOWN); s.closePath();
	if (!plain) s.holes.push(arch(new THREE.Path(), w + .12, h + .12, y - .001)); // çerçevenin iç yüzüyle çakışmasın
	k.add(new THREE.ExtrudeGeometry(s, {depth: THICK, bevelEnabled: false, curveSegments: 8}), TAS, M(0, 0, wall));
	const c = at(wall / Math.cos(A / 2) - .12, A / 2, 0);
	CY(k, TAS, c.x, -DOWN, c.z, .34, .34, panel, 8);
	for (const q of [3.4, 9.4, 15.4]) CY(k, GOLD, c.x, q, c.z, .42, .42, .22, 8);
	B(k, GOLD, 0, panel - 2.6, wall - .06, SIDE, .16, .22);
	B(k, TAS, 0, panel - 2.4, wall - .12, SIDE, .5, .3);
}
function frame(k, w, h, y, f = .2, depth = .3) { // açıklığın altın çerçevesi
	const line = (a, b) => { // sağ dipten başlar, kemeri dolaşır, sol dipte biter
		const p = arch(new THREE.Path(), a, b, 0).getPoints(10).filter(q => q.y > .001);
		return [new THREE.Vector2(a / 2, 0), ...p, new THREE.Vector2(-a / 2, 0)];
	};
	const pts = [...line(w + 2 * f, h + 1.5 * f), ...line(w, h).reverse()];
	k.add(new THREE.ExtrudeGeometry(new THREE.Shape(pts.filter((p, i) => i === 0 || p.distanceTo(pts[i - 1]) > .001)), {depth, bevelEnabled: false}), GOLD, M(0, y, wall - .12));
}
function windowWall() { // dışarısı görünen uzun pencere
	const k = new Kit(), w = 4.3, h = 10.4, y = 2.2;
	panelWall(k, w, h, y);
	frame(k, w, h, y);
	B(k, GOLD, 0, y, wall + .4, .13, h - 1.1, .13);
	for (const q of [.3, .6]) B(k, GOLD, 0, y + h * q, wall + .4, w, .11, .11);
	B(k, TAS, 0, y - .3, wall - .1, w + .9, .3, .6);
	return k.build();
}
function plainWall() {
	const k = new Kit();
	panelWall(k, 0, 0, 0, true);
	return k.build();
}
function nicheWall() { // sahanlıktaki niş: kaidesi, arkasında ince ışık çizgileri
	const k = new Kit(), w = 5.4, h = 8.4, d = CLIMB.niche, z = wall + THICK;
	panelWall(k, w, h, 0);
	frame(k, w, h, 0, .3, .4);
	B(k, TAS, 0, -.3, z + d, w + 1, h + 1, .4);
	for (const s of [-1, 1]) B(k, TAS, s * (w / 2 + .3), -.3, z + d / 2, .4, h + 1, d);
	B(k, TAS, 0, h + .3, z + d / 2, w + 1, .4, d);
	B(k, STEP, 0, -.3, z + d / 2, w + 1, .32, d + 1.9);
	B(k, TAS, 0, 0, wall + .1, 4.3, CLIMB.plinth - .12, 1.6); // öne taşar: merdivenden gelen, yandan da görsün
	B(k, GOLD, 0, CLIMB.plinth - .12, wall + .1, 4.45, .12, 1.72);
	for (const x of [-2.1, -1.05, 0, 1.05, 2.1]) B(k, GLOW, x, .9, z + d - .22, .07, 5.6 - Math.abs(x) * .9, .04);
	return k.build();
}
function entryWall() { // giriş: arkadan kapanmış kanatlar
	const k = new Kit(), w = 5, h = 8.4;
	panelWall(k, w, h, 0);
	frame(k, w, h, 0, .3, .4);
	k.add(new THREE.ExtrudeGeometry(arch(new THREE.Shape(), w, h, 0), {depth: .3, bevelEnabled: false}), TAS, M(0, 0, wall + .35));
	for (const s of [-1, 1]) for (const y of [.5, 3.2]) { B(k, GOLD, s * 1.25, y, wall + .3, 1.7, 2.3, .1); B(k, TAS, s * 1.25, y + .2, wall + .27, 1.3, 1.9, .1); }
	B(k, GLOW, 0, .05, wall + .32, .05, 7.4, .05);
	return k.build();
}
function gateWall() { // zirvenin kapısı: içi ışık
	const k = new Kit(), w = 5, h = 9;
	panelWall(k, w, h, 0);
	frame(k, w, h, 0, .45, .55);
	k.add(new THREE.ShapeGeometry(arch(new THREE.Shape(), w, h, 0)).toNonIndexed(), GLOW, M(0, 0, wall + .5, Math.PI));
	for (const s of [-1, 1]) { CY(k, GOLD, s * 3.35, 0, wall - .5, .3, .4, 6.5, 8); CY(k, GOLD, s * 3.35, 6.5, wall - .5, .02, .42, 1.8, 6); }
	return k.build();
}
function floorDisc() { // dibi: halkalar, ışığın çıktığı kuyu
	const k = new Kit();
	slab(k, STEP, 0, Math.PI * 2 - .0001, 2.6, FULL, -.02, .6);
	for (const [r, w] of [[2.6, .5], [4.4, .12], [6.6, .22], [7.4, .08]]) slab(k, GOLD, 0, Math.PI * 2 - .0001, r, r + w, .04, .1);
	k.add(new THREE.CircleGeometry(2.7, 32).toNonIndexed(), GLOW, M(0, -.1, 0, 0, -Math.PI / 2));
	return k.build();
}
function ceilingDisc() {
	const k = new Kit();
	slab(k, TAS, 0, Math.PI * 2 - .0001, 4, FULL, .8, .8);
	slab(k, GOLD, 0, Math.PI * 2 - .0001, 4, 4.6, 0, .3);
	for (let i = 0; i < 12; i++) k.with(M(0, 0, 0, i * A), () => B(k, GOLD, 0, -.45, 9.6, .3, .45, 10.6));
	k.add(new THREE.CircleGeometry(4.1, 32).toNonIndexed(), GLOW, M(0, .3, 0, 0, Math.PI / 2));
	return k.build();
}

export const climbModels = () => ({
	tir_basamak: stairs(), tir_sahan: landing(), tir_duvar: windowWall(), tir_sade: plainWall(), tir_nis: nicheWall(),
	tir_giris: entryWall(), tir_kapi: gateWall(), tir_taban: floorDisc(), tir_tavan: ceilingDisc(),
});
