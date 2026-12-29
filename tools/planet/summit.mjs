// Kulenin zirvesi (Act IV, Hikaye.md: "gökyüzünü delen Altın Kule'nin tepesinde"): bulutların üstünde yuvarlak bir döşeme;
// kenarından X'in halesi gibi dışa kıvrılan altın ışınlar yükselir, arkada dev bir güneş halkası durur. godot/planet/planet_summit.gd
// dizer. Modeller (build_buildings yazar): zirve_doseme, zirve_isin_0 (uzun), zirve_isin_1 (kısa), zirve_gunes, zirve_kapi,
// zirve_kandil (X'in kalkanını besleyen ışık), zirve_govde (döşemenin altındaki kule). Yerel: döşemenin ortası, y = 0 zemin,
// +z girilen kapı, -z güneş halkası. Ölçüler: summit.json.
import {THREE, MATS, Kit, B, CY, M, arch} from './planet_assets.mjs';
import './climb.mjs'; // malzeme adları

export const SUMMIT = {
	radius: 16.4, walk: 15, // döşemenin ve yürünen yerin yarıçapı (m)
	high: 170, // avludan yukarıda
	rays: 18, ray_at: 17, // çevredeki ışın sayısı, köklerinin ortaya uzaklığı
	sun: [0, 9.2, -19.5], sun_radius: 7, // güneş halkasının ortası
	door: 16.6,
	lamp_high: 1.75, // kandilin ışığı yerden (m)
};
const {radius} = SUMMIT, TAS = 'tirTas', STEP = 'tirBasamak', GOLD = 'kuleAltin', GLOW = 'kuleIsik', FULL = Math.PI * 2;

function ring(k, m, r0, r1, top, h, n = 96) {
	const s = new THREE.Shape();
	s.absarc(0, 0, r1, 0, FULL, false);
	if (r0 > 0) { const p = new THREE.Path(); p.absarc(0, 0, r0, 0, FULL, true); s.holes.push(p); }
	k.add(new THREE.ExtrudeGeometry(s, {depth: h, bevelEnabled: false, curveSegments: n}), m, M(0, top - h, 0, 0, -Math.PI / 2));
}
function plate(k, m, pts, top, h) { // yere yatık levha; pts: [x, z]
	k.add(new THREE.ExtrudeGeometry(new THREE.Shape(pts.map(([x, z]) => new THREE.Vector2(x, -z))), {depth: h, bevelEnabled: false}), m, M(0, top - h, 0, 0, -Math.PI / 2));
}
const polar = (r, a) => [r * Math.sin(a), r * Math.cos(a)];

function floor() { // koyu taş, içinde ince altından güneş işlemesi: yere çizilen uyarılar üstünde okunsun
	const k = new Kit();
	ring(k, STEP, 0, radius, 0, .7);
	for (const [r, w] of [[2.2, .1], [6.1, .06], [6.4, .14], [14.3, .06], [14.62, .16]]) ring(k, GOLD, r, r + w, .012, .04);
	for (let i = 0; i < 24; i++) {
		const a = FULL * i / 24, long = i % 2 === 0;
		if (long) { // uzun ışın: iki ince çizgi, uçta birleşir
			for (const s of [-1, 1]) plate(k, GOLD, [polar(6.6, a + s * .075), polar(6.6, a + s * .062), polar(13.9, a), polar(14.0, a + s * .002)], .012, .04);
		} else plate(k, GOLD, [polar(8.2, a - .012), polar(8.2, a + .012), polar(12.4, a)], .012, .04);
		if (i % 4 === 0) plate(k, GOLD, [polar(2.4, a - .05), polar(2.4, a + .05), polar(5.9, a)], .012, .04);
	}
	ring(k, TAS, 15.35, radius + .5, .32, 1.3); // kenar taşı
	ring(k, GOLD, 15.35, 15.5, .35, .1);
	return k.build();
}
// Dışa kıvrılan, ucu sivri ışın: kökü (0, 0, 0), +z dışarı
function ray(high, wide, lean) {
	const k = new Kit(), g = new THREE.CylinderGeometry(1, 1, 1, 4, 14), p = g.attributes.position;
	for (let i = 0; i < p.count; i++) {
		const t = p.getY(i) + .5, w = wide * (1 - t) ** .75 * (1 - .25 * Math.sin(t * Math.PI)) + .015;
		const out = lean * (Math.sin(t * Math.PI * .9) * .75 + t * t * .35); // önce açılır, sonra göğe döner
		p.setXYZ(i, p.getX(i) * w, t * high, p.getZ(i) * w * .62 + out);
	}
	const flat = g.toNonIndexed();
	flat.deleteAttribute('normal');
	flat.computeVertexNormals();
	k.add(flat, GOLD, M(0, -.4, 0));
	B(k, TAS, 0, -.9, 0, wide * 2.3, 1.5, wide * 1.9);
	B(k, GOLD, 0, .6, 0, wide * 2.4, .14, wide * 2);
	return k.build();
}
function sun() { // halka, çevresinde ışınları; iki payandaya oturur. Ortası (0, 0, 0)
	const k = new Kit(), R = SUMMIT.sun_radius, y = SUMMIT.sun[1];
	k.add(new THREE.TorusGeometry(R, .42, 8, 72), GOLD, M());
	k.add(new THREE.TorusGeometry(R - 1.05, .13, 6, 64), GOLD, M());
	k.add(new THREE.TorusGeometry(R * .42, .16, 6, 48), GOLD, M());
	for (let i = 0; i < 32; i++) {
		const a = FULL * i / 32, L = i % 4 === 0 ? 5.2 : i % 2 === 0 ? 3.1 : 1.7;
		if (Math.cos(a) < -.72) continue; // altta payandalar
		k.with(M(0, 0, 0, 0, 0, -a), () => k.add(new THREE.ConeGeometry(i % 4 === 0 ? .42 : .28, L, 4), GOLD, M(0, R + .3 + L / 2, 0, Math.PI / 4)));
	}
	for (let i = 0; i < 12; i++) k.with(M(0, 0, 0, 0, 0, FULL * i / 12), () => B(k, GOLD, 0, R * .42, 0, .1, R * .58 - 1.05, .1));
	for (const s of [-1, 1]) k.with(M(s * 4.4, -y - 1, 0, 0, 0, s * -.12), () => { B(k, TAS, 0, 0, 0, 1.9, 5.2, 2.2); B(k, GOLD, 0, 5.2, 0, 2.1, .25, 2.4); });
	B(k, TAS, 0, -y - 1.4, 0, 13, 2, 3.4);
	return k.build();
}
function door() { // aşağıdan gelinen kapı, arkada kapanır; ortası (0, 0, 0), -z içeri
	const k = new Kit(), w = 3.2, h = 5.4, outer = arch(new THREE.Shape(), w + 1.6, h + 1.5, 0);
	outer.holes.push(arch(new THREE.Path(), w, h, .001));
	k.add(new THREE.ExtrudeGeometry(outer, {depth: 1.4, bevelEnabled: false, curveSegments: 8}), TAS, M(0, 0, -.2));
	k.add(new THREE.ExtrudeGeometry(arch(new THREE.Shape(), w + .1, h + .1, 0), {depth: .25, bevelEnabled: false}), GOLD, M(0, 0, .5));
	B(k, GLOW, 0, .05, .42, .05, h - .5, .06);
	for (const s of [-1, 1]) { CY(k, TAS, s * 2.7, 0, .4, .32, .42, 6.2, 8); CY(k, GOLD, s * 2.7, 6.2, .4, .02, .44, 1.7, 6); }
	return k.build();
}
function lamp() { // ışık kandili: altın ayak, dört kıvrık kol; ışığı godot çizer
	const k = new Kit(), y = SUMMIT.lamp_high;
	CY(k, TAS, 0, 0, 0, .5, .62, .22, 8);
	CY(k, GOLD, 0, .22, 0, .16, .4, .35, 8);
	CY(k, GOLD, 0, .57, 0, .11, .13, .5, 8);
	CY(k, GOLD, 0, 1.05, 0, .36, .1, .2, 8);
	for (let i = 0; i < 6; i++) k.with(M(0, 0, 0, FULL * i / 6), () => {
		const at = t => [0, y - .5 + 1.15 * t, .3 + Math.sin(t * Math.PI) * .22 - t * .12];
		for (let q = 0; q < 5; q++) {
			const a = at(q / 5), b = at((q + 1) / 5), dy = b[1] - a[1], dz = b[2] - a[2];
			k.add(new THREE.CylinderGeometry(.045 - q * .008, .055 - q * .008, Math.hypot(dy, dz) + .02, 5), GOLD, M(0, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2, 0, Math.atan2(dz, dy)));
		}
	});
	return k.build();
}
function shaft() { // döşemenin altı: açılan taç, bulutlara inen gövde
	const k = new Kit(), pts = [[17.3, -.5], [17.5, -1.6], [15.2, -4.5], [12.6, -9], [11.4, -14], [11.8, -40], [14, -75], [17, -110]];
	k.add(new THREE.LatheGeometry(pts.map(([x, y]) => new THREE.Vector2(x, y)).reverse(), 24), TAS, M());
	for (const [r, y, h] of [[17.7, -1.7, .4], [12.9, -9, .5], [11.75, -14.4, .6], [12.05, -30, .5], [12.5, -46, .6]]) CY(k, GOLD, 0, y, 0, r, r, h, 24);
	for (let i = 0; i < 12; i++) k.with(M(0, 0, 0, FULL * i / 12), () => B(k, GOLD, 0, -60, 12.2, .5, 46, .8));
	return k.build();
}
export const summitModels = () => ({
	zirve_doseme: floor(), zirve_isin_0: ray(11.5, .95, 4.2), zirve_isin_1: ray(6.6, .7, 2.6), zirve_gunes: sun(), zirve_kapi: door(),
	zirve_kandil: lamp(), zirve_govde: shaft(),
});
