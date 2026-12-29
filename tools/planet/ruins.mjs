// Altın Kule'nin yıkıntısı (epilog, Hikaye.md: "yıkılan kulenin harabeleri arasından tek başına yürüyüp gitti"). Kulenin
// parçalarıyla aynı taş ve altın (citadel.mjs): kırık dibi (ön kemeri hâlâ ayakta), yana devrilmiş gövdesi, avluya düşmüş bir yan
// kulenin ucu, zirvedeki güneş halkasının parçası, taş yığınları. Modeller (build_buildings yazar): yikik_*; yerleri ve engelleri
// ruins.json'da, avlunun ortasına göre (citadel.mjs'nin ekseni: +z dış kapı, -z kule). godot/planet/planet_epilogue.gd kurar.
// Ortadaki yol (x -5..5) boş: Ruh Kıran oradan yürür.
import {THREE, Kit, B, M, mulberry32} from './planet_assets.mjs';
import {prism, hoop, ring, turned, drop, TOWER, COURT, DOOR, SPIRE, TAS, GOLD, W} from './citadel.mjs';

const FOOT = -3, rnd = mulberry32(77), between = (a, b) => a + (b - a) * rnd();
const chunk = (k, m, x, y, z, s) => k.add(new THREE.BoxGeometry(s * between(.7, 1.5), s * between(.5, .9), s * between(.7, 1.2)), m, M(x, y, z, between(0, 6.3), between(-.6, .6), between(-.6, .6)));

// Yığın: ortası yüksek, kenara doğru alçalan kırık taşlar
function heap(k, r, high, n, size, gold = .08) {
	for (let i = 0; i < n; i++) {
		const a = between(0, Math.PI * 2), d = Math.sqrt(rnd()) * r, y = high * (1 - (d / r) ** 1.3);
		chunk(k, rnd() < gold ? GOLD : TAS, Math.sin(a) * d, y * between(.55, 1), Math.cos(a) * d, size * between(.45, 1.15));
	}
}
// Yüksekliği yerden yere değişen kırık duvar; x boyunca, z = 0 dış yüz
function broken(k, l, highs, deep) {
	const n = highs.length;
	highs.forEach((h, i) => {
		const x = -l / 2 + l * (i + .5) / n, w = l / n + .04;
		B(k, TAS, x, FOOT, -deep / 2, w, h - FOOT, deep);
		k.add(new THREE.BoxGeometry(w * .8, between(.7, 1.8), deep * .8), TAS, M(x + between(-.2, .2), h, -deep / 2, between(-.3, .3), 0, between(-.5, .5)));
	});
}
function stump() {
	const k = new Kit(), a = TOWER.a, l = 2 * a * Math.tan(Math.PI / 8);
	prism(k, TAS, 0, FOOT, 0, a + 1.2, a + 1, -FOOT + 1.6);
	const tops = [[3, 5, 11.5, 0, 0, 12.5, 7, 4], [6, 9, 8, 5, 7, 4], [9, 12, 15, 13, 9, 6], [14, 18, 21, 16, 19, 11], [12, 17, 24, 22, 15, 19],
		[17, 13, 8, 10, 6, 4], [5, 7, 11, 8, 5, 3], [4, 3, 6, 9, 5, 4]];
	for (let q = 0; q < 8; q++) k.with(M(0, 0, 0, q * Math.PI / 4), () => k.with(M(0, 0, a), () => {
		if (q === 0) { // ön: kapının iki yanı; ortası açık
			const side = (l - DOOR.w) / 2 - 2.6;
			for (const s of [-1, 1]) k.with(M(s * (DOOR.w / 2 + 2.6 + side / 2), 0, 0), () => broken(k, side, s < 0 ? [2.5, 5] : [8, 3.5], 1.8));
			for (const s of [-1, 1]) B(k, TAS, s * (DOOR.w / 2 + 2.3), FOOT, .7, 2.4, (s < 0 ? 12.5 : 9.4) - FOOT, 2.6);
			prism(k, GOLD, -(DOOR.w / 2 + 2.3), 12.5, .7, 1.1, .05, 6.5, 4);
			for (let i = 0; i < 4; i++) hoop(k, i % 2 ? GOLD : TAS, DOOR.w + i * .9, DOOR.h + i * .7, .45, .55 + i * .42, M(0, -.6, -.1)); // kemer ayakta
			for (let i = 0; i < 5; i++) B(k, TAS, 0, FOOT, .6 + i * .3, 6.7, 1.96 - i * .4 - FOOT, 1.2 + i * .6);
			return;
		}
		broken(k, l, tops[q], 2);
		for (const [i, x] of [[1, -3.7], [3, 1.2]]) if (tops[q][i] > 8) hoop(k, GOLD, 2, tops[q][i] - 4.5, .3, .8, M(x, 3, -.35)); // pencerelerin altın çerçevesi
	}));
	heap(k, a - 2.5, 7.5, 230, 3);
	return k.build();
}
function sideStump() {
	const k = new Kit(), r = SPIRE.r, tops = [9, 11, 7, 4, 3, 5, 8, 12];
	prism(k, TAS, 0, FOOT, 0, r + .7, r + .6, -FOOT + 1.6);
	for (let q = 0; q < 8; q++) k.with(M(0, 0, 0, q * Math.PI / 4), () => k.with(M(0, 0, r), () => broken(k, 2 * r * Math.tan(Math.PI / 8), [tops[q], tops[q] * .8 + between(-1, 1)], .9)));
	heap(k, r - .8, 3.2, 26, 1.5);
	return k.build();
}
// Devrilmiş gövde: ekseni x boyunca, yarısı toprağa gömülü
function fallen() {
	const k = new Kit(), tiers = [[-34, 30, 14.6, 13], [-1, 24, 11.6, 10.2], [26, 20, 8.4, 6.8]];
	for (const [x, long, r0, r1] of tiers) k.with(M(x, r1 * .42, 0, between(-.09, .09), 0, -Math.PI / 2 + between(-.05, .05)), () => {
		prism(k, TAS, 0, 0, 0, r0, r1, long);
		prism(k, GOLD, 0, long - 1.6, 0, r1 + .4, r1 + .9, 1.6);
		for (let q = 0; q < 8; q++) k.with(M(0, 0, 0, (q + .5) * Math.PI / 4), () => B(k, TAS, 0, 0, r0 / Math.cos(Math.PI / 8) - .5, r0 * .14, long * .86, r0 * .14));
		for (let q = 0; q < 8; q++) k.with(M(0, 0, 0, q * Math.PI / 4), () => { for (const s of [-1, 1]) hoop(k, GOLD, r0 * .17, long * .62, r0 * .03, 1, M(s * r0 * .17, long * .12, r0 - .9)); });
		for (let i = 0; i < 26; i++) { const a = between(0, 6.3), d = r0 * Math.sqrt(rnd()) * .95; chunk(k, TAS, Math.sin(a) * d, between(-1, .4), Math.cos(a) * d, 3); } // kırık uç
	});
	for (const x of [-34, -2, 25]) k.with(M(x, 0, 0), () => heap(k, 13, 4.5, 60, 2.6));
	return k.build();
}
function tip() { // yan kulenin altın külahlı ucu: ekseni x boyunca (+x sivri uç)
	const k = new Kit(), r = SPIRE.r * .86;
	k.with(M(-9, r * .55, 0, 0, 0, -Math.PI / 2 + .035), () => {
		prism(k, TAS, 0, 0, 0, r * 1.05, r, 9);
		prism(k, GOLD, 0, 9, 0, r, r + .8, 1.2);
		prism(k, GOLD, 0, 10.2, 0, r * .95, .3, 14);
		for (let q = 0; q < 8; q++) k.with(M(0, 0, 0, q * Math.PI / 4), () => hoop(k, GOLD, .7, 6, .16, .3, M(0, 1.5, r * 1.02 - .1)));
		for (let i = 0; i < 14; i++) { const a = between(0, 6.3), d = r * Math.sqrt(rnd()); chunk(k, TAS, Math.sin(a) * d, between(-.7, .2), Math.cos(a) * d, 1.4); }
	});
	k.with(M(-9.5, 0, 0), () => heap(k, 4.6, 1.8, 34, 1.3));
	return k.build();
}
function sunPiece() { // zirvedeki güneş halkasının yarısından çoğu; toprağa saplanmış, ortası (0, 0, 0)
	const k = new Kit(), R = 7, arc = Math.PI * 1.42;
	k.add(new THREE.TorusGeometry(R, .42, 8, 56, arc), GOLD, M());
	k.add(new THREE.TorusGeometry(R - 1.05, .13, 6, 48, arc * .8), GOLD, M(0, 0, 0, 0, 0, .3));
	for (let i = 0; i < 32; i++) {
		const a = Math.PI * 2 * i / 32;
		if (a > arc || i % 7 === 3) continue;
		const L = i % 4 === 0 ? 5.2 : i % 2 === 0 ? 3.1 : 1.7;
		k.with(M(0, 0, 0, 0, 0, a - Math.PI / 2), () => k.add(new THREE.ConeGeometry(i % 4 === 0 ? .42 : .28, L, 4), GOLD, M(0, R + .3 + L / 2, 0, Math.PI / 4)));
	}
	return k.build();
}
function pile(r, high, n, size, spike) {
	const k = new Kit();
	heap(k, r, high, n, size, .12);
	if (spike) k.with(M(r * .3, 0, 0, between(0, 6), .5, .35), () => prism(k, GOLD, 0, -.5, 0, .5, .04, spike, 4));
	return k.build();
}

export const ruinModels = () => ({
	yikik_dip: stump(), yikik_yan: sideStump(), yikik_govde: fallen(), yikik_uc: tip(), yikik_gunes: sunPiece(),
	yikik_tas_0: pile(3.4, 1.9, 46, 1.5, 4.5), yikik_tas_1: pile(2.2, 1.1, 26, 1.1, 0), yikik_tas_2: pile(1.3, .5, 14, .7, 0),
});

export function ruinDetails() {
	const parts = [], blocks = [], put = (file, x, z, turn, half, high, o = {}) => parts.push({file, x, y: drop(x, z) + (o.y ?? 0), z, turn, tilt: o.tilt ?? 0, half, high, off: 0, low: null});
	put('yikik_dip', 0, TOWER.z, 0, [TOWER.a, TOWER.a], 20);
	put('yikik_govde', -58, -74, 2.72, [46, 14], 22);
	for (const k of [1, 3, 5, 7]) { const [x, z] = turned(k, 0, SPIRE.at); put('yikik_yan', x, TOWER.z + z, k * .9, [SPIRE.r, SPIRE.r], 10); }
	put('yikik_uc', -16.5, -3, -1.15, [15, 4], 6); blocks.push([-16.5, -3, 14.5, 3.6, -1.15]);
	put('yikik_gunes', 17.5, -5, -.5, [9, 3], 13, {y: 2.2, tilt: -.38}); blocks.push([17.5, -5, 8, 2, -.5]);
	for (const [x, z, n] of [[-8.5, -20, 0], [10, -19.5, 0], [23, -20, 0], [-25, -21, 0], [8, -12.5, 1], [-8.2, -11, 1], [26, 9, 1], [-27, 14, 0], [12.5, 13, 1], [-10.5, 21, 1],
		[7, -4, 2], [-7.6, 5, 2], [9.5, 5.5, 2], [-13, 12.5, 2], [16, 22, 2], [-20, 24, 2], [6.8, 19, 2], [-6.6, 27, 2], [30, -12, 0], [-30, -10, 1], [12, 41, 2], [-11, 45, 2]]) {
		const r = [3.4, 2.2, 1.3][n];
		put(`yikik_tas_${n}`, x, z, (x * 7 + z * 3) % 6, [r, r], [2, 1.2, .6][n]);
		if (n < 2) blocks.push([x, z, r * .8, r * .8, 0]);
	}
	return {parts, blocks, court: COURT, wall: W};
}
